extends MeshInstance3D
## The photo camera is frozen. Render a new jet pass only when the framing
## changes. Restrict it to the live aircraft so water cannot sample itself.
const JET:=1<<15
const LIGHT=preload("res://album/receiver.gdshader")
var ink:=ShaderMaterial.new()
var buffer:SubViewport
var eye:Camera3D
var _masks:Dictionary={}
var last_pose:=Transform3D.IDENTITY

func attach(book):
	var sky=book.game.sky
	var panel:=QuadMesh.new()
	panel.size=Vector2(2.,2.)
	mesh=panel
	custom_aabb=AABB(Vector3.ONE*-65000.,Vector3.ONE*130000.)
	ignore_occlusion_culling=true
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override=ink
	ink.shader=LIGHT
	ink.render_priority=-118
	ink.set_shader_parameter("ripples",sky._sea.get_shader_parameter("ocean"))
	ink.set_shader_parameter("level",sky.water_level)
	book.add_child(self)

func _mirror(book):
	buffer=SubViewport.new()
	buffer.gui_disable_input=true
	buffer.transparent_bg=true
	buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	buffer.size=Vector2i(1024,576)
	buffer.msaa_3d=Viewport.MSAA_DISABLED
	add_child(buffer)
	eye=Camera3D.new()
	eye.cull_mask=JET
	buffer.add_child(eye)
	eye.current=true
	for item in book.game.hero.find_children("*","VisualInstance3D",true,false):
		_masks[item]=item.layers
		item.layers|=JET
	ink.set_shader_parameter("silhouette",buffer.get_texture())

func frame(book):
	var craft:Node3D=book.subjects[book.focus][0]
	var p:=craft.global_position
	ink.set_shader_parameter("aircraft",Vector4(p.x,p.y,p.z,book.scenic.span(book)))
	var night:bool=book.game.sky._night
	if buffer and last_pose.is_equal_approx(book.camera.global_transform) and eye.fov==book.camera.fov and ink.get_shader_parameter("night")==night:return
	ink.set_shader_parameter("night",night)
	if not buffer:_mirror(book)
	eye.environment=book.camera.environment.duplicate(false)
	eye.environment.background_mode=Environment.BG_COLOR
	eye.environment.background_color=Color.TRANSPARENT
	eye.environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	var cam:Camera3D=book.camera

	last_pose=cam.global_transform
	var q:=last_pose.basis.get_rotation_quaternion()
	var origin:=last_pose.origin
	origin.y=2.*book.game.sky.water_level-origin.y
	eye.transform=Transform3D(Basis(Quaternion(-q.x,q.y,-q.z,q.w)),origin)
	eye.keep_aspect=cam.keep_aspect
	eye.fov=cam.fov
	eye.near=cam.near
	eye.far=cam.far
	buffer.render_target_update_mode=SubViewport.UPDATE_ONCE

func release():
	hide()
	for part in _masks:
		if is_instance_valid(part):part.layers=_masks[part]
	_masks.clear()
	queue_free()
