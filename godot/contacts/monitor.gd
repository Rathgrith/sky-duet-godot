extends RefCounted
## The view is rendered by its own small world. Only the visible model
## participates. No duplicate actors, gameplay, smoke, glows or scripts.
const Contacts=preload("res://contacts/models.gd")
const M=preload("res://air/motion.gd")
var screen:SubViewport
var camera:Camera3D
var mount:Node3D
var subject
var side:=1.
var age:=0.
var elapsed:=0.
var updates:=0
var nodes:Array[MeshInstance3D]=[]
var pieces:Array[MeshInstance3D]=[]
var supports:Array=[]
var cache:Dictionary={}
var card:=Rect2()
var lane:=1
var ready:=false
var first_view:=true
var identity:=""
var hull_key:=""
var last_visible:=-10.
var batch_root:Node3D
const CitadelView=preload("res://contacts/citadel_view.gd")
const MotorView=preload("res://contacts/motor_view.gd")

func lamp(axis:Vector3,tint:Color,energy:float):
	var lamp_node:=DirectionalLight3D.new()
	screen.add_child(lamp_node)
	lamp_node.basis=Basis.looking_at(-axis.normalized(),Vector3.UP)
	lamp_node.light_color=tint
	lamp_node.light_energy=energy

func setup(g):
	screen=SubViewport.new()
	screen.name="ContactCamera"
	screen.size=Vector2i(384,192)
	screen.own_world_3d=true
	screen.transparent_bg=true
	screen.handle_input_locally=false
	screen.gui_disable_input=true
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
	screen.msaa_3d=Viewport.MSAA_2X if g.host.quality else Viewport.MSAA_DISABLED
	g.add_child(screen)
	mount=Node3D.new()
	screen.add_child(mount)
	camera=Camera3D.new()
	camera.fov=23.
	camera.current=true
	screen.add_child(camera)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0.,0.,0.,0.)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d3e5ff")
	env.ambient_light_energy=.94
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	camera.environment=env
	lamp(Vector3(-.52,.85,.51),Color("ffeed2"),1.45)
	lamp(Vector3(.61,.44,-.82),Color("abdaff"),1.74)

func reset():
	if not subject and pieces.is_empty() and not batch_root:return
	if is_instance_valid(batch_root):batch_root.queue_free()
	batch_root=null
	card=Rect2()
	ready=false
	subject=null
	nodes.clear()
	supports.clear()
	first_view=true
	for part in pieces:part.queue_free()
	pieces.clear()
	age=0.
	elapsed=0.
	lane=1
	if screen:screen.render_target_update_mode=SubViewport.UPDATE_DISABLED

func available(g)->bool:
	var e=g.target
	return g.mission!=2 and not g.down and not g.hide_hud and not g.cut and not g.pass_cam.active and (not g.seat.active or g.tracking) and e and e.alive and not e.offline and is_instance_valid(e.body) and g.tracker.look>.1 and g.detach<=0. and g.return_t<=0. and not g.phase_done and not g.duo.recall and not g.bastion.regroup

# Some battle units have a hidden collision anchor. Their visible parts
# live under their own sector, batch renderer or moving fortress socket.
func physical_parts(g,e)->Array:
	if hull_key:return [e.body.get_node("Airframe")]
	if g.mission==0 and e.kind in ["SEAL","AA","CIWS"]:
		var deck:=CitadelView.subject(g,e)
		if deck:return deck
	if g.mission==1 and g.ridge_fall and not e.air:
		if g.ridge_fall.sites.has(e):
			var shrine=g.ridge_fall.sites[e]
			return shrine.find_children("*","MeshInstance3D",true,false)
		if e.owner_ and e.owner_.kind=="CORE" and g.ridge.garrison:
			for station in g.ridge.garrison.stations:
				if station.contact==e:return [station.base,station.shaft,station.head]
		if not e.body.visible:
			var models:=MotorView.subject(g,e)
			if models:
				batch_root=models.front().get_parent()
				return models
	var surfaces:Array=e.body.find_children("*","MeshInstance3D",true,false)
	if e.body is MeshInstance3D:surfaces.push_front(e.body)
	return surfaces

# Isolate local surfaces with a shared material and mesh. Trim transparent
# effects and the distant silhouette. Runtime rig matrices stay live.
func attach(g,e):
	if not screen:setup(g)
	subject=e
	hull_key=e.body.role if e.body is Contacts.Flight else ""
	identity=e.name_
	for src in physical_parts(g,e):
		if not src.mesh or src.mesh is QuadMesh or src.name==&"Silhouette" or src.visibility_range_begin>0. or src.mesh is ImmediateMesh:continue
		if not src.visible and e.kind!="SEAL" and not batch_root:continue
		if not src.mesh.get_surface_count():continue
		var paint=src.get_active_material(0)
		if paint is BaseMaterial3D and paint.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA:continue
		if paint is ShaderMaterial and paint.shader and ("blend_add" in paint.shader.code or "depth_draw_never" in paint.shader.code):continue
		var part:=MeshInstance3D.new()
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.mesh=src.mesh
		part.material_override=src.material_override
		if hull_key and not e.body.civil:
			# Use the same live hinges under studio lights, without distant mist.
			part.material_override=paint.duplicate()
			part.material_override.set_shader_parameter("air_light",Vector3(1.,1.,0.))
			part.material_override.set_shader_parameter("moon",0.)
		part.extra_cull_margin=5.
		for j in src.mesh.get_surface_count():
			var material=src.get_surface_override_material(j)
			if material:part.set_surface_override_material(j,material)
		mount.add_child(part)
		nodes.append(src)
		pieces.append(part)
		supports.append(shape(src.mesh,not hull_key.is_empty()))
		if pieces.size()>=128:break

func shape(mesh:Mesh,hinged:bool)->Dictionary:
	var key:=mesh.get_instance_id()
	if cache.has(key):return cache[key]
	var data:Dictionary={}
	var bounds:=mesh.get_aabb()
	var verts:=PackedVector3Array()
	if hinged:
		var all=mesh.surface_get_arrays(0)
		var points:PackedVector3Array=all[Mesh.ARRAY_VERTEX]
		var joints:PackedVector2Array=all[Mesh.ARRAY_TEX_UV2]
		for joint in [-1,0,1,2]:
			var distinct:Dictionary={}
			for i in points.size():
				if roundi(joints[i].x)==joint:distinct[points[i]]=true
			if distinct:data[joint]=PackedVector3Array(distinct.keys())
	else:
		for corner in 8:verts.append(bounds.get_endpoint(corner))
		data[0]=verts
	if cache.size()>=100:cache.clear()
	cache[key]=data
	return data

func place(e,dt:float):
	var lateral:=Vector3.RIGHT
	var sight:Vector3=(e.pos-last_eye).normalized()
	if first_view:side=-1. if (-sight).dot(e.body.global_basis.x)<0. else 1.
	var orientation:Basis=e.body.global_basis.orthonormalized()
	var pose:Basis
	if e.air:
		var axis:=Vector3.UP if absf(sight.y)<.99999 else lateral
		var observer:=Basis.looking_at(sight,axis)
		pose=M.attitude(.59*side,.33,-.058*side)*observer.inverse()*orientation
		if not hull_key:
			var n:=pose.y
			var lift:=clampf(.38-n.z,0.,.29)*smoothstep(-.38,.02,n.z)
			if lift>0.:pose=Basis(Vector3(n.y,-n.x,0.).normalized(),lift)*pose
	else:
		var v:Vector3=orientation.inverse()*(-sight)
		if e.kind in ["SEAL","GATE","FORTRESS"]:
			pose=M.attitude(side*.23+v.x*.41,.16+.24*v.y,-.041)
		else:pose=M.attitude(0.,.24+.26*clampf(v.y,0.,1.))*M.attitude(atan2(v.x,v.z)+.21)
	if first_view:mount.basis=pose
	else:
		var rotation=mount.quaternion
		var target_q=pose.orthonormalized().get_rotation_quaternion()
		var angle=rotation.angle_to(target_q)
		mount.quaternion=rotation.slerp(target_q,minf(1.-exp(-11.*dt),4.9*dt/maxf(.00001,angle))).normalized()

# Frustum fitting in the rolled vehicle frame, after applying hinges.
# Contract slowly as the silhouette narrows, expand instantly at the edge.
var last_eye:Vector3
var extents:=Vector4.ZERO
func frame(e,dt:float):
	var sx:=tan(deg_to_rad(11.5))*.81*2.*1.08
	var sy:=tan(deg_to_rad(11.5))*.81
	var lo:=Vector2(INF,INF)
	var hi:=-lo
	var relative:Transform3D=e.body.global_transform.affine_inverse()
	for i in nodes.size():
		var local:Transform3D=relative*nodes[i].global_transform
		pieces[i].visible=nodes[i].visible
		if not pieces[i].visible:continue
		pieces[i].transform=local
		var to_view:Transform3D=mount.transform*local
		var groups:Dictionary=supports[i]
		for group in groups:
			var m:=to_view
			if group:
				var joint:String={-1:"port",1:"starboard",2:"dial"}[group]
				var hinge:Basis=e.body.lacquer.get_shader_parameter(joint)
				pieces[i].material_override.set_shader_parameter(joint,hinge)
				var pivot:=Vector3(0.,1.22,2.8) if group==2 else Vector3(3.17*group,.51,-1.67)
				m=to_view*Transform3D(hinge,pivot-hinge*pivot)
			var data:PackedVector3Array=groups[group]
			var transformed:PackedVector3Array=m*data
			for p:Vector3 in transformed:
				lo.x=minf(lo.x,p.x-sx*p.z)
				hi.x=maxf(hi.x,p.x+sx*p.z)
				lo.y=minf(lo.y,p.y-sy*p.z)
				hi.y=maxf(hi.y,p.y+sy*p.z)
	if not lo.is_finite():return false
	extents=Vector4(lo.x,lo.y,hi.x,hi.y)
	var fit:=maxf(.2,.5*maxf((hi.x-lo.x)/sx,(hi.y-lo.y)/sy))
	var z:=fit if first_view else maxf(fit,lerpf(camera.position.z,fit,1.-exp(-12.*dt)))
	camera.position=Vector3((lo.x+hi.x)*.5,(lo.y+hi.y)*.5,z)
	camera.near=maxf(.03,z*.024)
	camera.far=maxf(20.,z*3.)
	return true

func update(g,dt:float):
	if not available(g):
		reset()
		return
	var e=g.target
	if subject!=e or nodes.any(func(x):return not is_instance_valid(x)) or g.time-last_visible>.4:
		reset()
		attach(g,e)
	last_visible=g.time
	age+=dt
	if not nodes:return
	elapsed+=dt
	if not first_view and elapsed+.0005<1./(20. if g.host.quality>0 else 12.):return
	last_eye=g.pos
	place(e,elapsed)
	if batch_root:MotorView.sync(g,e,nodes)
	if not frame(e,elapsed):
		ready=false
		return
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	first_view=false
	ready=true
	updates+=1
	elapsed=0.
