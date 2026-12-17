extends RefCounted
## One event for the outer flight pair or the East Harbor departure.
## All visuals share the actual actor transforms in carrier space.
const Ships=preload("res://navy/flotilla.gd")
const Preview=preload("res://navy/launch_camera.gd")
const Aircraft=preload("res://contacts/models.gd")
const Steam=preload("res://navy/steam.gdshader")
var flight
var pair:=false
var age:=0.
var duration:=3.2
var elapsed:=7.
var serial:=0
var name_:=""
var port:=false
var active:Array=[]
var jets:=PackedVector4Array()
var plumes:=PackedVector4Array()
var poses:Array[Transform3D]=[]
var group:Ships
var pressure:MeshInstance3D
var observer:Preview
var updates:=0
var new_call:=false
var current:Array=[]

func _init():
	jets.resize(2)
	plumes.resize(4)
	poses.resize(2)

func depart(g,u):
	if not active:
		port=g.mission==1
		name_=u.name_
		serial+=1
		updates=0
		age=0.
		elapsed=0.
		new_call=true
	if not active.has(u):active.append(u)

func _clear():
	flight=null
	pair=false
	jets.fill(Vector4.ZERO)
	plumes.fill(Vector4.ZERO)
	current.clear()
	if is_instance_valid(group):group.set_sortie(jets,plumes)
	if is_instance_valid(pressure):pressure.hide()
	if observer:
		updates=observer.updates
		observer.retire()
		observer.screen.queue_free()
		observer=null

func advance(g,real:float):
	if new_call:new_call=false
	else:elapsed=minf(7.,elapsed+real)
	if not is_instance_valid(g.sky.deck) or not g.sky.deck is Ships:
		if flight or active:_clear()
		active.clear()
		return
	if not is_instance_valid(group) or group!=g.sky.deck:
		group=g.sky.deck
		pressure=null
	var t:float=g.duo.simulation_time
	group.sample(t)
	if not active:return
	current.clear()
	for u in active:
		if u.alive and not u.retreat and not u.offline and u.launch>0. and is_instance_valid(u.body) and u.body.has_meta(&"liftoff"):
			current.append(u)
		elif is_instance_valid(u.body) and u.body.has_meta(&"deck_finish"):
			u.body.get_meta(&"deck_finish").set_shader_parameter("deck_fill",Vector3.ZERO)
	active.assign(current)
	if not current:
		_clear()
		return
	flight=current[0]
	pair=current.size()>1
	age=duration-flight.launch
	var inverse:=group.global_transform.affine_inverse()
	jets.fill(Vector4.ZERO)
	plumes.fill(Vector4.ZERO)
	for i in mini(current.size(),2):
		var u=current[i]
		var pose:=inverse*Transform3D(u.body.global_basis,u.pos)
		poses[i]=pose
		var gain:=smoothstep(0.,.13,duration-u.launch)*smoothstep(0.,.35,u.launch)
		if u.body.has_meta(&"deck_finish"):
			var bounce:=Vector3(.46,.85,1.38) if group.night else Vector3(.22,.33,.47)
			u.body.get_meta(&"deck_finish").set_shader_parameter("deck_fill",bounce*smoothstep(0.,.82,u.launch))
		var p:=pose.origin
		jets[i]=Vector4(p.x,p.y,p.z,gain)
		var large:bool=u.body.index==4
		for j in 2:
			var tip:=pose*(Vector3((j*2-1)*(1.48 if large else 1.05),-.067,9.58 if large else 8.37)*Aircraft.ACE_SCALE)
			plumes[i*2+j]=Vector4(tip.x,tip.y,tip.z,gain)
	group.set_sortie(jets,plumes)
	if not pressure:
		pressure=steam(group.night)
		group.add_child(pressure)
	pressure.visible=age<2.55
	var mist:=pressure.material_override
	mist.set_shader_parameter("moment",t)
	mist.set_shader_parameter("sortie",jets)
	if g.hide_hud or g.cut or g.down or g.human or g.seat.active or g.tracking or g.tracker.look>.1:
		if observer:observer.sleep()
		return
	if not observer:
		observer=Preview.new()
		observer.setup(g,self)
	observer.advance(g,self)

func display(g,box:Rect2)->Texture2D:
	if not observer or not flight or not flight.alive or g.cut:return null
	return observer.show_frame(g,self,box)

static var sheet:ArrayMesh
static func steam(night:bool)->MeshInstance3D:
	if not sheet:
		var source:=SurfaceTool.new()
		source.begin(Mesh.PRIMITIVE_TRIANGLES)
		for slot in 2:
			for j in 32:
				for uv:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
					source.set_uv(uv)
					source.add_vertex(Vector3(slot,j,1 if j%2 else -1))
		sheet=source.commit()
	var node:=MeshInstance3D.new()
	node.name="DeckVapour"
	node.mesh=sheet
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb=AABB(Vector3(-42.,18.,-180.),Vector3(84.,30.,360.))
	var paint:=ShaderMaterial.new()
	paint.shader=Steam
	paint.set_shader_parameter("spray",Ships.SPRAY)
	paint.set_shader_parameter("night",float(night))
	node.material_override=paint
	return node
