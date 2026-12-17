extends Node3D
## Static airfield scenery uses one instanced draw per shape for the whole map.
## All strategic targets belong to the mission and stay clear of these props.

const FACADE := preload("res://scenery/facade.gdshader")
const TARMAC := preload("res://scenery/runway.gdshader")
const PAINT := Color("c2c1b2")
const STEEL := Color("606e77")
const INSIDE := Color("222c38")
const GLASS := Color("356182")
const RED := Color("cd432c")
const PAVING := Color("656966")
const PALE := Color("ededdb")

enum {BLOCK, TANK, BEACON, DOME, LIGHT}
var _batch: Array = [[], [], [], [], []]
var walls := ShaderMaterial.new()

func setup(runway: Vector3, bases: Array, asphalt: Texture2D) -> void:
	walls.shader = FACADE
	var strip := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = TARMAC
	mat.set_shader_parameter("asphalt", asphalt)
	var concrete := PlaneMesh.new()
	concrete.size = Vector2(476., 1960.)
	strip.mesh = concrete
	strip.material_override = mat
	strip.position = runway + Vector3(0,.11,-780.)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)
	_airport(runway)
	for i in bases.size():
		_outpost(bases[i],i)
	var drum := CylinderMesh.new()
	drum.radial_segments = 16
	drum.height = 1.
	drum.top_radius = .5
	drum.bottom_radius = .5
	var orb := SphereMesh.new()
	orb.radial_segments = 12
	orb.rings = 6
	orb.radius = .5
	orb.height = 1.
	_flush(BLOCK, BoxMesh.new())
	_flush(TANK, drum)
	_flush(BEACON, BoxMesh.new(), 3.4)
	_flush(DOME, orb)
	_flush(LIGHT, BoxMesh.new(), 1.7)
	_batch.clear()

func _add(shape: int, p: Vector3, size: Vector3, color: Color, rotation_z := 0.) -> void:
	var basis := Basis(Vector3.BACK, rotation_z).scaled_local(size)
	_batch[shape].append([Transform3D(basis,p), color])

func _flush(shape: int, mesh: Mesh, brightness := 0.) -> void:
	var parts: Array = _batch[shape]
	if parts.is_empty():
		return
	var data := MultiMesh.new()
	data.mesh = mesh
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_colors = true
	data.instance_count = parts.size()
	for i in parts.size():
		data.set_instance_transform(i,parts[i][0])
		data.set_instance_color(i,parts[i][1])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .74
	if brightness > 0.:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(brightness,brightness,brightness)
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = data
	instances.material_override = mat if brightness > 0. else walls
	instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instances)

func _airport(at: Vector3) -> void:
	for side in [-1,1]:
		for i in 48:
			var distance := 6180.-float(i)*41.
			var color := Color("e8f9ff") if i<36 else Color("ffb632")
			if i>=46: color = Color("ff3828")
			_add(BEACON, Vector3(44*side,at.y+.47,distance), Vector3(.68,.59,1.45), color)
			_add(BEACON, Vector3(93*side,at.y+.49,distance), Vector3(.7,.6,1.33), Color("289bff"))
		for i in 6:
			_hangar(at+Vector3(side*170,0,-195-i*243),side,1.13)
		for i in 4:
			var loc := at+Vector3(side*56,0,-145-403*i)
			_add(BLOCK, loc+Vector3(0,1.1,0), Vector3(6,2,.67), Color("f2b724"))
			_add(BLOCK, loc+Vector3(0,1.1,.36), Vector3(3,.48,.14), INSIDE)
	for i in 17:
		_add(BEACON, at+Vector3((i-8)*5,.5,-1737), Vector3(1,.74,1.), Color("ff3828"))
		_add(BEACON, at+Vector3((i-8)*5,.5,182), Vector3(1,.74,1.), Color("57ff92"))
	_tower(at+Vector3(-148,0,-398),1.15)
	_tower(at+Vector3(174,0,-1470),.77)
	_store(at+Vector3(197,0,-80))
	_mast(at+Vector3(146,0,-615))

func _outpost(origin: Vector3, index: int) -> void:
	_add(BLOCK,origin+Vector3(0,-.36,0),Vector3(680,1.,530), PAVING)
	_add(BLOCK,origin+Vector3(0,.16,0),Vector3(58,.08,659), Color("444a50"))
	for side in [-1,1]:
		for z in [-228,228]:
			_add(BLOCK,origin+Vector3(side*157,.17,z),Vector3(253,.075,3.5),PALE)
		for j in 3:
			_hangar(origin+Vector3(side*354,0,139*j-140),side,1.)
		_store(origin+Vector3(side*223,0,side*267))
		_mast(origin+Vector3(side*289,0,-side*221))
		_tower(origin+Vector3(215*side,0,-270*side),.76+.15*((index+side)%3))
		for i in 14:
			_add(LIGHT,origin+Vector3(side*31,.68,44*i-290),Vector3(1.2,1.,2.), Color("ffe58b"))

func _hangar(p: Vector3, side: int, scale_factor: float) -> void:
	var w := scale_factor
	_add(BLOCK,p+Vector3(0,.3,0),Vector3(107,1.,106)*w,Color("757978")	)
	_add(BLOCK,p+Vector3(0,12,0)*w,Vector3(73,24,76)*w,PAINT)
	_add(BLOCK,p+Vector3(-11,1.12,22)*w, Vector3(85,.15,100)*w, Color("3e4646"))
	_add(BLOCK,p+Vector3(0,1,0)*w,Vector3(75,3,78)*w,STEEL)
	for s in [-1,1]:
		_add(BLOCK,p+Vector3(19*s,26,0)*w,Vector3(40,2.,81)*w,STEEL,-s*.148)
		_add(BLOCK,p+Vector3(0,18.5,38.1*s)*w,Vector3(64,4.2,.42)*w,GLASS)
		_add(BLOCK,p+Vector3(0,22,38.5*s)*w,Vector3(74,.8,1.3)*w,STEEL)
		_add(BLOCK,p+Vector3(0,15.4,38.5*s)*w,Vector3(74,.6,1.3)*w,STEEL)
		_add(BLOCK,p+Vector3(24,5,38.4*s)*w,Vector3(6,9,.8)*w,INSIDE)
		_add(BLOCK,p+Vector3(24,10,39.6*s)*w,Vector3(9,1.,3.5)*w,STEEL)
		for k in 5:
			_add(BLOCK,p+Vector3(k*17.2-34.4,8.,38.6*s)*w,Vector3(.65,14.4,.68)*w,STEEL)
		for k in 6:
			_add(BLOCK,p+Vector3(11*k-27.,18.5,38.4*s)*w,Vector3(.75,5.,.42)*w,PAINT)
	_add(BLOCK,p+Vector3(-37*side,10.,0)*w,Vector3(2,19,65)*w,INSIDE)
	for j in 8:
		_add(BLOCK,p+Vector3(-38.2*side,10.,j*8-28)*w,Vector3(.61,19.,.52)*w,STEEL)
	_add(BLOCK,p+Vector3(-37.5*side,22.,0)*w,Vector3(2.,1.2,70)*w,RED)
	_add(LIGHT,p+Vector3(-39*side,20.,0)*w,Vector3(.75,1.4,24)*w,Color("ffde98"))

func _tower(p: Vector3, w: float) -> void:
	_add(BLOCK,p+Vector3(0,8,0)*w,Vector3(45,16,38)*w,STEEL)
	_add(BLOCK,p+Vector3(0,11,0)*w,Vector3(46,4,39)*w,GLASS)
	for k in 7:
		_add(BLOCK,p+Vector3(0,19+4*k,0)*w,Vector3(14.5,1.45,14.5)*w,STEEL)
	_add(BLOCK,p+Vector3(0,27,0)*w,Vector3(14,52,14)*w,PAINT)
	_add(BLOCK,p+Vector3(0,48,0)*w,Vector3(24,7,21)*w,STEEL)
	_add(BLOCK,p+Vector3(0,56,0)*w,Vector3(23,9,20)*w,GLASS)
	_add(BLOCK,p+Vector3(0,61,0)*w,Vector3(26,2,23)*w,PALE)
	_add(BLOCK,p+Vector3(0,51,0)*w,Vector3(28,1.35,25)*w,PALE)
	for x in [-8,-4,0,4,8]:
		_add(BLOCK,p+Vector3(x,56,0)*w,Vector3(.51,9,20.6)*w,STEEL)
		_add(BLOCK,p+Vector3(0,56,x)*w,Vector3(23.6,9,.51)*w,STEEL)
	for x in [-1,1]:
		for z in [-1,1]:
			_add(BLOCK,p+Vector3(x*11.5,56,z*10)*w,Vector3(.9,9,.9)*w,PALE)
	_add(BLOCK,p+Vector3(0,70,0)*w,Vector3(.85,20,.85)*w,STEEL)
	_add(BEACON,p+Vector3(0,81,0)*w,Vector3(1.9,1.6,1.9)*w, Color("ff2b1c"))
	_add(DOME,p+Vector3(8,65,0)*w,Vector3.ONE*8*w,PALE)

func _store(p: Vector3) -> void:
	for x in [-1,1]:
		for z in [-1,1]:
			var loc := p+Vector3(14*x,0,14*z)
			_add(TANK,loc+Vector3.UP*9,Vector3(24,18,24),PAINT)
			_add(TANK,loc+Vector3.UP*14,Vector3(24.4,2.5,24.4),RED)
			_add(TANK,loc+Vector3.UP*18.4,Vector3(23,1.,23),STEEL)

func _mast(p: Vector3) -> void:
	for j in 8:
		_add(BLOCK,p+Vector3.UP*(5+10*j),Vector3(2.1,10,2.1),PALE if j%2==0 else RED)
	_add(BEACON,p+Vector3.UP*81,Vector3(2,2,2),Color("ff3016"))
	for j in 4:
		_add(BLOCK,p+Vector3.UP*(52+7*j),Vector3(8,1.7,1.6),STEEL)
