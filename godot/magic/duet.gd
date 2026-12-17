extends Node3D
## The pod's satellites and the pilot's familiars share a cut and colour.
## They unfold in different frames as the aircraft and pilot separate.
const Silk = preload("res://magic/silk.gd")
const FRAME = preload("res://magic/frame.gdshader")
const STONE = preload("res://magic/stone.gdshader")
const COLLAR = preload("res://magic/collar.gdshader")
const SEAL = preload("res://magic/seal.gdshader")
const AURA = preload("res://magic/aura.gdshader")
var chant:=preload("res://magic/chant.gd").new()
var pivot = Node3D.new()
var setting = Node3D.new()
var silk = Silk.new()
var light
var dial
var collar
var lens
var frame
var orbit
var stamp
var broom_light:MeshInstance3D
var wheel:=Vector4.ZERO
var skill:=0.
var arms = []
var satellites = []
var link_data:=Vector4.ZERO
var gesture:=Vector4.ZERO
var fold:=Vector2.ZERO
var attitude:=Basis.IDENTITY
var _previous:=Vector4.ZERO
var stone = ShaderMaterial.new()
var brass = StandardMaterial3D.new()
var tint
var idx = 0
var clock = 0.

func _part(parent,mesh,material):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _film(shader):
	var material = ShaderMaterial.new()
	material.shader = shader
	return material

func _glow(parent):
	var mat = _film(AURA)
	mat.set_shader_parameter("tint",tint)
	return _part(parent,QuadMesh.new(),mat)

func _glint(parent:Node3D,broom:=false):
	var mat:ShaderMaterial=_film(preload("res://magic/ghost_light.gdshader"))
	mat.set_shader_parameter("witch",idx==1)
	mat.set_shader_parameter("broom",broom)
	mat.render_priority=8
	return _part(parent,QuadMesh.new(),mat)

func _collar():
	# The outer lip sweeps back from the two satellites. Paint the curled
	# strip in angular coordinates so the tip rises smoothly during scan.
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 113:
		var a = TAU*i/112.
		for j in 5:
			var r = .615+.84*j/4.
			st.set_uv(Vector2(2.*i/112.-1.,r))
			st.add_vertex(Vector3(sin(a)*r,cos(a)*r,.09+.11*cos(a)+.14*cos(2.*a)-.93*(r-.89)*(r-.89)))
			if i and j:
				var k = i*5+j
				for v in [k-6,k-1,k,k,k-5,k-6]: st.add_index(v)
	return st.commit()

var socket:=Node3D.new()

func build(g):
	add_child(chant)
	idx = g.host.pilot
	tint = Color("ffb429") if idx else Color("ff294b")
	g.pilot.add_child(pivot)
	pivot.add_child(socket)
	socket.add_child(setting)
	pivot.add_child(silk)
	silk.build(idx)
	var metal = _film(FRAME)
	frame = _part(setting,load("res://magic/frame%d.res"%idx),metal)
	orbit = _part(setting,load("res://magic/orbit%d.res"%idx),metal)
	stone.shader = STONE
	stone.set_shader_parameter("gain",1.23)
	stone.set_shader_parameter("star",float(idx))
	var mount = stone.duplicate()
	mount.set_shader_parameter("gain",.76)
	var gem = load("res://magic/stone%d.res"%idx)
	lens = _part(setting,gem,mount)
	lens.scale = Vector3.ONE*(.405 if idx else .37)
	light = _glow(socket)
	light.position.z = -.024
	collar = _part(socket,_collar(),_film(COLLAR))
	collar.material_override.render_priority = 4
	var ink = _film(SEAL)
	ink.set_shader_parameter("tint",tint)
	ink.set_shader_parameter("lines",ImageTexture.create_from_image(load("res://magic/seal%d.res"%idx)))
	dial = _part(socket,QuadMesh.new(),ink)
	dial.position.y = -.18
	stamp = _part(pivot,dial.mesh,ink.duplicate())
	stamp.material_override.set_shader_parameter("tint",Color("ffb122" if idx else "ff2050"))
	brass.albedo_color = Color("ffcc6a")
	brass.emission_enabled = true
	brass.emission = Color("ffab33")
	brass.metallic = .57
	brass.roughness = .23
	var band = TorusMesh.new()
	band.inner_radius = .971
	band.outer_radius = 1.029
	band.rings = 56
	band.ring_segments = 6
	var wire=StandardMaterial3D.new()
	wire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	wire.albedo_color=Color(Color("ffdf85" if idx else "ffb0ab")*1.8,1.)
	var thin=TorusMesh.new()
	thin.inner_radius=.143
	thin.outer_radius=.161
	thin.rings=36
	thin.ring_segments=6
	for i in 2:
		var hub:=Node3D.new()
		socket.add_child(hub)
		var jewel=_part(hub,gem,mount)
		jewel.scale=Vector3.ONE*(.137 if idx else .101)
		var arc=_part(hub,thin,wire)
		var aura=_glow(hub)
		aura.position.z=-.055
		aura.material_override.set_shader_parameter("tint",Color("ffcb4d" if idx else "ff4264"))
		satellites.append([hub,jewel,arc,aura])
		var arm = Node3D.new()
		pivot.add_child(arm)
		var core = _part(arm,gem,stone)
		var rim = Node3D.new()
		arm.add_child(rim)
		_part(rim,band,brass).rotation.x = PI*.5
		for side in [-1.,1.]:
			var bead = SphereMesh.new()
			bead.radial_segments = 4
			bead.rings = 1
			bead.radius = .091
			bead.height = .34
			_part(rim,bead,brass).position.y = side
		var flash = _glint(arm)
		arms.append([arm,core,rim,flash])
	if idx:broom_light=_glint(pivot,true)
	tick(g,0.)

# Preserve the final gesture rather than inheriting the escort's speed,
# bank or thrust on return. The release/recall clock is unscaled.
func _sample(g,charge:float):
	link_data=g.duo.pod_signal(g) if charge>=.999 else Vector4.ZERO
	fold=Vector2.ZERO
	wheel=Vector4.ZERO
	skill=0.
	if g.human:
		var open:=smoothstep(.64,1.1,1.14-g.detach) if g.detach>0. else 1.
		wheel=Vector4(g.rider.yaw,g.rider.pitch,g.rider.lean,open)
		skill=g.rider.flash
		_previous=Vector4(smoothstep(3.,103.,g.velocity.length()),maxf(g.rider.flash,float(g.flash>0.)),g.rider.burn,g.rider.fire)
		gesture=_previous
		attitude=g.rider.basis
		fold.y=-g.bank
	elif g.return_t>0.:
		var tr:Dictionary=g.duo.transition(g)
		var end:float=.32 if tr.forced else tr.recall.duration+.048
		fold=Vector2(smoothstep(.02,end,tr.elapsed),-g.bank if tr.forced else tr.recall.bank)
		gesture=_previous*(1.-smoothstep(0.,.3,tr.elapsed))
		attitude=g.rider.basis
	else:
		_previous=Vector4.ZERO
		gesture=Vector4.ZERO
		attitude=g.pilot.basis

func tick(g,dt):
	clock += dt
	var t = clock
	var charge = clampf(g.pilot.seal,.0,1.)
	var flight = (g.human or g.return_t>0.) and g.cut!="takeoff"
	if "rider" in g: _sample(g,charge)
	var linked:=link_data.y>.5
	var pulse = .5+.5*sin(t*4.27)
	var flash = 4.*charge*(1.-charge)
	var strength = lerpf(.17,1.,charge)
	var spark = .19+.03*pulse
	var enabled = charge>.006
	pivot.visible = flight or enabled
	if enabled and flight and "hero" in g and g.hero and "offset" in g.duo:
		var rest=Transform3D(g.duo.pod_rotation,g.hero.to_global(g.duo.offset))
		socket.transform=g.pilot.global_transform.affine_inverse()*rest
	else: socket.transform=Transform3D.IDENTITY
	setting.visible = enabled
	dial.visible = enabled
	light.visible = enabled
	collar.visible=charge>=.999 and not g.cut and link_data.x>0.
	if collar.visible:
		collar.material_override.set_shader_parameter("link_data",link_data)
		collar.material_override.set_shader_parameter("phase",t if g.host.hud_shake else 0.)
	for i in 2:
		var sat=satellites[i]
		sat[0].visible=charge>.04
		if charge<=.04:continue
		var side:=1. if i else -1.
		var a:float=t*1.95+side*1.32
		sat[0].position=Vector3(side*(1.26+.12*cos(a)+flash*.33),.13+.146*sin(a),-.13+.26*sin(t*1.42+side))
		sat[0].scale=Vector3.ONE*maxf(.001,smoothstep(.04,.91,charge))
		sat[1].rotation.z=side*t*1.63
		sat[2].rotation=Vector3(PI*.5,.57*sin(a),0.)
		sat[3].scale=Vector3.ONE*(.98 if linked else .67)
		sat[3].material_override.set_shader_parameter("intensity",.9 if linked else .51)
	if enabled:
		setting.scale = Vector3.ONE*maxf(.001,smoothstep(0.,.86,charge))
		setting.rotation = Vector3(-.263+.077*sin(t*2.),.127*sin(t*1.35),.08*cos(t*1.41))
		lens.rotation = Vector3(.079*cos(t*1.71),.085*cos(t*1.13),(-.65 if idx else 1.23)*t+flash*.53)
		frame.rotation.z = .24*t if idx else .055*sin(3.12*t)
		orbit.rotation = Vector3(-.48+.35*sin(t*1.7),.59*cos(t),t*.65)
		dial.rotation = Vector3(-PI*.5+.16,0.,t*(-1.04 if idx else .68)+TAU*flash*.08)
		dial.scale = Vector3.ONE*(1.81+.13*pulse+flash*2.86)
		dial.material_override.set_shader_parameter("intensity",.92*strength)
		light.scale = Vector3.ONE*(1.67+.09*pulse+1.35*flash)
		light.material_override.set_shader_parameter("intensity",strength*spark+flash*.55)
	# familiars.js: the pilot's pair sweep inward during a normal catch.
	# On a hit they collapse locally before the camera reaches the jet.
	var gain:float=(1.-smoothstep(.12,.93,charge))*(1.-smoothstep(.59,1.,fold.x)) if flight else 0.
	var flutter:=1. if g.host.hud_shake else .54
	var phase:=fold.x*PI*.83*flutter
	var axis:Basis=g.pilot.basis.orthonormalized().inverse()*attitude
	var rush:=gesture.z*gain
	var magic:=gesture.y
	var fire:=gesture.w
	var shield:bool=g.invulnerable>0.
	# The casting circle belongs to the flight axis, not the tilted body.
	# It fades in after the handoff flash and never follows the return.
	stamp.visible=g.human and wheel.w>.001
	if stamp.visible:
		var facing:=Basis.from_euler(Vector3(wheel.y,-wheel.x,t*.79+wheel.z))
		var width:float=2.14+.25*sin(t*1.2)+.66*skill
		var origin:Vector3=g.pos+facing.z*.061-Vector3.UP*.087
		var local:Transform3D=g.pilot.transform.affine_inverse()
		stamp.transform=local*Transform3D(facing.scaled(Vector3.ONE*width),origin)
		stamp.material_override.set_shader_parameter("intensity",(.081+.156*fire+.35*skill)*wheel.w)
	brass.emission=Color("38ebff") if shield else Color("ffab33")
	brass.emission_energy_multiplier=1.63 if shield else .54
	var heads:=[]
	for i in 2:
		var arm=arms[i][0]
		arm.visible=gain>.001
		if not arm.visible:continue
		var core=arms[i][1]
		var rim=arms[i][2]
		var glow=arms[i][3]
		var side:=1. if i else -1.
		var w:float=t*2.68+i*.98
		var offset:float=side*(.926+.112*cos(2.*t)+.214*magic+.13*rush)
		var h:=.095+.155*sin(w)*flutter+.11*gesture.x+side*fold.y*.44
		var z:=.08+.16*cos(w)-.39*fire-.24*magic
		arm.position=axis*Vector3(offset*cos(phase),h+offset*sin(phase),z-.43*sin(phase))*gain
		arm.basis=axis*gain
		var radius:float=(.158 if idx else .128)*(1.+.103*magic+.11*rush)
		core.scale=Vector3.ONE*radius
		core.rotation=Vector3(.174*sin(w),.31*cos(w),side*t*(1.12 if idx else 1.69)*flutter)
		rim.scale=Vector3.ONE*radius*((1.104 if idx else 1.218)+.118*smoothstep(0.,.11,g.invulnerable))
		rim.rotation=Vector3(.22+.47*sin(w),side*(.48+.32*sin(w)),side*t*.91)
		glow.scale=Vector3.ONE*.43
		glow.material_override.set_shader_parameter("pulse",Vector4(w*.4,magic,fire,gesture.x))
		heads.append(arm.position)
	if broom_light:broom_light.visible=gain>.01 and g.pilot.broom.visible
	if gain>.01:
		if idx:
			var tip:Vector3=g.pilot.broom.transform*Vector3(0,.145,1.29)
			heads.append(tip)
			broom_light.position=tip
			broom_light.scale=Vector3.ONE*(.334*gain)
			broom_light.material_override.set_shader_parameter("pulse",Vector4(t*.9,magic,fire,gesture.x))
		silk.weave(heads,t,gain,flutter,gesture.x,rush,fire)
	else:
		silk.reset()
