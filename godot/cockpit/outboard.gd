extends Node3D
## Keep the wing visible beyond the canopy with the original airframe basis,
## paint, wear and moving hinge transforms. The chase mesh remains untouched.
const LAYER:=1 << 13
var parts:Dictionary={}
var deployed:=false
var omitted:=0
var included:=0

# Project the four eye frustum corners onto the aft half-space, including
# the angular margin in seat-wing.js for a camera near the edge of a turn.
static func sees_aft(head:Basis,lens:Projection)->bool:
	return -head.z.z+absf(head.x.z/lens.x.x)+absf(head.y.z/lens.y.y)>-.05

func _clip(src:MeshInstance3D,jet:Node3D):
	var transform_:Transform3D=jet.global_transform.affine_inverse()*src.global_transform
	var asset:=src.mesh
	var surface_ids:=PackedInt32Array()
	var cut:=ArrayMesh.new()
	var same:=true
	for surface in asset.get_surface_count():
		var arrays:=asset.surface_get_arrays(surface)
		var vertex:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var keep:=PackedByteArray()
		keep.resize(vertex.size())
		for i in vertex.size():
			var v:=transform_*vertex[i]
			keep[i]=int(v.z>.42 or absf(v.x)>1.04 and v.z>-3.19)
		var original:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var indexed:=not original.is_empty()
		var count:=original.size() if indexed else vertex.size()
		var indices:=PackedInt32Array()
		for k in range(0,count,3):
			var a:=original[k] if indexed else k
			var b:=original[k+1] if indexed else k+1
			var c:=original[k+2] if indexed else k+2
			if keep[a]+keep[b]+keep[c]>=2:
				indices.append(a)
				indices.append(b)
				indices.append(c)
		included+=indices.size()/3
		omitted+=(count-indices.size())/3
		if indices.size()!=count:same=false
		if indices.is_empty():continue
		arrays[Mesh.ARRAY_INDEX]=indices
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		cut.surface_set_material(surface_ids.size(),asset.surface_get_material(surface))
		surface_ids.append(surface)
	if surface_ids.is_empty():return
	_register(src,asset if same else cut,surface_ids)

func _register(src:MeshInstance3D,mesh_:Mesh,surfaces:PackedInt32Array):
	var twin:=MeshInstance3D.new()
	twin.mesh=mesh_
	twin.layers=LAYER
	twin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(twin)
	parts[src]=[twin,surfaces]

func setup(c):
	hide()
	c.add_child(self)
	var jet:Node3D=c.g.hero
	for part:MeshInstance3D in jet.get_child(0).find_children("*","MeshInstance3D",true,false):
		if part.name==&"Silhouette" or not part.mesh:continue
		if part.mesh is ArrayMesh:_clip(part,jet)
		elif part.mesh is QuadMesh or part.mesh is SphereMesh:_register(part,part.mesh,PackedInt32Array())
	# The three fixed-wing rigs mount their moving beacons at the root.
	for part in jet.get_children():
		if part is MeshInstance3D and (part.mesh is QuadMesh or part.mesh is SphereMesh) and absf(part.position.x)>3.:
			_register(part,part.mesh,PackedInt32Array())

func project(c):
	var g=c.g
	deployed=c.opacity>.96 and not g.hero.visible and sees_aft(c.view.basis,g.cam.get_camera_projection())
	if not deployed:
		hide()
		return
	for src in parts:
		var data:Array=parts[src]
		var twin:MeshInstance3D=data[0]
		twin.global_transform=src.global_transform
		twin.visible=src.visible
		twin.material_override=src.material_override
		for i in data[1].size():
			var ink:Material=src.get_surface_override_material(data[1][i])
			if twin.get_surface_override_material(i)!=ink:twin.set_surface_override_material(i,ink)
	if DisplayServer.get_name()=="headless":return
	show()
	if not RenderingServer.frame_post_draw.is_connected(hide):
		RenderingServer.frame_post_draw.connect(hide,CONNECT_ONE_SHOT)
