extends SubViewport
## Mirror just the live skyline, animated wheel, lights and ships. Reuse their
## geometry in the enclosing world. The sea itself never enters this viewport.
const HARBOR := 1<<14
var eye:=Camera3D.new()
var sea:ShaderMaterial

func setup(group:Node3D,water:ShaderMaterial) -> void:
	sea=water
	for part in group.find_children("*","VisualInstance3D",true,false):
		part.layers |= HARBOR
	disable_3d=false
	transparent_bg=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	gui_disable_input=true
	handle_input_locally=false
	eye.cull_mask=HARBOR
	eye.environment=Environment.new()
	eye.environment.background_mode=Environment.BG_COLOR
	add_child(eye)
	eye.current=true
	sea.set_shader_parameter("bay_mirror",get_texture())

func project(source:Camera3D,pose:Transform3D,extent:Vector2,quality:float) -> void:
	var p:=pose.origin
	var fade:=1.-smoothstep(2350.,3100.,p.y)
	fade*=1.-smoothstep(23500.,26000.,Vector2(p.x,p.z+4600.).length())
	if extent.x*quality<=520.:fade=0.
	sea.set_shader_parameter("mirror_gain",fade)
	if fade<=0.:
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	var next:=Vector2i((extent*minf(quality*.5,960./extent.x)).ceil())
	if size!=next:size=next
	var q:=pose.basis.get_rotation_quaternion()
	eye.transform=Transform3D(Basis(Quaternion(-q.x,q.y,-q.z,q.w)),Vector3(p.x,-p.y,p.z))
	eye.keep_aspect=source.keep_aspect
	eye.fov=source.fov
	eye.far=minf(16000.,source.far)
	eye.near=maxf(.25,source.near)
	# The pilot camera may be moved after the game tick by replay or photo
	# mode. Flush the mirror before the render thread consumes this frame.
	eye.force_update_transform()
	render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
