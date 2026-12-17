extends RefCounted
## The original bay batches are ordered by scenery/source/landmarks.mjs.
## Keep the structural indices of the same baked meshes used for display.
## Thin rails, cabin windows and tiny light sprites have no solid volume.
const SOLIDS:=[14730,5214] # bay-hull.js solidIndices, liner and express
const RIM_VERTS:=12328
const RIM_INDICES:=24480
const PAINT_VERTS:=8064
const PAINT_INDICES:=13392
const CARS:=36
const RADIUS:=156.2
var bodies:Array[StaticBody3D]=[]
var moving:Array[StaticBody3D]=[]
var enabled:=true
var cabins:MeshInstance3D
var cars:StaticBody3D
var slots:=PackedInt32Array()
var last:=INF

func set_collidable(value:bool):
	enabled=value
	for body in bodies:body.collision_layer=8 if value else 0

func _attach(model:MeshInstance3D,motion:bool)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.collision_layer=8 if enabled else 0
	body.collision_mask=0
	model.add_child(body)
	bodies.append(body)
	if motion:moving.append(body)
	return body

static func _solid(faces:PackedVector3Array)->ConcavePolygonShape3D:
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	return shape

func bind(model:MeshInstance3D,shape:Shape3D,motion:=false):
	var body:=_attach(model,motion)
	body.shape_owner_add_shape(body.create_shape_owner(body),shape)

func district(model:MeshInstance3D):
	var faces:=model.mesh.get_faces()
	if faces.size()!=375729:
		bind(model,_solid(faces))
		return
	# Crossings, office towers, signal tower, pylons, port, airport, park.
	# Tower lights are whole floors. For the airport only the elevated
	# beacon counts (y >= 80 local plus the airport's 18 metre foundation).
	var solid:=faces.slice(0,12612)
	solid.append_array(faces.slice(31152,190728))
	solid.append_array(faces.slice(191976,257142))
	solid.append_array(faces.slice(264090,311382))
	for j in range(311382,332070,3):
		if faces[j].y>=98.:
			solid.append(faces[j])
			solid.append(faces[j+1])
			solid.append(faces[j+2])
	solid.append_array(faces.slice(332070,368157))
	bind(model,_solid(solid))

func vessels(ships:Array[MeshInstance3D]):
	for i in ships.size():
		var faces:=ships[i].mesh.get_faces()
		bind(ships[i],_solid(faces.slice(0,SOLIDS[i])),true)

static func _arrays(points:PackedVector3Array,colors:=PackedColorArray(),indices:=PackedInt32Array())->Array:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	if colors:arrays[Mesh.ARRAY_COLOR]=colors
	if indices:arrays[Mesh.ARRAY_INDEX]=indices
	return arrays

func wheel(rim:MeshInstance3D):
	var source:=rim.mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var col:PackedColorArray=source[Mesh.ARRAY_COLOR]
	var idx:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	if idx.size()!=41328 or pos.size()!=22264:
		bind(rim,_solid(rim.mesh.get_faces()),true)
		return
	# Preserve each cabin's original colour, with all 36 in one draw call.
	# The two relative morphs translate the cabins around the hub without
	# making them roll with the spokes. Their collision transforms use the
	# very same cosine and sine at the requested clock.
	var wheel_mesh:=ArrayMesh.new()
	wheel_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_arrays(
		pos.slice(0,RIM_VERTS),col.slice(0,RIM_VERTS),idx.slice(0,RIM_INDICES)))
	rim.mesh=wheel_mesh
	bind(rim,_solid(wheel_mesh.get_faces()),true)
	var base:=pos.slice(RIM_VERTS)
	var x:=PackedVector3Array()
	var y:=PackedVector3Array()
	var lights:=base.size()-PAINT_VERTS
	for i in base.size():
		var car:=i*CARS/PAINT_VERTS if i<PAINT_VERTS else (i-PAINT_VERTS)*CARS/lights
		var angle:=TAU*car/CARS
		var seat:=Vector3(cos(angle),sin(angle),0.)*RADIUS
		base[i]-=seat
		x.append(seat)
		y.append(Vector3(-seat.y,seat.x,0.))
	var links:=idx.slice(RIM_INDICES)
	for i in links.size():links[i]-=RIM_VERTS
	var geometry:=ArrayMesh.new()
	geometry.add_blend_shape("OrbitX")
	geometry.add_blend_shape("OrbitY")
	geometry.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_arrays(base,col.slice(RIM_VERTS),links),[_arrays(x),_arrays(y)])
	cabins=MeshInstance3D.new()
	cabins.name="Gondolas"
	cabins.mesh=geometry
	cabins.position=rim.position
	cabins.rotation.y=-.29
	cabins.custom_aabb=AABB(Vector3(-166.,-172.,-8.),Vector3(332.,344.,16.))
	cabins.material_override=rim.material_override
	cabins.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.get_parent().add_child(cabins)
	cars=_attach(cabins,false)
	var faces:=geometry.get_faces()
	var seat:=faces.slice(0,PAINT_INDICES/CARS)
	seat.append_array(faces.slice(PAINT_INDICES,PAINT_INDICES+(faces.size()-PAINT_INDICES)/CARS))
	var hull:=_solid(seat)
	for i in CARS:
		var slot:=cars.create_shape_owner(cars)
		cars.shape_owner_add_shape(slot,hull)
		slots.append(slot)

func sync(seconds:float,angle:float):
	if seconds==last:return
	last=seconds
	# Movement runs in the render tick. Publish transforms before the
	# same frame's probes, even on a seek between physics steps.
	for body in moving:
		if body.is_inside_tree():body.force_update_transform()
	if not cabins:return
	cabins.set_blend_shape_value(0,cos(angle))
	cabins.set_blend_shape_value(1,sin(angle))
	for i in CARS:
		var t:=angle+TAU*i/CARS
		var pivot:=Vector3(cos(t),sin(t),0.)*RADIUS
		cars.shape_owner_set_transform(slots[i],Transform3D(Basis.IDENTITY,pivot))
	# Shape owners share a broad-phase proxy. Publish their bounds now
	# instead of waiting one physics step after a seek or a camera cut.
	if cars.is_inside_tree():
		PhysicsServer3D.body_set_state(cars.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,cars.global_transform)
