extends Node3D
## Five batches from the original valley. The water falls in local ridge
## coordinates so the same meshes work in the campaign and free flight.
const GRAIN := preload("res://scenery/fall_grain.res")
const MESHES := [
	preload("res://scenery/fall_basalt.res"),
	preload("res://scenery/fall_pool.res"),
	preload("res://scenery/fall_curtain.res"),
	preload("res://scenery/fall_spray.res"),
	preload("res://scenery/fall_spume.res")
]
const SHADERS := [
	preload("res://scenery/fall_basalt.gdshader"),
	preload("res://scenery/fall_pool.gdshader"),
	preload("res://scenery/fall_curtain.gdshader"),
	preload("res://scenery/fall_spray.gdshader"),
	preload("res://scenery/fall_spume.gdshader")
]
var streams: Array[ShaderMaterial] = []

func setup(origin: Vector3, night: bool) -> void:
	position = origin
	for i in MESHES.size():
		var shader := ShaderMaterial.new()
		shader.shader = SHADERS[i]
		shader.render_priority = -126+i
		shader.set_shader_parameter("moonlight",float(night))
		shader.set_shader_parameter("rock",GRAIN)
		streams.append(shader)
		var part := MeshInstance3D.new()
		part.mesh = MESHES[i]
		part.material_override = shader
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 290. if i==3 else 72.
		part.visibility_range_end = 17000. if i <= 2 else 9800.
		add_child(part)

func tick(clock: float) -> void:
	for material in streams:
		material.set_shader_parameter("time",clock)
