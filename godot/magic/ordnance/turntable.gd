extends RefCounted
## A dedicated, transparent studio exists only while the chooser is open.
const Mount=preload("res://magic/ordnance/mount.gd")
var pane:SubViewport
var model:MeshInstance3D
var camera:Camera3D
var yaw:=0.
var tilt:=.54
var still:=.0
var dragging:=false
var current:=-1
const AREA:=Rect2(754,232,610,340)

func open(h):
	if pane or DisplayServer.get_name()=="headless":return
	pane=SubViewport.new()
	pane.size=Vector2i(976,544)
	pane.transparent_bg=true
	pane.own_world_3d=true
	pane.msaa_3d=Viewport.MSAA_4X
	pane.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	h.add_child(pane)
	camera=Camera3D.new()
	camera.fov=22.
	var studio:=Environment.new()
	studio.background_mode=Environment.BG_COLOR
	studio.background_color=Color(0,0,0,0)
	studio.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color=Color("cedff8")
	studio.ambient_light_energy=.36
	camera.environment=studio
	camera.near=.03
	camera.far=18.
	pane.add_child(camera)
	camera.current=true
	model=MeshInstance3D.new()
	var enamel:=ShaderMaterial.new()
	enamel.shader=Mount.ENAMEL
	enamel.set_shader_parameter("studio",1.)
	model.material_override=enamel
	pane.add_child(model)
	for light in [[Vector3(-2.5,4.,-2.3),Color("fff2e3"),1.18],[Vector3(2.,1.,1.5),Color("accfff"),1.64],[Vector3(-.4,-1.,2.4),Color("84c5ff"),.64]]:
		var key:=DirectionalLight3D.new()
		pane.add_child(key)
		key.light_color=light[1]
		key.light_energy=light[2]
		key.look_at_from_position(light[0],Vector3.ZERO)
	yaw=-2.14
	tilt=.72
	still=.4

func select(h,id:int):
	if not pane:return
	var ident:int=h.plane*16+id
	if current==ident:return
	current=ident
	model.mesh=Mount.form(h.plane,id)
	model.position=-model.mesh.get_aabb().get_center()
	pose()

func pose():
	var eye:=Vector3(sin(yaw)*cos(tilt),sin(tilt),cos(yaw)*cos(tilt))
	camera.look_at_from_position(eye*5.24,Vector3.ZERO)

func tick(dt:float):
	if not pane:return
	var motion:=Input.get_axis("yaw_left","yaw_right")
	if absf(motion)>.1:
		still=3.
		yaw+=motion*2.35*dt
	elif not dragging:
		still=maxf(.0,still-dt)
		if still<=0.:yaw+=dt*.34
	pose()

func handle(e:InputEvent)->bool:
	if not pane:return false
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		dragging=e.pressed and AREA.has_point(e.position)
		return dragging
	if e is InputEventMouseMotion and dragging:
		still=4.
		yaw-=e.relative.x*.009
		tilt=clampf(tilt+e.relative.y*.008,-1.38,1.38)
		pose()
		return true
	return false

func close():
	if pane:pane.queue_free()
	pane=null
	model=null
	camera=null
	current=-1
	dragging=false
