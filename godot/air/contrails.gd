extends MeshInstance3D
## One fixed mesh. Each of 22 aircraft has two six-second histories.
## The live tips update every frame. Old samples stay on a 47.5 ms grid.
const A=preload("res://aircraft.gd")
const STEP=.0475
const CAP=128
const LIMIT=22
const WIDTH=3+2*CAP
const STRIDE=WIDTH*4

class Track:
	var row:int
	var seed:float
	var last:=-INF
	var start:=0.
	var tick:=0
	var speed:=0.
	var pos:=Vector3.ZERO
	var heading:=Vector3.ZERO
	var amount:=0.
	var curve:=Vector3.ZERO
	var prev_bend:=Vector3.ZERO
	var tips:=[Vector3.ZERO,Vector3.ZERO]
	var power:=[0.,0.]

	func sample(jet,velocity:Vector3,dt:float,t:float):
		var v:=velocity.length()
		var direction:=velocity.normalized()
		var arc:=direction-heading
		var chord:=arc.length()
		if dt>0. and dt<=.2 and v>60. and speed>60. and absf(v-speed)<10.+450.*dt and chord<5.*dt and pos.distance_squared_to(jet.position)<pow(6.+maxf(v,speed)*dt,2.):
			var turn:=2.*asin(clampf(chord*.5,0.,1.))/dt
			var force:=smoothstep(PI/18.,PI*2./9.,turn)*smoothstep(75.,185.,v)
			var blend:=1.-exp(-(14. if force>amount else 7.)*dt)
			amount=lerpf(amount,force,blend)
			curve=curve.lerp(jet.basis.transposed()*arc.normalized()*force,blend)
			curve.z=0.
		else:
			amount=0.
			curve=Vector3.ZERO
		pos=jet.position
		heading=direction
		speed=v
		last=t

var _front:=false
var tracks:Dictionary={}
var free:=[]
var mist:=ShaderMaterial.new()
var clouds:=MultiMesh.new()
var sheets:=0
var film:=ShaderMaterial.new()
var table:ImageTexture
var clock:=0.
var data:=PackedFloat32Array()

func snapshot():
	return Image.create_from_data(WIDTH,LIMIT*2,false,Image.FORMAT_RGBAF,data.to_byte_array())

func setup(g):
	var v:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	for row in LIMIT*2:
		if not row%2:free.append(row)
		for j in CAP:
			var k:=v.size()
			for side in [-1.,1.]:
				v.append(Vector3(side,0.,0.))
				uv.append(Vector2(j,row))
			if j:idx.append_array([k-2,k-1,k,k,k-1,k+1])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=idx
	var shape:=ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh=shape
	custom_aabb=AABB(Vector3.ONE*(-65000.),Vector3.ONE*130000.)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	data.resize(STRIDE*LIMIT*2)
	table=ImageTexture.create_from_image(snapshot())
	film.shader=preload("res://air/vapour.gdshader")
	film.render_priority=-4
	material_override=film
	film.set_shader_parameter("history",table)
	var cap:=MultiMeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3.ONE*2.
	clouds.mesh=box
	clouds.transform_format=MultiMesh.TRANSFORM_3D
	clouds.use_custom_data=true
	clouds.instance_count=16
	clouds.visible_instance_count=0
	cap.multimesh=clouds
	cap.custom_aabb=custom_aabb
	cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.shader=preload("res://air/wing_mist.gdshader")
	mist.render_priority=-3
	cap.material_override=mist
	add_child(cap)
	for mat in [film,mist]:
		mat.set_shader_parameter("volume",g.sky._cloud.get_shader_parameter("volume"))
		mat.set_shader_parameter("noiseMap",g.sky._cloud.get_shader_parameter("detail"))
		mat.set_shader_parameter("valley",g.mission==1)
	hide()

func put(i:int,p:Vector3,t:float,b:Vector3,d:float):
	data[i]=p.x
	data[i+1]=p.y
	data[i+2]=p.z
	data[i+3]=t
	data[i+4]=b.x
	data[i+5]=b.y
	data[i+6]=b.z
	data[i+7]=d

func capture(jet,id:int,seed_:int,velocity:Vector3):
	var f:Track=tracks.get(id)
	if not f:
		if not free:return
		f=Track.new()
		f.seed=1.371*seed_
		f.row=free.pop_back()
		tracks[id]=f
	var dt:=clock-f.last
	if dt==0.:return
	var fresh:bool=dt<0. or dt>.45 or f.pos.distance_squared_to(jet.position)>pow(800.*dt+10.,2.)
	if fresh:
		f.start=clock
		f.tick=0
	f.sample(jet,velocity,dt,clock)
	if id and f.amount>.028 and sheets<16:
		var pose:Transform3D=jet.transform
		if jet.index>=4:pose.basis=pose.basis.scaled(Vector3.ONE*1.59)
		clouds.set_instance_transform(sheets,pose)
		clouds.set_instance_custom_data(sheets,Color(f.amount,f.curve.y,.86*f.curve.x,jet.index+seed_*1.27/64.))
		sheets+=1
	var high:=smoothstep(1100.,3900.,f.pos.y)
	var opacity:=.42+.43*high if id==0 else .046+.46*high+.114*absf(sin(jet.turn))
	var bend:Vector3=Vector3.ZERO if id==0 else jet.basis*f.curve
	var end:=floori((clock-f.start+1.e-8)/STEP)
	var duplicate:=absf(clock-f.start-end*STEP)<1.e-8
	for j in 2:
		var side:=j*2-1
		var tip:Vector3=jet.transform*(A.wingtip(jet,side)*(1.59 if jet.index>=4 else 1.))
		var strength:=opacity+(.56*f.amount*(1.+.29*side*f.curve.x) if id else 0.)
		var base:=(f.row+j)*STRIDE
		for sample in range(f.tick,end+1):
			var t:=f.start+sample*STEP
			var a:=1. if fresh else clampf(1.-(clock-t)/dt,0.,1.)
			put(base+12+(sample%CAP)*8,f.tips[j].lerp(tip,a),t,f.prev_bend.lerp(bend,a),lerpf(f.power[j],strength,a))
		f.tips[j]=tip
		f.power[j]=strength
		data[base]=posmod(end-int(duplicate),CAP)
		data[base+1]=mini(end+2-int(duplicate),CAP)
		data[base+2]=f.seed+j*.69
		data[base+3]=side
		put(base+4,tip,clock,bend,strength)
	f.prev_bend=bend
	f.tick=end+1

func advance(g,dt:float):
	clock=g.duo.simulation_time
	if dt<=0.:return
	for id in tracks.keys():
		var f:Track=tracks[id]
		if clock-f.last>=6.:
			data[f.row*STRIDE+1]=0.
			data[(f.row+1)*STRIDE+1]=0.
			free.append(f.row)
			tracks.erase(id)
	sheets=0
	for u in g.friends+g.enemies:
		if not u.air or not u.alive or not u.body is A.Unit:continue
		if u.pos.distance_squared_to(g.pos)>36000000.:continue
		capture(u.body,u.slot,u.site if u.friend else 13+u.slot%17,u.vel)
	if g.human:capture(g.hero,0,10,Vector3.ZERO)
	clouds.visible_instance_count=sheets
	visible=not tracks.is_empty()
	if not visible:return
	var sky=g.sky
	var changed:bool=_front!=sky.lane.eye
	_front=sky.lane.eye
	var angle:float=sky.lane.time*.0096
	mist.set_shader_parameter("quality",float(g.host.quality))
	for mat in [film,mist]:
		mat.set_shader_parameter("clock",clock)
		mat.set_shader_parameter("cyclone",sky.lane.eye)
		mat.set_shader_parameter("vortex",Vector2(cos(angle),sin(angle)))
		# The rotating wall has its own texture and is centered on the
		# eye, not on the translated day cloud deck.
		if changed:mat.set_shader_parameter("volume",sky._cloud.get_shader_parameter("front" if _front else "volume"))
		mat.set_shader_parameter("deck",-sky._center if _front else sky._cloud.get_shader_parameter("deck"))
		for key in ["lift","wind"]:mat.set_shader_parameter(key,sky._cloud.get_shader_parameter(key))
	table.update(snapshot())
