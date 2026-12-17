extends SubViewport
## Restrict the water pass to the live aircraft. The caldera, skimming wake
## and the lake itself never enter the render target that the lake reads.
const AIRFRAME := 1 << 18
var eye := Camera3D.new()
var registered := false
var previous := []

func setup(sky):
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	eye.cull_mask = AIRFRAME
	eye.environment = sky._environment.duplicate(false)
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color.TRANSPARENT
	eye.environment.fog_enabled = false
	eye.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	add_child(eye)
	eye.current = true
	sky._sea.set_shader_parameter("lake_jet",get_texture())

func project(game, camera: Camera3D):
	var sea: ShaderMaterial = game.sky._sea
	var level: float = game.sky.water_level
	var p: Vector3 = game.hero.global_position
	var view := camera.get_camera_transform()
	var height := p.y - level
	var reach := view.origin.distance_to(p)
	var strength := smoothstep(.1,1.45,height)*(1.-smoothstep(29.,76.,height))*(1.-smoothstep(183.,495.,reach))
	# Photo mode and rear-view mirrors have their own cameras.
	if camera != game.cam or view.origin.y <= level or not game.hero.visible:
		strength = .0
	if strength <= .001:
		sea.set_shader_parameter("lake_image",Vector4.ZERO)
		previous.clear()
		return
	if not registered:
		for item in game.hero.find_children("*","VisualInstance3D",true,false):
			item.layers |= AIRFRAME
		registered = true
	var extent := camera.get_viewport().get_visible_rect().size
	var scale: float = [280.,384.,544.,704.][clampi(game.host.quality,0,3)]
	var target := Vector2i((extent*(scale/maxf(extent.x,extent.y))).round()).max(Vector2i(128,112))
	var state := [game.time,view,camera.fov,target]
	if previous == state: return
	previous = state
	if size != target: size = target
	var q := view.basis.get_rotation_quaternion()
	view.origin.y = level*2. - view.origin.y
	view.basis = Basis(Quaternion(-q.x,q.y,-q.z,q.w))
	eye.transform = view
	eye.keep_aspect = camera.keep_aspect
	eye.fov = camera.fov
	eye.near = camera.near
	eye.far = 1200.
	eye.force_update_transform()
	sea.set_shader_parameter("lake_image",Vector4(p.x,p.z,height,strength))
	render_target_update_mode = UPDATE_ONCE
