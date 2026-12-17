extends Node3D
## Presentation only. One occupant per numbered bay. Replacement vehicles
## inherit the bay, never the previous vehicle's damage or cooling time.
const MARKS:=preload("res://ground/garage/apron.res")
const GRAIN:=preload("res://scenery/fall_grain.res")
const PARTS:={
	"yard":preload("res://ground/garage/yard.res"),
	"house":preload("res://ground/garage/house.res"),
	"door":preload("res://ground/garage/door.res"),
	"debris":preload("res://ground/garage/debris.res"),
	"base":preload("res://ground/garage/base.res"),
	"wreck":preload("res://ground/garage/wreck.res"),
	"AA":preload("res://ground/garage/aa.res"),
	"CIWS":preload("res://ground/garage/ciws.res"),
	"TANK":preload("res://ground/garage/tank.res"),
	"ARTILLERY":preload("res://ground/garage/flak.res")
}

class Batch:
	var mesh:=MultiMesh.new()
	var n:=0
	func _init(parent:Node3D,geometry:Mesh,material:Material,capacity:int):
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.use_custom_data=true
		mesh.mesh=geometry
		mesh.instance_count=capacity
		mesh.visible_instance_count=0
		var view:=MultiMeshInstance3D.new()
		view.multimesh=mesh
		view.material_override=material
		view.extra_cull_margin=180.
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(view)
	func place(at:Transform3D,power:=1.,impact:=.0,pigment:=1.):
		if n>=mesh.instance_count:return
		mesh.set_instance_transform(n,at)
		mesh.set_instance_custom_data(n,Color(power,impact,pigment,1.))
		n+=1
	func flush():
		mesh.visible_instance_count=n
		n=0

class Slot:
	var contact
	var at:=Transform3D.IDENTITY
	var life:=.0
	var hit_at:=-10.
	var lost:=-1.
	func _init(u):
		contact=u
		at=u.body.transform
		life=u.hp
		u.body.hide()
	func sample(clock:float):
		if lost>=.0:return
		if contact.hp<life:hit_at=clock
		life=contact.hp
		if contact.alive:
			at=contact.body.transform
		else:
			at.origin=contact.pos
			lost=clock

var shutters:Batch
var model:Dictionary={}
var depots:Array[Slot]=[]
var cars:Dictionary={}
var waves:=-1

func setup(g):
	if g.ridge.pool.garages.is_empty():return
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://ground/garage/motor.gdshader")
	paint.set_shader_parameter("patina",GRAIN)
	var road:=ShaderMaterial.new()
	road.shader=preload("res://ground/garage/asphalt.gdshader")
	road.set_shader_parameter("roadGrain",GRAIN)
	road.set_shader_parameter("markings",ImageTexture.create_from_image(MARKS))
	var shadows:=ShaderMaterial.new()
	shadows.shader=preload("res://ground/garage/shadow.gdshader")
	shadows.set_shader_parameter("moonlight",float(g.host.night))
	var pad:=PlaneMesh.new()
	pad.size=Vector2(432.,400.)
	pad.center_offset=Vector3(0.,.28,-122.)
	model.apron=Batch.new(self,pad,road,8)
	model.shadow=Batch.new(self,PlaneMesh.new(),shadows,104)
	for key in PARTS:
		var cap:=16 if key=="door" else 8 if key in ["yard","house","debris"] else 96
		model[key]=Batch.new(self,PARTS[key],paint,cap)
	shutters=model.door
	for garage in g.ridge.pool.garages:depots.append(Slot.new(garage))

func _vehicles(g):
	if waves==g.ridge.pool.waves:return
	waves=g.ridge.pool.waves
	for u in g.enemies:
		if not u.depot or not u.alive or not PARTS.has(u.kind):continue
		var bay:int=12*u.depot.yard+u.parking
		if not cars.has(bay) or cars[bay].contact!=u:cars[bay]=Slot.new(u)

func _garage(s:Slot,t:float,fx):
	s.sample(t)
	var u=s.contact
	var phase:float=u.slot*.71
	var open:=clampf(u.dispatch,.0,1.) if not u.offline and u.alive else .0
	var at:=s.at
	model.apron.place(at)
	model.yard.place(at,.31 if not u.alive or u.offline else 1.+.37*open)
	model.shadow.place(at.translated(Vector3.UP*.379),2. if u.alive else -2.,.0 if u.offline else 1.+.5*open,open)
	at.origin.y+=.29
	if not u.alive:
		var age:=maxf(.0,t-s.lost)
		model.debris.place(at,.24+(1.-smoothstep(.0,3.4,age))*(.83+.13*sin(t*7.+phase)),1.-smoothstep(.0,.21,age))
		_damage(fx,s.at.origin,age,phase,true)
		return
	var hit:=1.-smoothstep(.0,.24,t-s.hit_at)
	var power:=.02 if u.offline else 1.+open*.87
	model.house.place(at,power,hit)
	for side in [-1.,1.]:
		var door:=at.translated_local(Vector3(side*(8.31+16.58*open),0.,-25.26))
		shutters.place(door,power,hit)

func _car(s:Slot,g,t:float,fx):
	s.sample(t)
	var u=s.contact
	var phase:float=u.slot*.89
	var clock:=phase+(.0 if fx.quiet or u.offline else t)
	var at:=s.at.translated(Vector3.UP*.29)
	var flash:=clampf(u.flash,.0,1.) if u.alive and not u.offline else .0
	var travel:=.0
	if u.drive>=.0 and u.alive and not u.offline:
		var length_:float=g.ridge.pool.paths[u.parking].back().w
		var v:float=(g.ridge.age-u.drive)/(length_/34.+1.)
		travel=clampf(minf(v,1.-v)*10.,.0,1.)
	model.shadow.place(at.translated(Vector3.UP*.089),1. if u.alive else -1.,flash,travel)
	if not u.alive:
		var age:=maxf(.0,t-s.lost)
		model.wreck.place(at,.15+(1.-smoothstep(.0,2.67,age))*(.89+.13*sin(clock*9.)),1.-smoothstep(.0,.18,age))
		_damage(fx,s.at.origin,age,phase,false)
		return
	var hit:=1.-smoothstep(.0,.24,t-s.hit_at)
	var shine:=.02 if u.offline else 1.+travel*.32+flash*.43
	model.base.place(at,shine,hit,.97+.12*cos(phase))
	var turn:=clock*1.37 if u.kind=="AA" else -clock*.71 if u.kind=="CIWS" else .33*sin(clock*.67)
	var tilt:=-.54 if u.kind=="ARTILLERY" else -.17 if u.kind=="AA" else .0
	var bob:=(travel*.23+.13)*sin(clock*3.21)
	var crest:=Basis.from_euler(Vector3(tilt,turn,travel*.042*sin(clock*4.27))).scaled(Vector3.ONE*(1.+flash*.096))
	var offset:=Vector3(0.,8.29+bob+.78*flash,.68)
	model[u.kind].place(at*Transform3D(crest,offset),.02 if u.offline else 1.+.12*sin(clock*3.14)+flash*2.48,hit+flash*.42)

func _damage(fx,p:Vector3,age:float,phase:float,large:bool):
	var d:float=fx.eye.distance_to(p)
	var size:=38. if large else 15.
	if d>size*197. or age>=(38. if large else 5.3):return
	var center:=p+Vector3.UP*(17. if large else 8.)
	var fade:=smoothstep(size*1.48,size*4.34,d)*(1.-smoothstep(size*111.,size*197.,d))
	if large and age>.12 and fx.level:
		var density:=smoothstep(.12,.94,age)*(1.-smoothstep(3976.,7100.,d))*(1.-smoothstep(16.72,38.,age))
		if density>.005 and fx.entries.size()<fx.columns.instance_count:
			fx.entries.append([d,Transform3D(Basis.from_scale(Vector3.ONE*325.),center-Vector3.UP*10.),
				Color(age/7.,phase*.381+.36,density,17. if d>2600. else 34. if fx.level>1 else 22.),
				Color(minf(1.,age/7.),.63,1.-smoothstep(1.,23.56,age),.0)])
	if fade<.01:return
	if age<1.09:fx._fireball(center+Vector3.UP*size*(age*.86-.19),size*1.38,age/1.09,phase+.4,d)
	if not large or not fx.level:
		for j in range(0,12,1 if d<1800. and fx.level>1 else 2):
			var v:=fposmod(age/2.61+j/12.,1.)
			if v*2.61>age:continue
			var a:=j*7.38+phase+v*2.1
			var q:=center+Vector3(cos(a)*size*.4-94.*v*v,138.*v-4.,sin(a)*size*.4-32.*v*v)
			var alpha:=fade*(1.-smoothstep(1.3,5.3,age))*(1.-smoothstep(.46,1.,v))*smoothstep(.0,.35,age)
			fx._smoke(q,size*(.72+1.62*v),Color(.047,.033,.057,.66*alpha),a+v,1.34)
	if large:
		var heat:=fade*smoothstep(.11,.82,age)*(1.-smoothstep(17.,38.,age))
		for i in 6:
			var v:=fposmod(age*1.13+i*.381,1.)
			var a:=i*2.4+.49*age+phase
			var q:=center+Vector3(cos(a)*14.,-4.+v*51.,sin(a)*14.)
			fx.lamp(q,14.+9.*v,Color(1.,.076,.013,heat*(1.-v)),11.,a)
	if fx.quiet or age>=1.29:return
	var scale_:=3.1 if large else 1.
	for i in (17 if large else 6):
		var a:=phase+i*2.399
		var r:=age*(12.+7.*sin(2.9*a))*scale_
		var h:=scale_*(6.+age*(15.+7.*sin(a*1.62)-27.*age))
		if h<.5:continue
		var q:=p+Vector3(r*sin(a),h,r*cos(a))
		var size_:=scale_*(1.-smoothstep(.42,1.29,age))
		fx._write(1,q,.58*size_,1.47*size_,3.1,Color(1.,.181,.021,fade),Color(1.,.0,a+age*4.,.0))

func advance(g,fx):
	if depots.is_empty():return
	_vehicles(g)
	for s in depots:_garage(s,g.time,fx)
	for s in cars.values():_car(s,g,g.time,fx)
	for batch in model.values():batch.flush()
