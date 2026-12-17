extends Node3D
## The cover uses the same meshes, wing pivots and paint slots as flight.
## The camera and all lights belong to this node. No menu or input state
## is changed here. Free the node on leaving the title.
const Aircraft = preload("res://aircraft.gd")
const Detail = preload("res://hangar/flight_detail.gd")
const Gesture = preload("res://cover/gesture.gd")
const PLATE = preload("res://cover/skies.gdshader")
const FUSELAGE = [21.4,18.1,19.1,15.45]
const VERTICAL = .787820951
const ASPECT = 16./9.
const PLATES = {"sun":"day","moon":"moon","waterfall":"valley","lanterns":"nightfall"}
var host
var lens = Camera3D.new()
var light = DirectionalLight3D.new()
var bounce = DirectionalLight3D.new()
var key = DirectionalLight3D.new()
var backdrop = ShaderMaterial.new()
var jet
var actors = []
var charms = []
var trail = ImmediateMesh.new()
var night = 0.
var scene = 0.
var valley = false
var dwell = 0.
var clock = 1.65
var who = 0.
var paint = -1
var chosen = -1
var age = 1.

func build(app):
	host = app
	name = "SkyDuetCover"
	var sky = MeshInstance3D.new()
	backdrop.shader = PLATE
	for label in PLATES:
		var tag = PLATES[label]
		backdrop.set_shader_parameter(label,load("res://cover/%s.res"%tag))
	sky.mesh = QuadMesh.new()
	sky.material_override = backdrop
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.position = Vector3(0,0,-86)
	add_child(sky)
	lens.fov = 43.
	lens.near = .17
	lens.far = 131.
	lens.environment = Environment.new()
	lens.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lens.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	add_child(lens)
	lens.current = true
	add_child(light)
	add_child(bounce)
	add_child(key)
	light.look_at(Vector3(-.37,-.68,.7))
	bounce.look_at(Vector3(.58,-.17,-.8))
	key.look_at(Vector3(-.87,.19,-.51))
	who = float(host.pilot)
	night = float(host.night)
	valley = host.title_item()=="ground"
	scene = float(valley)
	chosen = host.pilot
	for i in 2:
		var actor = Aircraft.make_pilot(i)
		add_child(actor)
		actors.append(actor)
		var charm = Gesture.new()
		add_child(charm)
		charm.build(i)
		charms.append(charm)
	var ribbon = MeshInstance3D.new()
	ribbon.mesh = trail
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ribbon.material_override = mat
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)
	tick(0.)

func _location(x,y,z):
	return Vector3((x-.5)*VERTICAL*ASPECT*z,(.5-y)*VERTICAL*z,-z)

func _weather(t,dt,motion):
	var selection = host.title_item()=="ground"
	if valley!=selection:
		valley=selection
		dwell=0.
	dwell+=dt
	if not motion or dwell>=.095: scene=move_toward(scene,float(valley),dt/.325 if motion else 1.)
	night=move_toward(night,float(host.night),dt/.325 if motion else 1.)
	var dusk = smoothstep(0.,1.,scene)
	var moon = smoothstep(0.,1.,night)
	backdrop.set_shader_parameter("clock",t)
	backdrop.set_shader_parameter("gorge",dusk)
	backdrop.set_shader_parameter("dark",moon)
	var env = lens.environment
	env.ambient_light_color = Color("b8cce5").lerp(Color("829cea"),moon)
	env.ambient_light_energy = lerpf(.64,.4,moon)
	light.light_color = Color("fff1d8").lerp(Color("ffbd82"),dusk*.66).lerp(Color("b4ceff"),moon)
	light.light_energy = lerpf(1.32,.89,moon)
	bounce.light_color = Color("ffe5d1").lerp(Color("99baff"),moon)
	bounce.light_energy = lerpf(.56,.37,moon)
	key.light_color = Color("fff0dd").lerp(Color("bedaff"),moon)
	key.light_energy = lerpf(.39,.53,moon)

func _aircraft(t,bank):
	var index=host.plane
	if not jet or jet.index!=index:
		if jet:
			jet.hide()
			jet.queue_free()
		jet=Aircraft.make_jet(index,0)
		Detail.attach(jet,index)
		add_child(jet)
		paint=-1
	var scheme = Aircraft.finish(host.livery,index,host.pilot)
	if paint!=scheme:
		paint = scheme
		Aircraft.set_livery(jet,paint)
	var bob=sin(t*.57)
	var wave=.5+.5*sin(t*.282)
	var depth=FUSELAGE[index]/(.412*ASPECT*VERTICAL)
	jet.position=_location(.776+.009*cos(t*.43),.317+.014*bob-.023*bank,depth)
	jet.rotation=Vector3(.114+.021*sin(t*.37),2.23-.075*sin(t*.18),.643+.159*wave+.14*bank)
	jet.time=t
	jet.thrust=.21
	Aircraft.animate_unit(jet,0.,0.,false)
	trail.clear_surfaces()
	var aft=jet.basis.z
	for side in [-1,1]:
		var tip=jet.transform*Aircraft.wingtip(jet,side)
		trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in 14:
			var u=j/13.
			var v=tip+aft*24.*u+Vector3.UP*1.58*u*u
			var axis=v.cross(aft).normalized()*(.019+.041*u)
			trail.surface_set_color(Color(Color("ffeccf").lerp(Color("8fbff7"),night),.49*(1.-u)))
			trail.surface_add_vertex(v-axis)
			trail.surface_add_vertex(v+axis)
		trail.surface_end()

func tick(dt):
	var motion = host.hud_shake
	clock += dt
	var t = clock if motion else 1.3
	if host.pilot!=chosen:
		chosen=host.pilot
		age=0.
	age+=dt
	_weather(t,dt,motion)
	who=move_toward(who,float(chosen),dt/.596 if motion else 1.)
	var witch=smoothstep(0.,1.,who)
	_aircraft(t,sin(PI*witch))
	for i in 2:
		var rider=actors[i]
		var charm=charms[i]
		var away=1.-witch if i else witch
		var off=away*away
		rider.visible=off<.999
		charm.visible=rider.visible
		if not rider.visible: continue
		var sign_=1. if i else -1.
		var sweep=4.*off*(1.-off)
		var x=.537+sign_*off*.243+.006*sin(t*.72)
		var y=.477
		y=y+sign_*off*1.01+.009*cos(t*1.23)
		var size=(.556 if i else .575)*(1.-.29*off)
		rider.position=_location(x,y,2.08/(size*VERTICAL))
		rider.rotation=Vector3(.083+.02*sin(t*.57)+sweep*.16,(2.46 if i else 2.65)-.079*sin(t*.58),-.198+.053*sin(t*.65)-sweep*.14)
		rider.turn=.09+.067*sin(t*.91)+sweep*(-.16 if i else .21)
		rider.thrust=.51+.089*sin(t*.56)+sweep*.256
		rider.time=t
		rider.context={"night":night,"active":true,"vel":-rider.basis.z*rider.thrust*99.,"boost":rider.thrust}
		Aircraft.animate_unit(rider,0.,rider.turn,false)
		charm.pose(rider,t,age if i==chosen else 1.,motion)
