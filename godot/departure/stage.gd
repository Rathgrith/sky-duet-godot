extends Node3D
## The floating Deck 07, its running lights and the aircraft undercarriage.
## Positions below are in deck coordinates, with the lip at -139 m.

const STEEL = preload("res://departure/chassis.gdshader")
const WASH = preload("res://departure/wash.gdshader")
const ENAMEL = preload("res://departure/enamel.gdshader")
const MOUNTS = [
	[2.28,6.47,1.94,2.37,.495], [2.09,5.39,1.82,1.92,.436],
	[2.54,5.08,2.05,2.35,.45], [2.11,4.07,1.46,1.66,.404]
]
var deck = ShaderMaterial.new()
var spray = ShaderMaterial.new()
var gear = Node3D.new()
var mounts
var tint
var lamp = OmniLight3D.new()
var port = Node3D.new()

func part(target,mesh,material):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.add_child(node)
	return node

func build(g):
	var i = g.host.plane
	mounts = MOUNTS[i]
	tint = Color("ffc84b") if g.host.pilot else Color("ff456a")
	add_child(port)
	add_child(gear)
	add_child(lamp)
	lamp.omni_range = 8.4
	lamp.omni_attenuation = .96
	var steel = ShaderMaterial.new()
	steel.shader = STEEL
	part(port,load("res://departure/skyport.res"),steel)
	var print_map:Image = load("res://departure/enamel.res")
	if not print_map.has_mipmaps(): print_map.generate_mipmaps()
	deck.shader = ENAMEL
	deck.set_shader_parameter("print_map",ImageTexture.create_from_image(print_map))
	deck.set_shader_parameter("pilot",float(g.host.pilot))
	deck.set_shader_parameter("span",[1.,.85,.89,.74][i])
	deck.set_shader_parameter("stations",Vector3(mounts[2],mounts[1],mounts[3]))
	var strip = PlaneMesh.new()
	strip.size = Vector2(36,191)
	part(port,strip,deck).position.z = -43.5
	for side in [-1,0,1]:
		var nose = side==0
		var mat = steel.duplicate()
		var radius = mounts[4]*(.77 if nose else 1.)
		mat.set_shader_parameter("hub",Vector2(side*.222,radius-mounts[0]+.1))
		var strut = part(gear,load("res://departure/leg%d_%d.res"%[i,side+1]),mat)
		strut.position = Vector3(side*(mounts[2]-.222),-.1,-mounts[1] if nose else mounts[3])
	spray.shader = WASH
	spray.set_shader_parameter("tint",tint)
	var data = MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = QuadMesh.new()
	data.instance_count = 300 if g.host.quality==0 else 412
	for k in data.instance_count: data.set_instance_transform(k, Transform3D.IDENTITY)
	var mist = MultiMeshInstance3D.new()
	mist.multimesh = data
	mist.custom_aabb = AABB(Vector3(-48,-2,-181),Vector3(96,24,257))
	mist.material_override = spray
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	port.add_child(mist)

func update(g,t,dist,height,power,inside):
	port.visible = dist<211.
	gear.visible = not inside and t<7.65
	if gear.visible:
		gear.transform = Transform3D(g.hero.basis,g.pos-position)
		for n in gear.get_children():
			var side = n.get_index()-1
			var nose = side==0
			var rad = mounts[4]*(.77 if nose else 1.)
			var fold = smoothstep(6.865 if nose else 6.8,7.65,t)
			n.rotation = Vector3((-1.63 if nose else 1.62)*fold,0,-side*.35*fold)
			n.visible = fold<.984
			var ground = gear.transform*Vector3(side*mounts[2],rad-mounts[0],n.position.z)
			n.material_override.set_shader_parameter("travel",clampf((ground.y-rad)/gear.basis.y.y,-.46,.112))
			var off = 6.16 if nose else 6.4
			var station = 139.*pow((off-3.5)/2.9,2)
			var rolled = dist if t<=off else station+2.*station/(off-3.5)*(1.-exp(-1.65*(t-off)))/1.65
			n.material_override.set_shader_parameter("spin",Vector2(-rolled/rad,(1 if nose else side)*PI*.5*smoothstep(.32,.92,fold)))
	lamp.visible = port.visible and not inside
	if not port.visible: return
	for mat in [deck,spray]:
		mat.set_shader_parameter("clock",t)
		mat.set_shader_parameter("roll",dist)
	deck.set_shader_parameter("lift",height)
	var seal = t<2.35
	lamp.position = g.pos-position+Vector3(0,2,1.55) if seal else g.pos-position+Vector3(0,-.58,[10.86,9.9,10.85,8.61][g.host.plane])
	lamp.light_color = tint if seal else Color("8b9fff")
	lamp.light_energy = 4.1*exp(-pow((t-2.045)/.217,2)) if seal else 2.9*power
	for j in 36:
		var z = -135.71+5*j
		var color = Color(1.7,1.14,.32) if j>3 else Color(3.7,.21,.06)
		var above = .37 if absf(fposmod(z+142,48.)-24.)<7.7 else .12
		for side in [-1.,1.]:
			var p = position+Vector3(side*17.75,above,z)
			g.fx.streak(p,p+Vector3.BACK*.43,.21,color)
	var edge = exp(-pow((t-6.63)/.42,2))
	if edge>.001:
		for j in 112:
			var a = j*2.4
			var r = 7+14*fposmod(.618*j,1.)
			var p = position+Vector3(cos(a)*r,maxf(-1,5+sin(a)*r),-168+31*fposmod(j*.347,1.))
			var color = Color(tint if j%3 else Color("ffedd2"),edge*.79)
			g.fx.orb(p,.16+.37*fposmod(j*.932,1.),color)
			g.fx.streak(p,p+Vector3.BACK*(2.+3.83*fposmod(j*.247,1.)),.035,color)
