extends RefCounted
## Ame-no-Iwafune. The full-size Three.js parts were baked in local space.
## Gameplay positions live on the parent, independent of the visual scale.

const HULL := preload("res://scenery/fortress_hull.res")
const WHEEL := preload("res://scenery/fortress_wheel.res")
const IRIS := preload("res://scenery/fortress_iris.res")
const SILK := preload("res://scenery/fortress_silk.res")
const LIGHTS := preload("res://scenery/fortress_lights.res")
const INNER := preload("res://scenery/fortress_seal0.res")
const OUTER := preload("res://scenery/fortress_seal2.res")
const METAL := preload("res://scenery/fortress_hull.gdshader")
const RADIANCE := preload("res://scenery/fortress_radiance.gdshader")

static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "AmeNoIwafune"
	var visual := Node3D.new()
	visual.name = "FlyingShrine"
	visual.scale = Vector3.ONE * (860.0 / HULL.get_aabb().size.x)
	root.add_child(visual)
	_part(visual,HULL,Vector3.ZERO)
	_part(visual,SILK,Vector3.ZERO,0.,true)
	_part(visual,WHEEL,Vector3(0,29,-2),.081).rotation.x = .04
	_part(visual,IRIS,Vector3(0,28,202),.33)
	var stars := ImageTexture.create_from_image(OUTER)
	var gold := ImageTexture.create_from_image(INNER)
	_seal(visual,stars,Vector3(0,38,-163),441.,-.068,Vector3(2.8,.23,.11),.772)
	_seal(visual,stars,Vector3(0,27,172),143.,-.31,Vector3(1.38,.19,.027),.772)
	_seal(visual,gold,Vector3(0,28,219),79.,.33,Vector3(3.2,1.45,.33))
	for p in [Vector3(-271,19,128),Vector3(277,19,128),Vector3(-119,94,156),Vector3(119,94,156)]:
		_seal(visual,gold,p,53.,signf(p.x)*.57,Vector3(2.69,.72,.32))
	_lights(visual)
	return root

static func _mesh(root: Node3D, shape: Mesh, p: Vector3, mat: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = p
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 22.
	root.add_child(node)
	return node

static func _part(root: Node3D, shape: Mesh, p: Vector3, spin:=.0, silk:=false) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = METAL
	mat.set_shader_parameter("spin",spin)
	mat.set_shader_parameter("silk",silk)
	return _mesh(root,shape,p,mat)

static func _seal(root: Node3D, disc: Texture2D, p: Vector3, radius: float, spin: float, tint: Vector3, aperture:=.0) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = RADIANCE
	mat.set_shader_parameter("disc",disc)
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("aperture",aperture)
	mat.set_shader_parameter("spin",spin)
	var shape := QuadMesh.new()
	shape.size = Vector2.ONE*radius*2.
	var seal := _mesh(root,shape,p,mat)
	if absf(p.x)>250:
		seal.name = "Port" if p.x<0 else "Starboard"

static func _lights(root: Node3D) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = QuadMesh.new()
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = LIGHTS.get_height()
	for i in batch.instance_count:
		var p := LIGHTS.get_pixel(0,i)
		var s := LIGHTS.get_pixel(2,i)
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(p.r,p.g,p.b)))
		batch.set_instance_color(i,LIGHTS.get_pixel(1,i)/8.)
		batch.set_instance_custom_data(i,Color(s.r,s.g,s.b,i))
	var node := MultiMeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = RADIANCE
	mat.set_shader_parameter("lamps",true)
	node.multimesh = batch
	node.material_override = mat
	node.extra_cull_margin = 130.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
