extends MultiMeshInstance3D
## Two counter-rotating sprays. Shape, spin and drift are immutable, while
## elapsed time is taken from the sortie or the replay clock, never TIME.
const PETALS=1450
const LIFE=2.1
var seed_bits:=7157
var fabric:=ShaderMaterial.new()
var elapsed:=-1.
var source_time:=-INF

# Same uint32 generator used to scatter the fans in the original scene.
func _sample()->float:
	seed_bits=(seed_bits+0x6d2b79f5)&0xffffffff
	var t:=((seed_bits^(seed_bits>>15))*(seed_bits|1))&0xffffffff
	t=((t+(t^(t>>7))*(61|t))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func _init():
	name="CrossingBloom"
	visible=false
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([
		Vector3(0,-1,0),Vector3(.54,-.08,.18),Vector3(.5,.56,.2),Vector3(.225,.85,.08),
		Vector3(0,.58,0),Vector3(-.21,.85,.075),Vector3(-.52,.56,.17),Vector3(-.54,-.08,.1),Vector3(0,-.1,-.085)])
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([
		Vector2(0,0),Vector2(.6,1),Vector2(.84,1),Vector2(1,1),Vector2(.94,0),
		Vector2(1,0),Vector2(.84,0),Vector2(.6,0),Vector2(.47,.5)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([8,0,1,8,1,2,8,2,3,8,3,4,8,4,5,8,5,6,8,6,7,8,7,0])
	var fan:=ArrayMesh.new()
	fan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var batch:=MultiMesh.new()
	batch.mesh=fan
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.use_colors=true
	batch.instance_count=PETALS
	for i in PETALS:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(_sample(),_sample()*6.283,4.+_sample()*124.,1. if i%2 else -1.))
		batch.set_instance_color(i,Color(_sample(),_sample(),_sample(),1.))
	multimesh=batch
	fabric.shader=preload("res://scenery/lake_bloom.gdshader")
	fabric.render_priority=4
	material_override=fabric
	custom_aabb=AABB(Vector3(-105,-98,-600),Vector3(210,196,620))

func expose(hit:Dictionary,clock:float,quality:int):
	var age:float=clock-hit.at if hit else -1.
	if age<0. or age>=LIFE:
		if visible:hide()
		elapsed=-1.
		return
	if not visible or source_time!=hit.at:
		source_time=hit.at
		position=hit.pos
		quaternion=Quaternion(Vector3.FORWARD,hit.dir) if hit.speed>.001 else Quaternion.IDENTITY
		fabric.set_shader_parameter("speed",hit.speed)
		fabric.set_shader_parameter("strength",(1.18 if hit.complete else 1.)*(.68+.32*minf(1.,hit.speed/140.)))
		show()
	var n:=1450 if hit.complete else 1000
	if quality==0:n/=2
	if multimesh.visible_instance_count!=n:multimesh.visible_instance_count=n
	if elapsed!=age:
		elapsed=age
		fabric.set_shader_parameter("elapsed",age)
