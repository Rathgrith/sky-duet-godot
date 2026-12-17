extends Node3D
## Hangar 07, its outdoor turntable and the mountain photo set.
const HORIZON=preload("res://hangar/horizon.gdshader")
const DECK=preload("res://hangar/deck.gdshader")
const FALLS=preload("res://hangar/falls.gdshader")
const MOON=preload("res://hangar/moon.webp")
var room=Node3D.new()
var gorge=Node3D.new()
var world=Environment.new()
var sunrise=DirectionalLight3D.new()
var fill=DirectionalLight3D.new()
var day=ShaderMaterial.new()
var deck=ShaderMaterial.new()
var cascade=ShaderMaterial.new()
var field=NoiseTexture2D.new()
var cart=Node3D.new()
var pieces={}
var night=0.
var dusk=0.
var outdoor=false
var clock=0.

func build():
	add_child(room)
	add_child(gorge)
	var noise=FastNoiseLite.new()
	noise.frequency=.018
	noise.fractal_octaves=6
	field.noise=noise
	field.seamless=true
	field.width=512
	field.height=512
	field.generate_mipmaps=true
	day.shader=HORIZON
	day.set_shader_parameter("moon",MOON)
	day.set_shader_parameter("field",field)
	world.sky=Sky.new()
	world.sky.sky_material=day
	world.sky.process_mode=Sky.PROCESS_MODE_REALTIME
	world.sky.radiance_size=Sky.RADIANCE_SIZE_256
	world.background_mode=Environment.BG_SKY
	world.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.tonemap_mode=Environment.TONE_MAPPER_ACES
	world.tonemap_white=6.
	var w=WorldEnvironment.new()
	w.environment=world
	add_child(w)
	add_child(sunrise)
	add_child(fill)
	sunrise.look_at(Vector3(.73,-1.,.37),Vector3.UP)
	fill.look_at(Vector3(-.23,-.52,-.81),Vector3.UP)
	fill.light_color=Color("99c9ff")
	_build_room()
	_build_gorge()
	choose(false,false)

func choose(outside:bool, waterfall:bool):
	outdoor=outside
	room.visible=not outside
	gorge.visible=waterfall
	day.set_shader_parameter("ocean",float(not outside or waterfall))
	day.set_shader_parameter("light_dir",Vector3(-.245,.153,.953).normalized() if outside else Vector3(-.46,.094,.89).normalized())

func update(dt, moon, sunset):
	clock+=dt
	night=lerpf(night,float(moon),1.-exp(-4.9*dt))
	dusk=lerpf(dusk,float(sunset),1.-exp(-4.9*dt))
	day.set_shader_parameter("night",night)
	day.set_shader_parameter("dusk",dusk)
	day.set_shader_parameter("clock",clock)
	cascade.set_shader_parameter("night",night)
	deck.set_shader_parameter("dark",night)
	world.ambient_light_energy=lerpf(.65,.43,night)
	world.ambient_light_color=Color("d8e7f4").lerp(Color("889bc2"),night)
	sunrise.light_color=Color("ffefd8").lerp(Color("ffa872"),dusk).lerp(Color("92beff"),night)
	sunrise.light_energy=lerpf(1.44,.72,night)
	fill.light_energy=lerpf(.52,.93,night)
	cart.position=Vector3(26.*sin(clock*.139),0.,22.)
	cart.rotation.y=0 if cos(clock*.139)>0 else PI

func _block(parent:Node3D,center:Vector3,size:Vector3,color:String,emission=0.,z=0.):
	var key=[parent,color,emission]
	if not pieces.has(key): pieces[key]=[]
	pieces[key].append(Transform3D(Basis(Vector3.BACK,z).scaled_local(size),center))

func _combine():
	for key in pieces:
		var transforms=pieces[key]
		var m=ShaderMaterial.new()
		m.shader=preload("res://hangar/structure.gdshader")
		m.set_shader_parameter("steel",Color(key[1]))
		m.set_shader_parameter("glowing",key[2])
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=BoxMesh.new()
		batch.mesh.material=m
		batch.instance_count=transforms.size()
		for i in transforms.size(): batch.set_instance_transform(i,transforms[i])
		var node=MultiMeshInstance3D.new()
		node.multimesh=batch
		key[0].add_child(node)
	pieces.clear()

func _build_room():
	deck.shader=DECK
	deck.set_shader_parameter("field",field)
	var plane=MeshInstance3D.new()
	plane.mesh=PlaneMesh.new()
	plane.mesh.size=Vector2(88,88)
	plane.material_override=deck
	room.add_child(plane)
	var dark="101a2a"
	var steel="33475e"
	var strip="c4e9ff"
	var gold="ffc450"
	var hot="ff563b"
	_block(room,Vector3(0,15,0),Vector3(60,.4,52),dark)
	_block(room,Vector3(0,7,-25.),Vector3(60,16,.6),dark)
	_block(room,Vector3(0,11.72,20.25),Vector3(61.,7.,.75),steel)
	_block(room,Vector3(0,8.18,20.),Vector3(51.,.11,.3),strip,1.2)
	_block(room,Vector3(0,8.62,20.),Vector3(51.,.16,.3),gold,.9)
	for side in [-1,1]:
		_block(room,Vector3(side*29.,7.,0),Vector3(1.,20.,55.),dark)
		_block(room,Vector3(side*23.,4.,20.25),Vector3(15.,8.45,.6),dark)
		_block(room,Vector3(side*15.5,4.,19.8),Vector3(.11,7.85,.34),gold,.95)
		for j in 10:
			var z=-22.4+j*4.67
			_block(room,Vector3(side*28.,6.5,z),Vector3(.57,13.,.46),steel)
			_block(room,Vector3(side*27.48,4.,z),Vector3(.09,6.,.22),strip,1.14)
			_block(room,Vector3(side*27.,10.6,z),Vector3(4.,.27,4.62),steel)
			_block(room,Vector3(side*26.,10.38,z),Vector3(.231,.17,3.82),strip,2.65)
			for x in [6.,14.,22.]:
				_block(room,Vector3(side*x,13.,z),Vector3(.84,.45,4.67),steel)
				_block(room,Vector3(side*x,12.7,z),Vector3(.49,.08,4.15),strip,2.5)
		for j in 12:
			var x=side*(j+.5)*2.35
			_block(room,Vector3(x,4.,-24.55),Vector3(2.26,6.35,.14),steel)
			_block(room,Vector3(x,8.,-24.5),Vector3(2.14,.28,.38),strip,1.35)
			_block(room,Vector3(x,10.31,-24.4),Vector3(2.04,2.45,.23),"4b799d",.67)
		for j in 13:
			_block(room,Vector3(side*(16.2+j*.94),1.2,19.76),Vector3(.31,1.62,.09),gold,.18,.39)
		for j in 7:
			var x=side*(17.1+j*1.55)
			_block(room,Vector3(x,5.45,19.67),Vector3(1.42,2.98,.05),steel)
			_block(room,Vector3(x,6.69,19.54),Vector3(1.,.136,.09),strip,1.4)
	for i in 9:
		var z=-22.+i*5.
		for side in [-1,1]:
			_block(room,Vector3(side*23.,11.55,z),Vector3(10.4,.65,.53),steel,0.,side*-.41)
		_block(room,Vector3(0,13.83,z),Vector3(55.,.44,.47),steel)
		_block(room,Vector3(0,12.34,z),Vector3(38.,.28,.37),steel)
		for j in 22:
			_block(room,Vector3((j-10.5)*1.69,13.135,z),Vector3(2.29,.17,.19),steel,0.,.74 if j%2 else -.74)
	# Patio guide lamps, reflected strips and a small electric tow tractor.
	room.add_child(cart)
	_block(cart,Vector3(0,.5,0),Vector3(3.65,.63,1.8),"ce9738")
	_block(cart,Vector3(.4,1.,0),Vector3(1.26,.71,1.69),steel)
	_block(cart,Vector3(.4,1.46,0),Vector3(1.35,.12,1.76),gold)
	for side in [-1,1]:
		_block(cart,Vector3(1.84,.56,side*.59),Vector3(.04,.2,.36),strip,2.2)
		for axle in [-1,1]:
			_block(cart,Vector3(axle*1.04,.31,side*.827),Vector3(.58,.55,.26),dark)
		for j in 8:
			_block(room,Vector3(side*(.5+j)*3.7,.116,27.),Vector3(.23,.14,.23),gold,1.7)
			_block(room,Vector3(side*15.38,1.2+j*.73,19.53),Vector3(.26,.126,.13),hot,1.5)
	for j in range(-2,3):
		var width=12.-absf(j)*.63
		_block(room,Vector3(0.,7.86+j*1.07,-20.88),Vector3(width,.059,.16),strip,1.0)
	# A raised presentation platform and perimeter hardware.
	for j in 72:
		var a=TAU*j/72.
		var color=gold if j%6==0 else steel
		_block(room,Vector3(12.17*cos(a),.045,12.17*sin(a)),Vector3(.125,.09,.13),color,1.2 if j%6==0 else 0.)
	for side in [-1.,1.]:
		var label=Label3D.new()
		label.text="07"
		label.modulate=Color("dae8f2")
		label.font_size=170
		label.pixel_size=.023
		label.outline_size=0
		label.position=Vector3(19.2*side,4.17,19.38)
		label.rotation.y=PI
		room.add_child(label)
	_combine()

func _build_gorge():
	var noise=FastNoiseLite.new()
	noise.frequency=.057
	noise.seed=1337
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 173:
		var x=i-86.
		var lip=6.45+7.9*smoothstep(-12.,55.,absf(x))+noise.get_noise_2d(x,0)*5.7
		if absf(absf(x)-22.)<5.: lip=9.35
		for j in 33:
			var y=j*1.91-49.5
			var edge=87.+noise.get_noise_2d(x,y)*5.7+9.*(1.-smoothstep(2.,29.,absf(x)))
			var fold=noise.get_noise_2d(x*3.,y*1.05)
			var z=edge+fold*2.81
			if y>lip: z+=(y-lip)*2.16
			y=minf(y,lip)+maxf(0.,y-lip)*.34
			var green=smoothstep(lip-3.,lip+1.2,y)
			var shade=Color("546d80").lerp(Color("54886b"),green).lightened(.19+.19*fold)
			tool.set_color(shade)
			tool.add_vertex(Vector3(x,y,z))
			if j>0 and i>0:
				var a=33*i+j
				for idx in [a,a-1,a-34,a,a-34,a-33]: tool.add_index(idx)
	tool.generate_normals()
	var rock=StandardMaterial3D.new()
	rock.vertex_color_use_as_albedo=true
	rock.vertex_color_is_srgb=true
	rock.cull_mode=BaseMaterial3D.CULL_DISABLED
	var bank=MeshInstance3D.new()
	bank.mesh=tool.commit()
	bank.material_override=rock
	gorge.add_child(bank)
	cascade.shader=FALLS
	cascade.set_shader_parameter("field",field)
	for side in [-1.,1.]:
		var stream=MeshInstance3D.new()
		stream.mesh=QuadMesh.new()
		stream.mesh.size=Vector2(10.51,71.)
		stream.rotation.y=PI
		stream.position=Vector3(side*22.,-23.,78.3)
		stream.material_override=cascade
		gorge.add_child(stream)

# The display stand pins the parked mesh to the turntable. It is a part of
# the showroom, separate from the flight scene and the painted skin.
func stand(index):
	var frame=Node3D.new()
	room.add_child(frame)
	var tires=StandardMaterial3D.new()
	tires.albedo_color=Color("101820")
	tires.roughness=.87
	var hub=StandardMaterial3D.new()
	hub.albedo_color=Color("7d96a8")
	hub.metallic=.48
	var tail=[2.16,1.49,1.91,1.56][index]
	var nose=[-5.44,-4.01,-5.31,-3.69][index]
	var spacing=[2.29,1.72,2.24,1.58][index]
	for side in [-1,0,1]:
		var wheel=Vector3(spacing*side,.43 if side else .324,tail if side else nose)
		var r=wheel.y
		_block(frame,wheel+Vector3.UP*.77,Vector3(.136,1.62,.133),"7c96a3")
		_block(frame,wheel+Vector3.UP*1.381,Vector3(.211,1.12,.226),"627785")
		_block(frame,wheel+Vector3.UP*.84,Vector3(.205,.13,.206),"d3b56d")
		_block(frame,wheel+Vector3.UP*.53,Vector3(.183,.093,.201),"adc7d6")
		for step in [-1.,1.]:
			var offset=wheel+Vector3.RIGHT*step*(.14 if side else .109)
			for rim in [false,true]:
				var mesh=MeshInstance3D.new()
				var cylinder=CylinderMesh.new()
				cylinder.top_radius=r*.55 if rim else r
				cylinder.bottom_radius=cylinder.top_radius
				cylinder.height=.186 if side else .136
				if rim:cylinder.height+=.019
				cylinder.radial_segments=20
				mesh.mesh=cylinder
				mesh.material_override=hub if rim else tires
				mesh.rotation.z=PI*.5
				mesh.position=offset
				frame.add_child(mesh)
		_block(frame,Vector3(wheel.x,.038,wheel.z-r*.93),Vector3(.8,.082,.14),"dfa925")
		_block(frame,Vector3(wheel.x,.038,wheel.z+r*.93),Vector3(.8,.082,.14),"dfa925")
	_combine()
	var mirror=frame.duplicate()
	mirror.basis=Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.BACK)
	frame.add_child(mirror)
	return frame
