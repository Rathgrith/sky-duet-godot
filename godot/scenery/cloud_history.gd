extends RefCounted
## Reproject only the low-resolution cloud field. No opaque scenery, hardware
## depth, airframes, or HUD ever enter this buffer. The mirror has its own pose.
const SunField = preload("res://finish/pilot.gd")
var age := 0
var feedback := 0.
var _sample := 0
var _previous := Transform3D.IDENTITY
var _projection := Basis.IDENTITY
var _offset := Vector3.ZERO
var _eye := false
var _clock := 0.
var _spin := 0.
var _deck := Vector3.ZERO
var _frame := -1
var _lens := 1.
var _size := Vector2i.ZERO
var _camera_id := 0
var _spare: SubViewport

func reset():
	_frame=-1
	age=0
	feedback=0.

func attach(parent: Node, material: ShaderMaterial) -> SubViewport:
	var buffer := SubViewport.new()
	buffer.disable_3d = true
	buffer.transparent_bg = true
	buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	buffer.size = Vector2i(640,360)
	parent.add_child(buffer)
	var quad := ColorRect.new()
	quad.material = material
	buffer.add_child(quad)
	quad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return buffer

func configure(parent: Node, material: ShaderMaterial) -> SubViewport:
	_spare = attach(parent,material)
	return attach(parent,material)

# The previous camera receives the unjittered centre of the ray in metres.
# A new deck or a hard camera cut has no corresponding pixels to sample.
func update(view: Transform3D, projection: Projection, clock: float, frame: int,
	eye: bool, offset: Vector3, size: Vector2i, camera_id: int) -> void:
	var elapsed := clock-_clock
	var travel := view.origin.distance_to(_previous.origin)
	var turn := view.basis.get_rotation_quaternion().angle_to(_previous.basis.get_rotation_quaternion())
	var continuous := frame==_frame+1 and _size==size and camera_id==_camera_id and eye==_eye
	continuous = continuous and absf(elapsed)<.25 and travel<164. and turn<.35
	continuous = continuous and offset.distance_to(_deck)<50. and absf(projection.y.y/_lens-1.)<.115
	var steady := 1.-smoothstep(.4,11.,travel+turn*400.)
	age = mini(age+1,12) if continuous else 0
	feedback = minf(float(age)/(age+1.), maxf(0.,.81+.103*steady-turn*2.3)*(1.-smoothstep(32.,164.,travel)))
	_offset = view.origin-_previous.origin
	if not eye:
		_offset += offset-_deck+Vector3(9.,0.,2.)*elapsed
	_frame=frame
	_size=size
	_camera_id=camera_id
	_clock=clock
	_lens=projection.y.y
	_eye=eye
	_deck=offset
	_previous=view

func draw(world, size: Vector2i, camera: Camera3D, view: Transform3D, projection: Projection) -> void:
	var field: ShaderMaterial=world._cloud
	var sky: ShaderMaterial=world._overlay
	var current: SubViewport=_spare
	var old: SubViewport=world._buffer
	_spare=old
	world._buffer=current
	old.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if current.size!=size:current.size=size
	current.render_target_update_mode=SubViewport.UPDATE_ONCE
	var eye:bool=field.get_shader_parameter("eye_active")==true
	var spin:float=world.lane.time*.0096 if eye else 0.
	var turn:=spin-_spin
	_spin=spin
	var clock:float=field.get_shader_parameter("wind")
	var deck: Vector2=field.get_shader_parameter("deck")
	var offset:=Vector3(deck.x,-field.get_shader_parameter("lift"),deck.y)
	if eye:offset=Vector3(world._center.x,0.,world._center.y)
	update(view,projection,clock,Engine.get_frames_drawn(),eye,offset,size,camera.get_instance_id())
	if age>0:
		field.set_shader_parameter("previous_axes",_projection)
		field.set_shader_parameter("shift",_offset)
		if eye:field.set_shader_parameter("rotation_step",Vector2(cos(turn),sin(turn)))
	_projection=Basis.from_scale(Vector3(.5*projection.x.x,-.5*projection.y.y,-1.))*view.basis.inverse()
	field.set_shader_parameter("last_field",old.get_texture() if age>0 else null)
	field.set_shader_parameter("feedback",feedback)
	field.set_shader_parameter("strata",float(_sample))
	field.set_shader_parameter("quality",smoothstep(440.,800.,size.x))
	_sample=(_sample+1)%64
	sky.set_shader_parameter("layer",current.get_texture())
	if world._bolt:world._ion.set_shader_parameter("clouds",current.get_texture())
	if sky.shader==world.COMPOSITE:
		sky.set_shader_parameter("reuse",feedback)
		_cast(world,view,camera)

# Project the model's local axes onto the receiving plane, perpendicular
# to the sun. The shadow and glory are applied *after* the history resolve.
func _cast(world,view:Transform3D,camera:Camera3D) -> void:
	var g:Node=world.get_parent()
	var sky:ShaderMaterial=world._overlay
	sky.set_shader_parameter("incident",0.)
	if not g or not "pass_cam" in g or not "hero" in g or not "pilot" in g:return
	var album=g.host.album
	var photo:bool=album!=null and album.mode=="photo" and album.camera==camera
	if not photo and g.cam!=camera:return
	var unit:Node3D=g.pilot if g.human else g.hero
	if photo:unit=album.subjects[album.focus][0]
	if not is_instance_valid(unit) or not unit.is_visible_in_tree():return
	var span:float=2. if g.human else g.pass_cam.LENGTH[g.host.plane]
	if photo:
		if unit==album.bay_subject:return
		span=album.scenic.span(album)
	var delta:=view.origin-unit.global_position
	var reach:=delta.length()/span
	if reach>=17.:return
	var illumination:=SunField._visibility(unit.global_position,world._cloud,world.lane.cover)
	var incident:float=smoothstep(.28,.84,illumination.g)*(1.-smoothstep(.17,.4,illumination.r))
	incident*=(1.-world._weather.z*.86)*(1.-smoothstep(8.,17.,reach))*smoothstep(.35,.96,absf(unit.scale.x))
	if incident<=.001:return
	var pose:=unit.global_basis.orthonormalized()
	var axis:Vector3=world.SUN.normalized()
	sky.set_shader_parameter("caster",Vector4(delta.x,delta.y,delta.z,span))
	sky.set_shader_parameter("silhouette",Basis(pose.x.slide(axis),pose.y.slide(axis),pose.z.slide(axis)))
	sky.set_shader_parameter("incident",incident)
