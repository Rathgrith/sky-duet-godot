extends Node3D
## The collision mesh remains anchored to the ground, while distant peaks
## keep bounded parallax. Per-sector culling only submits the visible rim.
var mirror:=preload("res://scenery/lake_mirror.gd").new()

func setup(world):
	add_child(mirror)
	mirror.setup(world)
	var map:=ImageTexture.create_from_image(preload("res://scenery/lake_atlas.res"))
	var noise=world._cloud.get_shader_parameter("detail")
	for surface in [world._land,world._sea]:
		surface.set_shader_parameter("basin",map)
		surface.set_shader_parameter("lake_noise",noise)
	world._overlay.set_shader_parameter("lake_noise",noise)
	world._sky.set_shader_parameter("lake_atlas",map)
	var lacquer=world._landmarks.walls
	lacquer.shader=preload("res://scenery/lake_shrine.gdshader")
	lacquer.set_shader_parameter("grain",ImageTexture.create_from_image(preload("res://scenery/lake_grain.res")))
	lacquer.set_shader_parameter("contact",ImageTexture.create_from_image(preload("res://scenery/lake_shade.res")))
	lacquer.set_shader_parameter("night",float(world._night))
	var material:=ShaderMaterial.new()
	material.shader=preload("res://scenery/lake_range.gdshader")
	material.set_shader_parameter("basin",map)
	material.set_shader_parameter("lake_noise",noise)
	material.set_shader_parameter("sun",world.SUN.normalized())
	material.set_shader_parameter("night",float(world._night))
	var grid:=PlaneMesh.new()
	var span:=44000./10.
	grid.size=Vector2.ONE*span
	grid.subdivide_width=71
	grid.subdivide_depth=71
	for z in 10:
		for x in 10:
			var center:=Vector3(x-4.5,0,z-4.5)*span
			if center.length()>24700.:continue
			var tile:=MeshInstance3D.new()
			tile.mesh=grid
			tile.material_override=material
			tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.position=center
			tile.custom_aabb=AABB(Vector3(-span*.5,0,-span*.5),Vector3(span,7200,span))
			add_child(tile)
	RenderingServer.frame_pre_draw.connect(_track)

func _track():
	var world=get_parent()
	world._landmarks.walls.set_shader_parameter("moment",world._wind)
	var game=world.get_parent()
	if game and "front" in game and "pos" in game:
		var direction:=Vector2(game.front.x,game.front.z).normalized()
		world._land.set_shader_parameter("lake_course",Vector4(game.pos.x,game.pos.z,direction.x,direction.y))
	var camera:=get_viewport().get_camera_3d()
	if camera:
		if "hero" in game and is_instance_valid(game.hero):mirror.project(game,camera)
		var eye:=camera.global_position
		position=Vector3(eye.x,0,eye.z)
