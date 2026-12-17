extends Node3D
## Three silk strips share one rolling history. Store each source in world
## space, then move the sampled strip into the current pilot frame. The
## leading edge follows a fast turn before the tail catches up.
const SAMPLES := 48
const SPAN := .34
const SILK := preload("res://magic/silk.gdshader")
const SCATTER := preload("res://magic/scatter.gdshader")
var history = []
var material = ShaderMaterial.new()
var strips = ImmediateMesh.new()
var motes = MultiMesh.new()
var idx = 0
var strands = 2
var path = PackedVector3Array()
var widths = PackedFloat32Array()
var cursor = 0

func build(i):
	idx = i
	strands = 2+i
	path.resize(SAMPLES+1)
	widths.resize(SAMPLES+1)
	material.shader = SILK
	material.set_shader_parameter("star",float(i))
	var fabric = MeshInstance3D.new()
	fabric.mesh = strips
	fabric.material_override = material
	fabric.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fabric)
	var sparks = MultiMeshInstance3D.new()
	motes.transform_format = MultiMesh.TRANSFORM_3D
	motes.mesh = QuadMesh.new()
	motes.use_colors = true
	motes.use_custom_data = true
	motes.instance_count = strands*17
	motes.visible_instance_count = 0
	sparks.multimesh = motes
	sparks.custom_aabb = AABB(Vector3(-68,-68,-68),Vector3.ONE*136.)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat = ShaderMaterial.new()
	mat.shader = SCATTER
	mat.set_shader_parameter("star",float(i))
	sparks.material_override = mat
	add_child(sparks)
	var lights:=MultiMeshInstance3D.new()
	lights.multimesh=motes
	lights.custom_aabb=sparks.custom_aabb
	lights.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow:=ShaderMaterial.new()
	glow.shader=preload("res://magic/ghost_light.gdshader")
	glow.set_shader_parameter("motes",true)
	glow.render_priority=8
	lights.material_override=glow
	add_child(lights)

func reset():
	if visible:
		history.clear()
		visible = false

func weave(heads,t,gain,flutter,speed,rush,fire):
	visible = true
	var frame = get_parent().global_transform
	var p = frame.origin
	if history and (t<history[0][0] or t-history[0][0]>.15 or p.distance_squared_to(history[0][1])>4225):
		history.clear()
	var snap = [t,p]
	for head in heads: snap.append(frame.basis*head)
	if history and t==history[0][0]:
		history[0] = snap
	else:
		history.push_front(snap)
		if history.size()>128: history.pop_back()
	var force = maxf(speed,.54*fire)
	material.set_shader_parameter("gain",gain*(.42+.58*force)*(.66+.34*flutter))
	material.set_shader_parameter("moment",t*flutter)
	strips.clear_surfaces()
	cursor = 0
	var span = SPAN*(.88+.12*speed)
	var local = frame.basis.inverse()
	for k in strands:
		var old = 0
		var mid = k==2
		var side = 0. if mid else 1. if k else -1.
		for j in SAMPLES+1:
			var u = j/float(SAMPLES)
			var when = t-span*u
			while old<history.size()-1 and history[old][0]>when: old+=1
			var a = history[maxi(0,old-1)]
			var b = history[old]
			var s = clampf((a[0]-when)/maxf(.000001,a[0]-b[0]),0.,1.)
			var drift = (a[1].lerp(b[1],s)-p)*(.036+u*(.29+.1*u))
			var ph = t*(6.6 if mid else 3.76)*flutter-u*(12. if mid else 8.)+k*.62
			var twist = flutter*u*(.225+.34*force)*gain
			var turn = Vector3((sin(ph)+side*.42)*twist,(cos(ph)-.48)*twist,u*(.62+.39*speed))
			path[j] = local*(a[2+k].lerp(b[2+k],s)+drift)+turn
			widths[j] = (.115 if mid else .083)*gain*(.79+.55*force+.41*rush)*(1.-u*.84)*(1.+.2*sin(2.*ph))
		strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in SAMPLES+1:
			var tangent = path[mini(j+1,SAMPLES)]-path[maxi(j-1,0)]
			strips.surface_set_normal(tangent.normalized() if tangent.length_squared()>1e-8 else Vector3.BACK)
			strips.surface_set_uv2(Vector2(k,widths[j]))
			strips.surface_set_uv(Vector2(-1.,j/float(SAMPLES)))
			strips.surface_add_vertex(path[j])
			strips.surface_set_uv(Vector2(1.,j/float(SAMPLES)))
			strips.surface_add_vertex(path[j])
		strips.surface_end()
		_scatter(k,t,force,rush,gain,flutter)
	motes.visible_instance_count = cursor

func _scatter(k,t,force,rush,gain,flutter):
	for i in 17:
		var phase = i*2.39996+k*1.42
		var u = fposmod(t*(1.62+.37*sin(phase))*flutter+i*.618+k*.45,1.)
		var j = floori(u*SAMPLES)
		var theta = phase*2.2+u*2.46
		var radius = (.041+u*(.22+.48*force))*(.83+.36*cos(phase))
		var fade = smoothstep(0.,.094,u)*(1.-smoothstep(.49,1.,u))*(.18+.82*force)*gain
		if fade<.018: continue
		var particle = path[j].lerp(path[j+1],u*SAMPLES-j)+Vector3(cos(theta),sin(theta),0)*radius
		var tint = (Color("ffcd44") if i%3 else Color("7eeeff")) if idx else (Color("ff2841") if i%2 else Color("ffb72b"))
		var card = i%5==0
		var length = (.044 if idx else .036)*(1.+.49*sin(phase)+.37*rush) if card else .012+.008*cos(phase*2.1)
		var dimensions = Vector3(1.,1.97 if card and not idx else 1.,1.)*length*2.48
		motes.set_instance_transform(cursor,Transform3D(Basis.from_scale(dimensions),particle))
		motes.set_instance_color(cursor,Color(tint,fade))
		motes.set_instance_custom_data(cursor,Color(theta+(t*flutter if card else .0),float(card),theta,0.))
		cursor += 1
