extends Node3D
## Night Ferry's passenger convoy. Mission logic owns all positions and HP.
## Hold only render state, including the last waterline after a boat is lost.
const Yard=preload("res://ferry/marine/shipyard.gd")
const Motion=preload("res://air/motion.gd")
const Enamel=preload("res://ferry/marine/enamel.gdshader")
const Wake=preload("res://ferry/marine/wake.gdshader")
const Lamp=preload("res://ferry/marine/lantern.gdshader")
const Aegis=preload("res://ferry/marine/aegis.gdshader")
const Mist=preload("res://ferry/marine/mist.gdshader")
const Salt=preload("res://ground/river/flotilla.gd")
const STRIPES:=[Vector3(.023,.65,.72),Vector3(.95,.118,.051),Vector3(.57,.19,.91)]
const AMBER:=Vector3(1.65,.399,.064)
const CYAN:=Vector3(.153,1.44,1.94)
const UPRIGHT:=Vector3(0,108.5,0)
static var vessels:Array[ArrayMesh]=[]
static var lighthouse:ArrayMesh

class Craft:
	var hull:MeshInstance3D
	var enamel:ShaderMaterial
	var foam:MeshInstance3D
	var wake:ShaderMaterial
	var last:Vector3
	var heading:=.0
	var hp:=100.
	var loss:=-1.
	var hit:=.0
	var thrust:=1.
	var history:=PackedVector4Array()
	var spine:=PackedVector4Array()
	var since:=.0
	var previous:=Vector4.ZERO

class Station:
	var tower:MeshInstance3D
	var enamel:ShaderMaterial
	var lens:MeshInstance3D
	var lamp:ShaderMaterial
	var sea:MeshInstance3D
	var shoal:ShaderMaterial
	var sweep:=.0
	var active:=false
	var ignition:=.0
	var guided:=-1

var boats:Array[Craft]=[]
var stations:Array[Station]=[]
var time:=.0
var mist:MultiMesh
var vapor:ShaderMaterial
var used:=0
var shields:MultiMesh
var veil:=ShaderMaterial.new()

func _material(shader:Shader,priority:=0)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=priority
	mat.set_shader_parameter("noise_tex",Salt._grain())
	return mat

func _view(key:String,geometry:Mesh,paint:ShaderMaterial)->MeshInstance3D:
	var hull:=MeshInstance3D.new()
	hull.name=key
	hull.mesh=geometry
	hull.material_override=paint
	hull.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hull)
	return hull

func _triangles(points:PackedVector3Array,indices:PackedInt32Array)->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

func _ribbon()->ArrayMesh:
	var points:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for i in range(-1,33):
		var z:=-202. if i==-1 else 90.+25.*i
		points.append(Vector3(-197.,0,z))
		points.append(Vector3(197.,0,z))
		if i<32:
			var j:=(i+1)*2
			indices.append_array(PackedInt32Array([j,j+2,j+1,j+1,j+2,j+3]))
	return _triangles(points,indices)

func _beams()->ArrayMesh:
	var points:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for layer in range(-1,4):
		var j:=points.size()
		for y in [(-1 if layer==2 else 0),1]:
			for x in [-1,1]:points.append(Vector3(x,y,layer))
		indices.append_array(PackedInt32Array([j,j+2,j+1,j+1,j+2,j+3]))
	return _triangles(points,indices)

func setup(_g):
	if boats:return
	if not lighthouse:
		lighthouse=Yard.new().lighthouse()
		for i in 3:vessels.append(Yard.new().passenger(i+1))
	var ribbon:=_ribbon()
	for i in 3:
		var b:=Craft.new()
		b.enamel=_material(Enamel)
		b.enamel.set_shader_parameter("trim",STRIPES[i])
		b.enamel.set_shader_parameter("hull",1.)
		b.enamel.set_shader_parameter("phase",i*1.83)
		b.hull=_view("Ferry0%d"%(i+1),vessels[i],b.enamel)
		b.wake=_material(Wake,-6)
		b.wake.set_shader_parameter("tint",STRIPES[i]*.34+Vector3(.39,.25,.066))
		b.foam=_view("Wake0%d"%(i+1),ribbon,b.wake)
		b.foam.extra_cull_margin=620.
		boats.append(b)
	var beams:=_beams()
	var surf:=PlaneMesh.new()
	surf.size=Vector2(302.,302.)
	for i in 2:
		var t:=Station.new()
		t.enamel=_material(Enamel)
		t.enamel.set_shader_parameter("trim",CYAN)
		t.tower=_view("Light%d"%(i+1),lighthouse,t.enamel)
		t.lamp=_material(Lamp,3)
		t.lamp.set_shader_parameter("phase",i*1.72)
		t.lens=_view("Lens%d"%(i+1),beams,t.lamp)
		t.lens.custom_aabb=AABB(Vector3(-3000,-220,-3000),Vector3(6000,1500,6000))
		t.shoal=_material(Wake,-6)
		t.shoal.set_shader_parameter("buoy",true)
		t.sea=_view("Surf%d"%(i+1),surf,t.shoal)
		t.sweep=i*PI+.42
		stations.append(t)
	mist=MultiMesh.new()
	mist.transform_format=MultiMesh.TRANSFORM_3D
	mist.use_custom_data=true
	var tile:=QuadMesh.new()
	tile.size=Vector2(2.,2.)
	mist.mesh=tile
	mist.instance_count=192
	mist.visible_instance_count=0
	var layer:=MultiMeshInstance3D.new()
	layer.name="SeaMist"
	layer.multimesh=mist
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vapor=_material(Mist,6)
	layer.material_override=vapor
	add_child(layer)
	var globe:=SphereMesh.new()
	globe.radius=1.
	globe.height=2.
	globe.radial_segments=56
	globe.rings=22
	shields=MultiMesh.new()
	shields.transform_format=MultiMesh.TRANSFORM_3D
	shields.mesh=globe
	shields.instance_count=3
	shields.visible_instance_count=0
	var screen:=MultiMeshInstance3D.new()
	screen.name="Lifeline"
	screen.multimesh=shields
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.shader=Aegis
	veil.render_priority=4
	screen.material_override=veil
	add_child(screen)
	hide()

func _trail(b:Craft,dt:float,origin:Vector3,base:Basis):
	# Follow a fixed-rate history of the stern, including turns. The samples
	# are 25 m apart at cruising speed and do not depend on rendering FPS.
	var stern:=origin+base.z*90.
	var here:=Vector4(stern.x,stern.z,base.x.x,base.x.z)
	if b.history.is_empty() or (here-b.previous).length_squared()>160.*160.:
		b.history.resize(33)
		b.spine.resize(33)
		for i in 33:b.history[i]=here+Vector4(base.z.x,base.z.z,0,0)*25.*i
		b.previous=here
		b.since=.0
	b.since+=dt
	while b.since>=.5:
		b.since-=.5
		for j in range(32,0,-1):b.history[j]=b.history[j-1]
		b.history[0]=b.previous.lerp(here,clampf(1.-b.since/maxf(.0001,dt),0.,1.))
	b.previous=here
	for i in range(1,33):
		var sample:=b.history[i-1].lerp(b.history[i],1.-b.since*2.)
		var local:=base.transposed()*Vector3(sample.x-origin.x,0,sample.y-origin.z)
		var tangent:=base.transposed()*Vector3(sample.z,0,sample.w).normalized()
		b.spine[i]=Vector4(local.x,local.z,tangent.x,tangent.z)
	b.wake.set_shader_parameter("spine",b.spine)

func _puff(p:Vector3,w:float,h:float,age:float,seed_:float,mode:float,alpha:float):
	if alpha<.001:return
	mist.set_instance_transform(used,Transform3D(Basis.from_scale(Vector3(w,h,1.)),p))
	mist.set_instance_custom_data(used,Color(age,seed_,mode,alpha))
	used+=1

func _smoke(p:Vector3,base:Basis,speed:float,heat:float,phase:float,quiet:bool):
	if heat<=.001:return
	var t:=.0 if quiet else time
	for i in (5 if quiet else 16):
		var age:=fposmod(t*.27+i*.38197,1.)
		var a:=phase+i*2.39
		var center:=p+base*Vector3(5.*cos(a),7.+age*86.,speed*age*144.+9.*sin(a))
		center.x-=29.*age*age
		var radius:=(11.+age*26.)*(.61+.65*heat)
		_puff(center,radius,radius,age,a,1.,heat*(1.-age*age))
	for i in 6:
		var a:=phase+i*3.71
		var center:=p+base*Vector3(cos(a)*6.,sin(t*4.9+a)*2.,(i-2.5)*4.2)
		_puff(center,7.+3.*heat,heat*13.+8.+3.*cos(t*6.9+a),.0,a,2.,heat)

func _sail(i:int,unit,dt:float,quiet:bool):
	var b:=boats[i]
	var hp:=clampf(unit.hp,.0,100.)
	if hp<b.hp:b.hit=.72
	b.hp=hp
	b.hit=maxf(.0,b.hit-4.6*dt)
	if hp>0. and dt>0. and not b.history.is_empty():
		# Waiting for the tower can halt the convoy for a whole minute.
		# Let displaced water settle, and rebuild the fan on departure.
		var pace:=clampf(b.last.distance_to(unit.pos)/(48.*dt),.0,1.)
		b.thrust=lerpf(b.thrust,pace,1.-exp(-dt*(1.6 if pace<b.thrust else 3.8)))
	if b.loss<0. or hp>0.:
		b.last=unit.pos
		b.heading=unit.yaw
	if hp>0.:
		if b.loss>=.0:b.history.clear()
		b.loss=-1.
	else:b.loss=maxf(.0,b.loss)+dt
	var lost:=maxf(.0,b.loss)
	b.hull.visible=lost<8.2
	b.foam.visible=lost<8.2
	if not b.hull.visible:return
	var frame:=Motion.attitude(b.heading)
	var speed:=b.thrust*(1.-smoothstep(.0,1.85,lost))
	var motion:=.0 if quiet else time
	var osc:=sin(motion*1.7+i*2.09)*(.0 if quiet else 1.)
	var sink:=smoothstep(.16,8.1,lost)
	var list:=smoothstep(.0,6.6,lost)
	var damage:=1.-smoothstep(6.,93.,hp)
	var power:=1.-smoothstep(.0,2.1,lost)
	var heat:=damage*(1.-smoothstep(1.74,5.5,lost))
	var lean:=(-1. if i==1 else 1.)*(list*.89+.046*damage)
	var body:=frame*Basis.from_euler(Vector3(.006*osc+.31*list,0,lean+.011*osc))
	var center:=b.last+Vector3.UP*(.29*osc-89.*sink*sink)
	b.hull.transform=Transform3D(body,center)
	b.enamel.set_shader_parameter("damage",damage)
	b.enamel.set_shader_parameter("lit",power)
	b.enamel.set_shader_parameter("hit",b.hit*(.17 if quiet else 1.))
	b.enamel.set_shader_parameter("clock",motion)
	b.enamel.set_shader_parameter("cycle",.5+.5*cos(motion*4.+i))
	b.foam.transform=Transform3D(frame,b.last+Vector3.UP*.32)
	if lost<.04 or b.history.is_empty():_trail(b,dt,b.last,frame)
	b.wake.set_shader_parameter("clock",motion)
	b.wake.set_shader_parameter("loss",lost)
	b.wake.set_shader_parameter("flare",heat)
	b.wake.set_shader_parameter("activity",speed)
	b.wake.set_shader_parameter("power",power)
	_puff(center+body*Vector3(0,51.,-40.),14.,14.,0.,0.,4.,power)
	_puff(center+body*Vector3(0,16.,92.),10.,10.,0.,0.,5.,power)
	for side in [-1,1]:
		for j in (2 if quiet else 7):
			var age:=fposmod(motion*1.17+j*.38197,1.)
			var p:=Vector3(side*(8.+age*21.),.8+4.*sin(PI*age),-93.+age*37.)
			_puff(b.last+frame*p,6.5+age*5.,3.7+age*3.,age,i*8.+j,3.,.68*speed*(1.-age))
		if lost>.2 and lost<6.84:
			for j in 6:
				var p:=Vector3(side*(20.+4.*sin(j+motion)),8.,j*32.-80.)
				_puff(b.last+frame*p,19.,13.+5.*cos(motion*4.+j),0.,j,3.,.82*sin(lost*.45))
	_smoke(center+body*Vector3(7.,32.,22.),frame,speed,heat,i*4.83,quiet)

func _station(i:int,tower,dt:float,ships:Array,quiet:bool):
	var t:=stations[i]
	var pos:Vector3=tower.pos
	t.tower.position=pos
	t.tower.rotation.y=PI*.5 if pos.x<0. else -PI*.5
	t.lens.position=pos
	t.sea.position=pos+Vector3.UP*.38
	if tower.active and not t.active:t.ignition=1.
	t.ignition=maxf(0.,t.ignition-dt*.83)
	t.active=tower.active
	var q:=1. if t.active else clampf(tower.charge,.0,1.)
	var flare:=t.ignition if not quiet else 0.
	var tint:=AMBER.lerp(CYAN,smoothstep(.016,.92,q))*(1.+.68*flare)
	var motion:=.0 if quiet else time
	if not quiet:t.sweep=fposmod(t.sweep+dt*(.57+.58*q),TAU)
	var pulse:=.5+.5*sin(motion*3.4+i)
	t.enamel.set_shader_parameter("beacon",tint)
	t.enamel.set_shader_parameter("lit",q)
	t.enamel.set_shader_parameter("cycle",pulse)
	t.lamp.set_shader_parameter("beacon",tint)
	t.lamp.set_shader_parameter("sweep",t.sweep)
	t.lamp.set_shader_parameter("charge",q)
	t.lamp.set_shader_parameter("clock",motion)
	t.shoal.set_shader_parameter("clock",motion)
	t.shoal.set_shader_parameter("tint",tint)
	t.shoal.set_shader_parameter("activity",q)
	t.shoal.set_shader_parameter("flare",flare)
	var nearest:=2720.
	var course:=Vector3.ZERO
	var index:=-1
	if t.active:
		for j in ships.size():
			var boat=ships[j]
			if boat.hp<=0.:continue
			var delta:Vector3=boat.pos+Vector3.UP*38.-pos-UPRIGHT
			var distance:=delta.length()
			if j==t.guided:distance-=75.
			if distance<nearest:
				nearest=distance
				index=j
				course=delta
	t.guided=index
	t.lamp.set_shader_parameter("course",course)
	t.lamp.set_shader_parameter("live",1.-smoothstep(1840.,2644.,course.length()) if index>=0 else .0)

func _guard(remaining:float,quiet:bool):
	var count:=0
	if remaining>0.:
		veil.set_shader_parameter("remaining",remaining)
		veil.set_shader_parameter("clock",.0 if quiet else time)
		veil.set_shader_parameter("quiet",float(quiet))
		for b in boats:
			if b.hp<=0. or not b.hull.visible:continue
			var dome:=Motion.attitude(b.heading)*Basis.from_scale(Vector3(32.,51.,117.))
			shields.set_instance_transform(count,Transform3D(dome,b.last+Vector3.UP*11.))
			count+=1
	shields.visible_instance_count=count

func update(g,dt:float,ships:Array,towers:Array):
	if not boats:setup(g)
	visible=not ships.is_empty() or not towers.is_empty()
	if not visible:return
	var quiet:bool=g!=null and "host" in g and g.host!=null and not g.host.hud_shake
	time+=maxf(.0,dt)
	used=0
	vapor.set_shader_parameter("clock",.0 if quiet else time)
	vapor.set_shader_parameter("water",float(ships[0].pos.y) if ships else .0)
	for i in boats.size():
		if i<ships.size():_sail(i,ships[i],dt,quiet)
		else:
			boats[i].hull.hide()
			boats[i].foam.hide()
	mist.visible_instance_count=used
	var ferry=g.ferry if g!=null and "ferry" in g else null
	_guard(ferry.shield if ferry!=null and "shield" in ferry else .0,quiet)
	for i in stations.size():
		var seen:=i<towers.size()
		stations[i].tower.visible=seen
		stations[i].sea.visible=seen
		stations[i].lens.visible=seen
		if seen:_station(i,towers[i],dt,ships,quiet)
