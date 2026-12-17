extends RefCounted
## Fixed topology strips. Only the flown knots and their moving frames
## cross the CPU/GPU boundary. The last span grows continuously.
const COUNT:=60
const STEP:=23.
var count:=0
var line:=PackedVector3Array()
var _cross:=PackedVector3Array()
var _veil:MeshInstance3D
var _ink:ShaderMaterial
var _partial:=.0

func _sheet()->ArrayMesh:
	var mesh:=ArrayMesh.new()
	var vertices:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for strip in 6:
		for i in COUNT:
			var n:=vertices.size()
			vertices.push_back(Vector3(-1.,i,strip))
			vertices.push_back(Vector3(1.,i,strip))
			if i>0:indices.append_array([n-2,n-1,n,n,n-1,n+1])
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func begin(g,u):
	line.resize(COUNT)
	_cross.resize(COUNT)
	line.fill(u.pos)
	_cross.fill(u.body.basis.x)
	count=2
	_partial=.0
	_veil=MeshInstance3D.new()
	_veil.name="IbisSilk"
	_veil.mesh=_sheet()
	_veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink=ShaderMaterial.new()
	_ink.shader=preload("res://vault/ibis/stream.gdshader")
	_ink.render_priority=1
	_veil.material_override=_ink
	g.fx.add_child(_veil)
	_veil.custom_aabb=AABB(u.pos-Vector3.ONE*1700.,Vector3.ONE*3400.)
	present(.0,.0)

func close():
	if is_instance_valid(_veil):
		_veil.hide()
		if _veil.get_parent():_veil.get_parent().remove_child(_veil)
		_veil.queue_free()
	_veil=null
	_ink=null

func sample(u):
	var last:=line[0]
	var lateral:=_cross[0]
	var distance:=last.distance_to(u.pos)
	if distance>270.:
		line.fill(u.pos)
		_cross.fill(u.body.basis.x)
		count=2
		_partial=.0
		return
	while distance+_partial>=STEP:
		var ratio:float=(STEP-_partial)/distance
		last=last.lerp(u.pos,ratio)
		lateral=lateral.lerp(u.body.basis.x,ratio).normalized()
		count=mini(COUNT,count+1)
		for i in range(count-1,1,-1):
			line[i]=line[i-1]
			_cross[i]=_cross[i-1]
		line[1]=last
		_cross[1]=lateral
		distance=last.distance_to(u.pos)
		_partial=.0
	_partial+=distance
	line[0]=u.pos
	_cross[0]=u.body.basis.x

func present(age:float,charge:float):
	_veil.custom_aabb=AABB(line[0]-Vector3.ONE*1700.,Vector3.ONE*3400.)
	_ink.set_shader_parameter("knots",line)
	_ink.set_shader_parameter("port",_cross)
	_ink.set_shader_parameter("used",count)
	_ink.set_shader_parameter("head",_partial/STEP)
	_ink.set_shader_parameter("age",age)
	_ink.set_shader_parameter("charge",charge)
