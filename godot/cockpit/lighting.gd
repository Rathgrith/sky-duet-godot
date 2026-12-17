extends RefCounted
## The seat has its own world. Keep the short shadow cascade on the pilot,
## and transform the sky, fill and reflection into this same local frame.
const Glass=preload("res://cockpit/glass_weather.gd")
const FILTERS:=[Color("62e8e0"),Color("8cee9e"),Color("ffb361"),Color("93c6ff")]
const LEVELS:=[.63,1.,1.4]
var helmet:MeshInstance3D
var lamp:OmniLight3D
var wells:Array[OmniLight3D]=[]
var rim:=DirectionalLight3D.new()
var fill:DirectionalLight3D
var illumination:=Vector4(1.,1.,0.,0.)
var direct:=1.
var amount:=0.
var adapt:=0.
var sensor:=MeshInstance3D.new()
var tone:=ShaderMaterial.new()
var printing:=ShaderMaterial.new()

func _shape(stage:SubViewport,mesh:Mesh,p:Vector3,s:Vector3)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.position=p
	node.scale=s
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	stage.add_child(node)
	return node

func _bulb(stage:SubViewport,p:Vector3,reach:float,fall:float)->OmniLight3D:
	var bulb:=OmniLight3D.new()
	bulb.position=p
	bulb.omni_range=reach
	bulb.omni_attenuation=fall
	bulb.light_specular=.44
	bulb.light_energy=0.
	stage.add_child(bulb)
	return bulb

func _console(stage:SubViewport):
	var sheet:=SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		for uv:Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO]:
			sheet.set_uv(Vector2((uv.x+float(side>0.))*.5,uv.y))
			sheet.set_normal(Vector3.UP)
			sheet.add_vertex(Vector3(side*1.075+(uv.x-.5)*.416,-1.0077,-1.78+uv.y*2.72))
	printing.shader=preload("res://cockpit/console.gdshader")
	printing.set_shader_parameter("paint",preload("res://cockpit/console.res"))
	var print_mesh:=MeshInstance3D.new()
	print_mesh.material_override=printing
	print_mesh.mesh=sheet.commit()
	print_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(print_mesh)

func setup(c,sky_fill:DirectionalLight3D):
	var stage:SubViewport=c.stage
	_console(stage)
	var ball:=SphereMesh.new()
	ball.radial_segments=24
	ball.rings=14
	ball.radius=1.
	ball.height=2.
	helmet=_shape(stage,ball,Vector3.ZERO,Vector3(.274,.307,.30))
	_shape(stage,ball,Vector3(0,-.55,.23),Vector3(.528,.304,.344))
	_shape(stage,BoxMesh.new(),Vector3(0,-.43,.59),Vector3(.59,1.34,.23)).rotation.x=-.185
	c.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	c.sun.directional_shadow_max_distance=4.9
	c.sun.shadow_bias=.035
	c.sun.shadow_normal_bias=.0
	c.sun.shadow_blur=1.1
	c.sun.shadow_opacity=.92
	c.model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for part:MeshInstance3D in [c.crew.left,c.crew.right,c.crew.legs,c.crew.throttle,c.crew.stick,c.crew.gaiter,c.crew.watch]:
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	fill=sky_fill
	stage.add_child(rim)
	lamp=_bulb(stage,Vector3(0,-.39,-1.47),1.64,1.5)
	for s in [-1.,1.]:wells.append(_bulb(stage,Vector3(.834*s,-.565,-1.681),1.08,1.65))
	# Only the primary eye reads the trim's depth. Never include this pass
	# in the secondary reflection viewport.
	var quad:=QuadMesh.new()
	quad.size=Vector2(2,2)
	tone.shader=preload("res://cockpit/recess.gdshader")
	tone.render_priority=-120
	sensor.material_override=tone
	sensor.mesh=quad
	sensor.layers=2
	sensor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sensor.ignore_occlusion_culling=true
	sensor.custom_aabb=AABB(-Vector3.ONE*16.,Vector3.ONE*32.)
	stage.add_child(sensor)

func update(c,local_sun:Vector3):
	var g=c.g
	var night:=float(g.host.night)
	var cloud:Color=Glass.field_at(g.sky,g.pos)
	var weather:float=g.sky._weather.z if "_weather" in g.sky else g.sky.lane.cover
	var sunlight:=cloud.g
	var ambient:=cloud.b
	var above:=smoothstep(-.31,.21,local_sun.y)
	var flash:float=g.sky.lane.flash if g.host.hud_shake else 0.
	direct=sunlight*(1.-.61*weather)*(1.-.85*night)
	illumination=Vector4(above*direct,ambient,cloud.r,flash)
	var up:Vector3=g.hero.basis.orthonormalized().inverse()*Vector3.UP
	c.sun.shadow_enabled=g.host.quality>0
	c.sun.basis=Basis.looking_at(-local_sun,up if absf(up.dot(local_sun))<.999 else Vector3.RIGHT)
	var source:DirectionalLight3D=g.sky._sun if "_sun" in g.sky else null
	c.sun.light_color=source.light_color if source else Color("fff2de")
	var strength:float=source.light_energy if source else 1.72
	c.sun.light_energy=strength*(.11+1.15*above)*(.54+.46*sunlight)*(1.-.34*night)
	helmet.position=c.view.position+c.view.basis*Vector3(0.,-.043,.143)
	helmet.basis=c.view.basis.scaled_local(Vector3(.274,.307,.30))
	fill.basis=Basis.looking_at(-up,Vector3.RIGHT if absf(up.z)>.995 else Vector3.BACK)
	fill.light_energy=(.71+.14*ambient)*(.46-.34*night)
	rim.basis=Basis.looking_at(local_sun,up if absf(up.dot(local_sun))<.999 else Vector3.RIGHT)
	rim.light_color=Color("b7d9ff")
	rim.light_energy=.11-.07*night+.76*flash
	c.view.environment.ambient_light_energy=(.53+.16*ambient)*(1.-.64*night)
	var shade:=.45*(1.-smoothstep(.21,.89,ambient))+.23*smoothstep(.03,.58,cloud.r)+.32*weather
	var darkness:=lerpf(clampf(.79*shade,0.,1.),1.,night)
	var level:float=LEVELS[c.crew.brightness]
	amount=clampf((.038+.72*darkness)*level*level+.088*maxf(0.,level-1.),0.,1.)
	var tint:Color=FILTERS[c.plane].srgb_to_linear()
	printing.set_shader_parameter("bulbs",Vector3(tint.r,tint.g,tint.b)*(.08*level+.27*amount))
	for bulb in wells:
		bulb.light_color=FILTERS[c.plane]
		bulb.light_energy=.245*amount
	lamp.light_color=c.tint.lerp(FILTERS[c.plane],amount)
	lamp.light_energy=(.045+.064*(1.-direct))+.49*amount
	adapt=smoothstep(.22,.68,c.view.basis.z.y)
	sensor.visible=g.host.quality>0
	tone.set_shader_parameter("detail",g.host.quality>1)
	tone.set_shader_parameter("light",illumination)
	tone.set_shader_parameter("dip",adapt)
	tone.set_shader_parameter("eyes",c.view.basis)
