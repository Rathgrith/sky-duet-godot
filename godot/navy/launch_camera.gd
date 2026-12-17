extends RefCounted
## The live deck has its own render target. It shares the real meshes,
## paint, vapour and animated lights, without rendering the terrain or AI.
const Ships=preload("res://navy/flotilla.gd")
const SEA=preload("res://navy/apron_sea.gdshader")
var screen:SubViewport
var camera:Camera3D
var water:=ShaderMaterial.new()
var main:=DirectionalLight3D.new()
var rim:=DirectionalLight3D.new()
var mounts:Array[Node3D]=[]
var watched:Array=[]
var source:Ships
var last:=-1.
var last_seen:=-1.
var wanted:=false
var updates:=0
var ready:=false
var draw_frame:=-1
var zoom:=1.
var parts:Node3D
var apron:ShaderMaterial

func setup(g,deck):
	screen=SubViewport.new()
	screen.name="LaunchCamera"
	screen.size=Vector2i(384,192)
	screen.own_world_3d=true
	screen.gui_disable_input=true
	screen.handle_input_locally=false
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
	screen.msaa_3d=Viewport.MSAA_2X if g.host.quality else Viewport.MSAA_DISABLED
	g.add_child(screen)
	camera=Camera3D.new()
	camera.near=.1
	camera.far=10000.
	camera.fov=36.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("71acd0")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("deeeff")
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	camera.environment=env
	screen.add_child(camera)
	screen.add_child(main)
	screen.add_child(rim)
	var sea:=MeshInstance3D.new()
	var patch:=PlaneMesh.new()
	patch.size=Vector2(6400,6400)
	sea.mesh=patch
	water.shader=SEA
	water.set_shader_parameter("spray",Ships.SPRAY)
	sea.material_override=water
	screen.add_child(sea)
	for j in 2:
		var pivot:=Node3D.new()
		mounts.append(pivot)
		screen.add_child(pivot)
	watched.resize(2)
	_group(deck)

func _copy(root:Node3D,host:Node3D,plane:bool):
	var finish:ShaderMaterial
	var inv:=root.global_transform.affine_inverse()
	for src:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if not src.mesh or src.name==&"Silhouette" or src.visibility_range_begin>0.:continue
		if plane and src.name!=&"Navigation" and src.get_parent()==root.get_node("Formation"):continue
		var piece:=MeshInstance3D.new()
		piece.mesh=src.mesh
		piece.material_override=src.material_override
		# The monitor lights the same hull with its own exposure.
		if not plane and src.material_override is ShaderMaterial and src.material_override.shader in [Ships.CHEVRONS,Ships.COAT]:
			var surface:ShaderMaterial=src.material_override.duplicate()
			surface.set_shader_parameter("sky_bounce",Vector3(.084,.033,.044) if source.night else Vector3(.02,.045,.076))
			if surface.shader==Ships.CHEVRONS:apron=surface
			piece.material_override=surface
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.transform=inv*src.global_transform
		piece.custom_aabb=src.custom_aabb
		piece.extra_cull_margin=src.extra_cull_margin
		for j in src.mesh.get_surface_count():
			var mat=src.get_surface_override_material(j)
			if mat:
				if plane and root.has_meta(&"deck_finish") and mat==root.get_meta(&"deck_finish"):
					if not finish:
						finish=mat.duplicate()
						finish.set_shader_parameter("deck_fill",Vector3.ZERO)
					mat=finish
				piece.set_surface_override_material(j,mat)
		host.add_child(piece)

func _group(deck):
	if parts:
		parts.hide()
		parts.queue_free()
	source=deck.group
	parts=Node3D.new()
	screen.add_child(parts)
	_copy(source,parts,false)
	water.set_shader_parameter("harbor",float(deck.port))
	water.set_shader_parameter("night",float(source.night))

func _light(g):
	var env:=camera.environment
	var night:bool=source.night
	var key=(source.global_basis.inverse()*g.sky.SUN).normalized()
	main.basis=Basis.looking_at(-key,Vector3.UP)
	main.light_color=g.sky._sun.light_color
	main.light_energy=g.sky._sun.light_energy*(.94 if night else .62)
	rim.basis=Basis.looking_at(Vector3(key.x,-.48,key.z).normalized(),Vector3.UP)
	rim.light_color=Color("7abaff") if night else Color("acd7ff")
	rim.light_energy=.28 if night else .32
	env.background_color=g.sky._environment.fog_light_color
	env.ambient_light_color=Color("96bcf8") if night else Color("dbedff")
	env.ambient_light_energy=.18 if night else .42
	water.set_shader_parameter("key",key)
	water.set_shader_parameter("moment",source.clock)

static func follow(camera_:Camera3D,at:Vector3,other:Vector3,pair:bool,age:float,quiet:bool):
	var approach:=.57 if quiet else smoothstep(.16,1.85,age)
	var lift:=0. if quiet else smoothstep(1.9,2.83,age)
	var wide:=1.-lift if pair else 0.
	var focus:=at.lerp(other,wide*.51)
	camera_.position=focus+Vector3(-65.+31.*approach-24.*wide-7.*lift,44.-21.*approach+20.*wide+8.*lift,62.-41.*approach+19.*wide+14.*lift)
	camera_.look_at(focus-Vector3(0.,.68+1.17*lift,(1. if pair else 2.1)*(1.-lift)))

func _release_plane(host:Node3D):
	# The preview owns a private deck finish. Detach the surface overrides
	# while the render instance still exists, before its last owner is freed.
	for part:MeshInstance3D in host.get_children():
		part.hide()
		for j in part.mesh.get_surface_count():
			if part.get_surface_override_material(j):
				part.set_surface_override_material(j,null)
		part.queue_free()

func retire():
	sleep()
	for i in 2:
		watched[i]=null
		mounts[i].hide()
		_release_plane(mounts[i])

func sleep():
	draw_frame=-1
	ready=false
	wanted=false
	last=-1.
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED

func advance(g,deck):
	if not is_instance_valid(source) or source!=deck.group:_group(deck)
	if draw_frame>=0 and Engine.get_frames_drawn()>draw_frame:ready=true
	if last>=0. and watched[0]==deck.flight:
		# A hidden HUD should not keep drawing a second scene.
		if source.clock-last_seen>.13 or not wanted:return
		if source.clock-last+.00001<1./(20. if g.host.quality else 12.):return
	_render(g,deck)

func _render(g,deck):
	if apron:apron.set_shader_parameter("sortie",deck.jets)
	for i in 2:
		var unit=deck.current[i] if i<deck.current.size() else null
		var host:=mounts[i]
		host.visible=unit!=null
		if unit!=watched[i]:
			if i==0:ready=false
			_release_plane(host)
			watched[i]=unit
			if unit:_copy(unit.body,host,true)
		if unit:host.transform=deck.poses[i]
	_light(g)
	camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(18.))/zoom))
	follow(camera,deck.poses[0].origin,deck.poses[1].origin,deck.pair,deck.age,not g.host.hud_shake)
	last=source.clock
	draw_frame=Engine.get_frames_drawn()
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	updates+=1

func show_frame(g,deck,box:Rect2)->Texture2D:
	var z:=clampf(2.*(box.size.y-26.)/maxf(box.size.x,1.),.4,1.)
	if not is_equal_approx(z,zoom):
		zoom=z
		camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(18.))/zoom))
	if not wanted or source.clock-last_seen>.13:
		if source.clock-last>.13:last=-1.
		wanted=true
	last_seen=source.clock
	# In UPDATE_ONCE the new camera texture is drawn ahead of the HUD
	# by the same render pass. Keeping it attached prevents a blank frame.
	if last>=0. and (Engine.get_frames_drawn()>draw_frame or screen.render_target_update_mode==SubViewport.UPDATE_ONCE):ready=true
	if not ready or watched[0]!=deck.flight or last<0.:return null
	return screen.get_texture()
