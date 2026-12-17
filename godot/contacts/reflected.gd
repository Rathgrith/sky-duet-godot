extends RefCounted
## Mirrored hardware needs a right-handed basis in the mobile renderer.
## Reflect the geometry once so normals and winding match on either wing.
static var cache:={}
static func shape(source:Mesh)->ArrayMesh:
	if cache.has(source):return cache[source]
	var result:=ArrayMesh.new()
	for n in source.get_surface_count():
		var a:=source.surface_get_arrays(n)
		var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for j in p.size():p[j].x=-p[j].x
		a[Mesh.ARRAY_VERTEX]=p
		if a[Mesh.ARRAY_NORMAL]!=null:
			var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			for j in normals.size():normals[j].x=-normals[j].x
			a[Mesh.ARRAY_NORMAL]=normals
		if a[Mesh.ARRAY_TANGENT]!=null:
			var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
			for j in range(0,tangents.size(),4):
				tangents[j]=-tangents[j]
				tangents[j+3]=-tangents[j+3]
			a[Mesh.ARRAY_TANGENT]=tangents
		var ids:=PackedInt32Array()
		if a[Mesh.ARRAY_INDEX]!=null:ids=a[Mesh.ARRAY_INDEX]
		else:ids=PackedInt32Array(range(p.size()))
		for j in range(0,ids.size(),3):
			var old:=ids[j]
			ids[j]=ids[j+2]
			ids[j+2]=old
		a[Mesh.ARRAY_INDEX]=ids
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		result.surface_set_material(n,source.surface_get_material(n))
	cache[source]=result
	return result
