extends MultiMeshInstance3D
## The valley uses its original deciduous and evergreen groves.
## The airfield windbreaks retain the smaller coastal silhouettes.
const GORGE := preload("res://scenery/gorge.res")
const SUMMITS := preload("res://scenery/summits.res")
const WOODLAND := preload("res://scenery/woodland.gd")

func setup(sample: Callable, bases: Array[Vector3], mission: int, sea: float, night:=false) -> void:
	if mission==1:
		var woods:=WOODLAND.new()
		add_child(woods)
		woods.setup(sample,SUMMITS if sea>800. else GORGE,sea,night,get_parent()._land)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 84197 + mission
	var trees: Array[Transform3D] = []
	var colors := PackedColorArray()
	for i in 680:
		var x := rng.randf_range(-9300., 9300.)
		var z := rng.randf_range(-7900., 7300.)
		if i < 270:
			# Coastal windbreaks shelter the hangars and flanks of the runway.
			x = (1. if i%2 else -1.) * rng.randf_range(334., 1520.)
			z = rng.randf_range(3490., 6590.)
		elif i < 470:
			var b := bases[i % bases.size()]
			var theta := rng.randf_range(0.,TAU)
			var radius := rng.randf_range(565., 860.)
			x = b.x + radius * cos(theta)
			z = b.z + radius * sin(theta)
		var h: float = sample.call(x,z)
		if h < sea+11. or h > sea+1275.:
			continue
		var blocked := false
		for b in bases:
			if Vector2(x-b.x,z-b.z).length_squared() < 221.*221.:
				blocked = true
				break
		if blocked:
			continue
		for j in 23:
			var px := x + rng.randf_range(-104.,104.)
			var pz := z + rng.randf_range(-126.,126.)
			if absf(px) < 288. and absf(pz-5220.) < 1140.:
				continue
			var ground: float = sample.call(px,pz)
			if ground < sea+7. or absf(ground-h) > 44.:
				continue
			var size := rng.randf_range(11.,27.)
			var extent := size * .57
			var basis := Basis.from_scale(Vector3(extent,size,extent))
			trees.append(Transform3D(basis,Vector3(px,ground+size*.345,pz)))
			var seed_value := rng.randf()
			colors.append(Color("1b382f").lerp(Color("5a6827"),seed_value))
	var fir := CylinderMesh.new()
	fir.radial_segments = 5
	fir.top_radius = 0.
	fir.bottom_radius = .52
	fir.height = 1.
	fir.cap_bottom = false
	fir.rings = 0
	var canopy := StandardMaterial3D.new()
	canopy.vertex_color_use_as_albedo = true
	canopy.vertex_color_is_srgb = true
	canopy.roughness = 1.
	fir.material = canopy
	var data := MultiMesh.new()
	data.mesh = fir
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_colors = true
	data.instance_count = trees.size()
	for i in trees.size():
		data.set_instance_transform(i,trees[i])
		data.set_instance_color(i,colors[i])
	multimesh = data
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
