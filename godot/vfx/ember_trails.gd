extends MultiMeshInstance3D
## One bundle per burning volume. A shot can seek or freeze without
## leaving smoke from the previous pose or advancing an independent clock.
const STEPS := 25
const STRANDS := [0, 5, 9, 11]
const TRAILS := preload("res://vfx/ember_trails.gdshader")
static var bundle: ArrayMesh
var paint := ShaderMaterial.new()
var eye := Vector3.ZERO
var strands := 0
var count := 0
var distances := PackedFloat32Array()
var poses: Array[Transform3D] = []
var states: Array[Color] = []

static func _bundle() -> ArrayMesh:
	if bundle: return bundle
	var pos := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in STRANDS.back():
		for j in STEPS + 1:
			var k := pos.size()
			var u := float(j) / STEPS
			pos.append(Vector3(u, -1, i))
			pos.append(Vector3(u, 1, i))
			if j: indices.append_array([k-2, k-1, k, k-1, k, k+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_INDEX] = indices
	bundle = ArrayMesh.new()
	bundle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return bundle

func build(noise: Texture3D, capacity: int):
	paint.shader = TRAILS
	paint.set_shader_parameter("gases", noise)
	paint.set_shader_parameter("sun", Vector3(.381,.247,-.892).normalized())
	paint.render_priority = 4 # After the shock wave, before the fireball.
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _bundle()
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3.ONE * -65000., Vector3.ONE * 130000.)
	distances.resize(capacity)
	poses.resize(capacity)
	states.resize(capacity)

func begin(camera: Vector3, level: int, quiet: bool):
	eye = camera
	count = 0
	strands = 0 if quiet else STRANDS[level]

func add(p: Vector3, radius: float, age: float, seed: float):
	if not strands or age <= .012 or age >= .82 or count >= distances.size(): return
	var distance := p.distance_to(eye)
	if distance <= 1.15 * radius or distance >= 37. * radius: return
	# Alpha smoke blends back to front, even for overlapping secondary blasts.
	var i := count
	while i > 0 and distances[i-1] < distance:
		distances[i] = distances[i-1]
		poses[i] = poses[i-1]
		states[i] = states[i-1]
		i -= 1
	distances[i] = distance
	poses[i] = Transform3D(Basis.from_scale(Vector3.ONE * radius), p)
	states[i] = Color(age, seed * .415, 0., strands)
	count += 1

func finish(night: bool):
	for i in count:
		multimesh.set_instance_transform(i, poses[i])
		multimesh.set_instance_custom_data(i, states[i])
	multimesh.visible_instance_count = count
	if count: paint.set_shader_parameter("moonlight", float(night))
