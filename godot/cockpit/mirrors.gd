extends SubViewport
## One panorama for both mirrors. Nested viewports render clouds first, the
## shared outdoor world next, then the isolated interior with the silver.
const FRONT := 1 << 16
const AFT := 1 << 17
const LIFT := [2.08,1.94,1.88,1.86]
const TILT := [-.054,-.079,-.108,-.122]
const SILVER := preload("res://cockpit/silver.gdshader")
const FRAME := preload("res://cockpit/housing.gd")
const WIDTH := [256,384,576]
const RATE := [12.,22.,30.]

var eye:=Camera3D.new()
var details:=Node3D.new()
var panes:=MeshInstance3D.new()
var silver:=ShaderMaterial.new()
var satin:=ShaderMaterial.new()
var clouds:=SubViewport.new()
var weather:ShaderMaterial
var composite:ShaderMaterial
var water:ShaderMaterial
var parts:Dictionary={}
var outside:Dictionary={}
var bounds:Array
var source:Camera3D
var original_mask:int
var last_pose:Transform3D
var last_time:=-1.
var last_style:=-1
var renders:=0

func _instance(mesh:Mesh,material:Material)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=material
	node.layers=AFT
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	details.add_child(node)
	return node

func setup(seat):
	var g=seat.g
	source=g.cam
	original_mask=source.cull_mask
	world_3d=g.sky.get_world_3d()
	render_target_update_mode=UPDATE_DISABLED
	gui_disable_input=true
	handle_input_locally=false
	seat.stage.add_child(self)
	eye.fov=30.
	eye.far=20000.
	eye.cull_mask=1|AFT
	add_child(eye)
	eye.current=true
	if g.host.night:
		# Increase the diffuse sky return on shaded wings without brightening
		# the sky or the distant water, which emit their own radiance.
		eye.environment=g.sky._environment.duplicate(false)
		eye.environment.ambient_light_color=Color("a8c9ff")
		eye.environment.ambient_light_sky_contribution=.66
		eye.environment.ambient_light_energy=1.32
	add_child(details)
	details.hide()
	satin.shader=preload("res://cockpit/satin.gdshader")
	silver.shader=SILVER
	silver.set_shader_parameter("panorama",get_texture())
	panes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seat.stage.add_child(panes)
	_atmosphere(g.sky)
	_landscape(g.sky)
	# Only the instances are private. Meshes, paint, decals and animated
	# wing transforms all come directly from the current player aircraft.
	for part:MeshInstance3D in g.hero.get_child(0).find_children("*","MeshInstance3D",true,false):
		if not part.mesh or part.name==&"Silhouette":continue
		parts[part]=_instance(part.mesh,part.material_override)

func _atmosphere(sky):
	clouds.disable_3d=true
	clouds.transparent_bg=true
	clouds.render_target_update_mode=UPDATE_DISABLED
	clouds.gui_disable_input=true
	add_child(clouds)
	weather=sky._cloud.duplicate(false)
	# Mirror rays have a different pose and footprint from the main view.
	weather.set_shader_parameter("last_field",null)
	weather.set_shader_parameter("feedback",0.)
	weather.set_shader_parameter("quality",0.)
	weather.set_shader_parameter("strata",0.)
	var rays:=ColorRect.new()
	rays.material=weather
	clouds.add_child(rays)
	rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	composite=sky._overlay.duplicate(false)
	composite.set_shader_parameter("reuse",0.)
	composite.set_shader_parameter("incident",0.)
	composite.set_shader_parameter("layer",clouds.get_texture())
	composite.set_shader_parameter("aperture",Vector3.ZERO)
	composite.set_shader_parameter("falloff",0.)
	composite.set_shader_parameter("pan_blur",Vector2.ZERO)
	composite.set_shader_parameter("horizon",Vector2(sky.water_level,eye.far))

func _landscape(sky):
	# A 4x coarser grid retains the same elevation field and tile seams.
	# Sea and cloud projections in the front camera cannot be reused.
	var coarse:PlaneMesh
	water=sky._sea.duplicate(false)
	water.set_shader_parameter("bay_mirror",null)
	water.set_shader_parameter("mirror_gain",0.)
	for tile in sky.get_children():
		if not tile is MeshInstance3D:continue
		var mat:Material=tile.material_override
		var node:MeshInstance3D
		if not mat or not tile.mesh:continue
		if mat==sky._land and not tile.mesh is PlaneMesh:
			# Authored polar and canyon tiles have no plane subdivision fields.
			node=_instance(tile.mesh,mat)
		elif mat==sky._land:
			if coarse==null:
				coarse=PlaneMesh.new()
				coarse.size=tile.mesh.size
				coarse.subdivide_width=(tile.mesh.subdivide_width+1)/4-1
				coarse.subdivide_depth=(tile.mesh.subdivide_depth+1)/4-1
			node=_instance(coarse,mat)
		elif mat==sky._sea:
			node=_instance(tile.mesh,water)
		elif mat==sky._overlay:
			node=_instance(tile.mesh,composite)
			node.ignore_occlusion_culling=true
		else:
			continue
		outside[tile]=tile.layers
		tile.layers=FRONT
		node.global_transform=tile.global_transform
		node.custom_aabb=tile.custom_aabb

func _sync(dst:ShaderMaterial,src:ShaderMaterial,keys:Array):
	for key in keys:
		var value=src.get_shader_parameter(key)
		if value!=null:dst.set_shader_parameter(key,value)

func _forecast(sky):
	_sync(weather,sky._cloud,["center","weather","wind","storm_cover","eye_active","spin","arc","lane_axis","lane_params"])
	_sync(composite,sky._overlay,["weather","dusk","storm_cover","eye_active","arc","flash","seconds","far_tint"])
	_sync(water,sky._sea,["weather","wind","dusk","flash"])
	var projection:=eye.get_camera_projection()
	weather.set_shader_parameter("eye",eye.position)
	weather.set_shader_parameter("ray_forward",-eye.basis.z)
	weather.set_shader_parameter("ray_right",eye.basis.x/projection.x.x)
	weather.set_shader_parameter("ray_up",eye.basis.y/projection.y.y)
	clouds.render_target_update_mode=UPDATE_ONCE

func _visible(view:Camera3D)->bool:
	# Test the actual lip, so a side glance keeps just the near mirror.
	var frame:=Rect2(Vector2.ZERO,Vector2(1600,900))
	var inverse:=view.transform.affine_inverse()
	for outline in bounds:
		var first:=true
		var box:=Rect2()
		for corner in outline:
			var v:Vector3=inverse*corner
			if v.z>=-view.near:continue
			var p:=frame.get_center()+Vector2(v.x,-v.y)*900./-v.z
			box=Rect2(p,Vector2.ZERO) if first else box.expand(p)
			first=false
		if not first and box.intersects(frame):return true
	return false

func project(seat,sun:Vector3,light:float):
	var g=seat.g
	var style:int=seat.plane
	if style!=last_style:
		var frame=FRAME.new()
		panes.mesh=frame.build(style,satin,silver)
		bounds=frame.bounds
		silver.set_shader_parameter("inset",.184 if style==3 else .237)
		last_style=style
		last_time=-1.
	panes.visible=_visible(seat.view)
	if not panes.visible:
		last_time=-1.
		return
	var jet:Transform3D=g.hero.global_transform.orthonormalized()
	var socket:Vector2=g.EYES[style]
	var offset:Vector3=jet.affine_inverse()*g.cam.global_position-Vector3(0,socket.x,-socket.y)
	offset=offset.clamp(Vector3(-.25,-.2,-.25),Vector3(.25,.2,.25))
	silver.set_shader_parameter("lean",Vector2(offset.x*.18,-offset.y*.36))
	silver.set_shader_parameter("glint",Vector2(sun.x*.2,maxf(0.,-sun.z*.78)))
	satin.set_shader_parameter("daylight",0. if g.host.night else light)
	silver.set_shader_parameter("daylight",0. if g.host.night else light)
	silver.set_shader_parameter("transmission",Vector3(4.94,3.19,2.16) if g.host.night else Vector3.ONE)
	var level:=clampi(g.host.quality,0,2)
	var width:int=WIDTH[level]
	var elapsed:float=g.time-last_time
	if last_time>=0. and size.x==width and elapsed>=0. and elapsed+.000001<1./RATE[level]:
		if jet.origin.distance_squared_to(last_pose.origin)<=361. and jet.basis.get_rotation_quaternion().angle_to(last_pose.basis.get_rotation_quaternion())<=.042:return
	if size.x!=width or size.y!=roundi(width/4.4):
		size=Vector2i(width,roundi(width/4.4))
		clouds.size=Vector2i(width/2,roundi(width/8.8))
		# Resolve the oversampled panorama on the pane. Mobile MSAA can
		# prevent the cloud pass from sampling the opaque depth buffer.
		msaa_3d=Viewport.MSAA_DISABLED
	var mount:=Vector3(.65*offset.x,LIFT[style]+offset.y,-socket.y+offset.z)
	eye.transform=jet*Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,TILT[style]),mount)
	eye.near=socket.y+.48
	for src in parts:
		var target:MeshInstance3D=parts[src]
		target.global_transform=src.global_transform
		target.visible=src.visible
		for i in src.mesh.get_surface_count():
			var mat:Material=src.get_surface_override_material(i)
			if target.get_surface_override_material(i)!=mat:target.set_surface_override_material(i,mat)
	_forecast(g.sky)
	# Keep the pilot hidden in the forward camera, and prevent these layers
	# from leaking into independent photo, cutscene and recorder cameras.
	source.cull_mask&=~AFT
	details.show()
	if DisplayServer.get_name()=="headless":
		_finish()
	elif not RenderingServer.frame_post_draw.is_connected(_finish):
		RenderingServer.frame_post_draw.connect(_finish,CONNECT_ONE_SHOT)
	render_target_update_mode=UPDATE_ONCE
	last_time=g.time
	last_pose=jet
	renders+=1

func _finish():
	details.hide()
	if is_instance_valid(source):source.cull_mask|=original_mask&AFT

func _exit_tree():
	_finish()
	for tile in outside:
		if is_instance_valid(tile):tile.layers=outside[tile]
