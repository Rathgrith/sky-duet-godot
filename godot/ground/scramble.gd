extends RefCounted
## One scheduler per valley sortie. Local pads and their flight curves share
## the same transform. Units keep flying independently of their launch site.
const Motion=preload("res://air/motion.gd")
const Aircraft = preload("res://aircraft.gd")
const Ships = preload("res://navy/flotilla.gd")
const DURATION := 3.2
const PORT_YAW := -1.54
# Airframe index, height gained and outbound spread for each member.
const SECTORS := [
	{"code":"W","rest":15.0,"pause":7.0,"gap":1.4,"flights":[
		[[5,178,0.0],[5,182,0.0]], [[5,206,0.0]]]},
	{"code":"E","rest":11.0,"pause":10.0,"sigil":"fan","flights":[
		[[4,199,0.36]], [[5,170,-0.32]]]},
	{"code":"M","rest":20.0,"pause":9.0,"gap":3.6,"flights":[
		[[5,235,0.0]], [[4,223,0.23],[5,157,0.23]]]},
	{"code":"S","rest":27.0,"pause":13.0,"gap":2.5,"sigil":"mirror","flights":[
		[[4,214,0.5],[5,190,0.5]], [[4,232,0.0]]]}
]

var towers := [null,null,null,null]
var groups := []
var spawned := 0
var next_time := 5.5
var last := -1
var wing := []
var port := Vector3.ZERO

static func _pad(base:Vector3, i:int, side:int) -> Transform3D:
	var p := base + Vector3(side*(125 if i==3 else 84),29,172 if i==3 else 96)
	return Transform3D(Basis(Vector3.UP,side*0.34-PI),p)

func build(g):
	if groups: return
	for i in 4:
		groups.append({"round":0,"sent":0,"ready":0.0,"members":[],"sigil":false})
	for u in g.enemies:
		if u.kind=="CORE" and u.site>=0 and u.site<4:
			towers[u.site]=u
	port=g.sky.bases[1]+Vector3(-631,-575,2190)
	_decks(g)

func _open(i:int) -> bool:
	return i>=0 and towers[i]!=null and towers[i].alive and not towers[i].offline

func update(g,dt:float):
	if dt<=0.0 or spawned>=10: return null
	if groups.is_empty(): build(g)
	var age:float=g.stage_time
	if g.host.assault==2:
		if age+1e-8<next_time: return null
		var second:=spawned%2!=0
		var active:=0
		for u in g.enemies:
			if u.kind=="INTERCEPTOR" and u.alive: active+=1
		if active>(3 if second else 2): return null
		for n in range(1,5):
			var i: int=(last+n)%4
			if not _open(i): continue
			var unit=_launch(g,i,1 if second else -1,"%02d"%(spawned+1),[5,191,0.0],"")
			next_time=age+(2.3 if not second else 6.2 if spawned==2 else 14.7)
			return unit
		return null
	return _sector_flight(g,age)

func _sector_flight(g,age:float):
	var active:=0
	var magic:=false
	for i in 4:
		var group=groups[i]
		var flying:=false
		for unit in group.members:
			if not unit.alive or unit.retreat: continue
			active+=1
			flying=true
			if unit.body.has_meta("sigil_kind"): magic=true
		if not flying and group.members:
			group.members.clear()
			group.ready=age+SECTORS[i].rest
	if active>=4 or age+1e-8<next_time: return null
	var second:=not wing.is_empty() and _open(last)
	var site:=last if second else -1
	var flight:=wing
	# Prioritize a first launch from a fresh site over a nearby repeat.
	if not second:
		var best:=INF
		for i in 4:
			var group=groups[i]
			if not _open(i) or group.members or age<group.ready: continue
			var options=SECTORS[i].flights
			var candidate=options[group.round%options.size()]
			if active+candidate.size()>4: continue
			var at:Vector3=towers[i].pos+Vector3.UP*110
			var d:=at.distance_squared_to(g.pos)
			if site<0 or group.round<groups[site].round or (group.round==groups[site].round and d<best):
				site=i
				best=d
				flight=candidate
		if site<0: return null
	var sector=SECTORS[site]
	var squad=groups[site]
	var sigil:=""
	squad.sent+=1
	if not second:
		squad.round+=1
		if sector.has("sigil") and not magic and not squad.sigil:
			sigil=sector.sigil
			squad.sigil=true
	var callsign:String=sector.code+str(squad.sent)
	var u=_launch(g,site,1 if second else -1,callsign,flight[int(second)],sigil)
	if callsign=="W1":g.ridge.lark.assign(u)
	squad.members.append(u)
	wing=flight if not second and flight.size()>1 else []
	next_time=age+(sector.gap if wing else sector.pause)
	return u

# Both sorties use the same deck frame. The sector index remains available
# for the ground scorecard, while the flight slot determines the launch beat.
static func launch_from_sea(g,center:Vector3,yaw:float,slot:int,side:int,harbor:bool,wave:int):
	var start:=Motion.local(center,yaw,0. if harbor else 9.*side,29.,-119. if not harbor and slot else -80.)
	var turn:=clampf(wrapf(Motion.bearing(g.pos-start)-yaw,-PI,PI),-.54,.54)
	if not harbor:turn+=side*.17
	var u=g.new_unit("INTERCEPTOR",start,4 if harbor else 5,false,1 if harbor else slot)
	u.name_="SCRAMBLE E1" if harbor else "CORSAIR %02d"%(slot+1)
	u.sea_flight=true
	u.aux=not harbor
	u.radius=24.
	u.hp=160.
	u.health=u.hp
	if harbor:u.value=500
	u.launch=DURATION
	u.cued=true
	u.delay=(1.1+.46*slot)*[.82,1.,1.24][g.host.difficulty]
	Motion.enter(u,yaw,0.,14.,yaw+turn,side,wave)
	u.motion.pair=0 if u.aux else slot
	u.body.set_meta("liftoff",{"start":start,"turn":turn,"sea":true,"slot":slot,"age":0.,"duration":DURATION,
		"travel":Motion.direction(yaw)*416.+Vector3.UP*111.,"velocity":u.vel,"finish":Motion.direction(yaw+turn,.85)*229.})
	g.deck_view.depart(g,u)
	return u

func _launch(g,site:int,side:int,callsign:String,member:Array,sigil:String):
	var u
	if site==1 and callsign=="E1":
		u=launch_from_sea(g,port,PORT_YAW,spawned%2,side,true,0)
	else:
		var pad:=_pad(g.sky.bases[site],site,side)
		var yaw:=PI-side*.34
		var forward:=Motion.direction(yaw)
		var start:=pad.origin+Vector3.UP*3.
		var turn:=clampf(wrapf(Motion.bearing(g.pos-start)-yaw,-PI,PI)-side*member[2],-.65,.65)
		var travel:=forward*195.+Motion.direction(yaw+turn)*160.
		travel.y=member[1]
		var finish:=Motion.direction(yaw+turn,.47+(travel.y-191.)/400.)*188.
		u=g.new_unit("INTERCEPTOR",start,member[0],false,site)
		u.name_="SCRAMBLE "+callsign
		u.radius=24.
		u.value=500
		u.hp=160.
		u.health=u.hp
		u.launch=DURATION
		u.delay=(1.1+.46*(spawned%2))*[.82,1.,1.24][g.host.difficulty]
		u.vel=forward*12.
		u.body.basis=Motion.attitude(yaw)
		u.body.set_meta("liftoff",{"start":start,"travel":travel,"velocity":u.vel,"finish":finish,"turn":turn,"sea":false})
	if sigil:u.body.set_meta("sigil_kind",sigil)
	if callsign=="E1":g.ridge.tandem.assign(g,u)
	last=site
	spawned+=1
	g.wave_count+=1
	return u

## Run before ordinary steering and cooldowns. Returns the leftover frame time.
func lift(u,dt:float) -> float:
	if not u.body.has_meta("liftoff"):
		u.launch=0.0
		return dt
	var a:Dictionary=u.body.get_meta("liftoff")
	var step:=minf(dt,u.launch)
	u.launch=maxf(0.0,u.launch-step)
	var age:float=DURATION-u.launch
	var span:=DURATION
	var start:Vector3=a.start
	var travel:Vector3=a.travel
	var velocity:Vector3=a.velocity
	var finish:Vector3=a.finish
	if a.sea:
		# Two seconds of flat deck run, then preserve velocity at the bow.
		a.age=age
		var roll:=minf(age,2.0)
		var axis:=velocity.normalized()
		var run:=axis*roll*(14+44*roll)
		start+=run
		travel-=run
		velocity=axis*(14+88*roll)
		span-=2.0
		age-=roll
	var t:=age/span
	var n:=1.0-t
	var pos:=start+travel*t*t*(3-2*t)+velocity*t*n*n*span-finish*t*t*n*span
	var vel:=travel*(6*t*n/span)+velocity*n*(1-3*t)+finish*t*(3*t-2)
	if not a.sea:
		var h:=travel.y
		var q:=finish.y*span
		pos.y=start.y+t*t*t*((4*h-q)+(q-3*h)*t)
		vel.y=t*t*(3*(4*h-q)+4*(q-3*h)*t)/span
	var bank:float=-a.turn*(0.47 if a.sea else 0.84)*sin(PI*t)
	u.pos=pos
	u.vel=vel
	var yaw:=Motion.bearing(vel)
	var pitch:=atan2(vel.y,Vector2(vel.x,vel.z).length())
	u.body.basis=Motion.attitude(yaw,pitch,bank)
	if a.sea and u.motion:
		# Keep the chase state on the exact exiting pose. Its velocity is
		# already the derivative of the launch curve and must not be reset.
		u.motion.yaw=yaw
		u.motion.heading=yaw
		u.motion.pitch=pitch
		u.motion.bank=bank
	Aircraft.animate_unit(u.body,step,bank,true)
	if u.launch<1e-8:
		u.launch=0.0
		u.body.remove_meta("liftoff")
	return dt-step

# Decorative geometry is not a new scoring target. Build one shared mesh for
# all eight terraces rather than adding a child for every strip light.
func _decks(g):
	var pads:=Node3D.new()
	pads.name="LaunchTerraces"
	g.add_child(pads)
	var deck:=_deck_mesh()
	for site in 4:
		for side in [-1,1]:
			var m:=MeshInstance3D.new()
			m.mesh=deck
			m.transform=_pad(g.sky.bases[site],site,side)
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pads.add_child(m)
	var harbor:=Ships.new()
	harbor.name="EastHarbor"
	harbor.position=port
	harbor.rotation.y=-PORT_YAW
	g.add_child(harbor)
	g.sky.deck=harbor
	harbor.setup(true,g.host.night)

static func _part(st:SurfaceTool,mesh:PrimitiveMesh,size:Vector3,p:Vector3,paint:Color):
	var arrays:=mesh.get_mesh_arrays()
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	st.set_color(paint)
	for idx in indices:
		st.set_normal((normals[idx]/size).normalized())
		st.add_vertex(p+points[idx]*size)

static func _deck_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron:=Color("414d61",0.0)
	var brass:=Color("d79936",0.0)
	var ivory:=Color("f4ddbd",0.0)
	var slate:=Color("293542",0.0)
	var jade:=Color("59ffc8",0.85)
	var amber:=Color("ff9929",0.975)
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	var column:=CylinderMesh.new()
	column.radial_segments=8
	column.rings=0
	for row in [[19,25,45,-26,1.55,iron],[21,20,1.6,-5,1.63,brass],[21,23,4,-2,1.68,slate]]:
		column.top_radius=row[0]
		column.bottom_radius=row[1]
		column.height=row[2]
		_part(st,column,Vector3(1,1,row[4]),Vector3(0,row[3],0),row[5])
	_part(st,box,Vector3(19,0.14,60),Vector3.ZERO,iron)
	for d in [-1,1]:
		_part(st,box,Vector3(0.47,0.18,52),Vector3(d*9.5,0,0),ivory)
		_part(st,box,Vector3(1.15,0.32,46),Vector3(d*14,0.05,0),brass)
		for j in range(-3,4):
			_part(st,box,Vector3(1.24,0.6,3),Vector3(d*14,0.18,j*6.8),jade if j<0 else amber)
		for j in range(-1,2):
			var z:int=j*10
			st.set_color(ivory)
			st.set_normal(Vector3.UP)
			for point in [Vector2(0,-3),Vector2(d*6,1),Vector2(d*6,3),Vector2(0,-3),Vector2(d*6,3),Vector2(0,-1)]:
				st.add_vertex(Vector3(point.x,0.12,z+point.y))
	for j in range(-2,3):
		_part(st,box,Vector3(2,0.26,5),Vector3(j*3.6,0.1,22),amber)
	var paint:=ShaderMaterial.new()
	paint.shader=Shader.new()
	paint.shader.code="""
shader_type spatial;
render_mode cull_disabled;
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.63;
	METALLIC=0.21;
	EMISSION=COLOR.rgb*COLOR.a*4.0;
}
"""
	st.set_material(paint)
	st.index()
	return st.commit()
