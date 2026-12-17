extends Node3D
## The palm is solved in pilot space. Its familiar and stardust are in
## camera space, so the gem stays legible when the pilot banks away.
const Aircraft = preload("res://aircraft.gd")
const Stone = preload("res://magic/stone.gdshader")
const Scatter = preload("res://magic/scatter.gdshader")
const Aura = preload("res://magic/aura.gdshader")
var idx = 0
var carrier = Node3D.new()
var gem
var ring
var lamp
var particles = MultiMesh.new()
var tint
var count = 0

func _piece(root,mesh,material):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node

func build(index):
	idx = index
	tint = Color("ffcb51") if idx else Color("ff5360")
	add_child(carrier)
	var mat = ShaderMaterial.new()
	mat.shader = Stone
	mat.set_shader_parameter("star",float(idx))
	mat.set_shader_parameter("gain",1.23)
	gem = _piece(carrier,load("res://magic/stone%d.res"%index),mat)
	var brass = StandardMaterial3D.new()
	brass.albedo_color=Color("ffcc6a")
	brass.emission_enabled=true
	brass.emission=Color("ffab33")
	brass.emission_energy_multiplier=.54
	brass.roughness=.23
	brass.metallic=.57
	var circle = TorusMesh.new()
	circle.inner_radius=.971
	circle.outer_radius=1.029
	circle.rings=56
	circle.ring_segments=6
	ring = Node3D.new()
	carrier.add_child(ring)
	_piece(ring,circle,brass).rotation.x = PI*.5
	for side in [-1.,1.]:
		var bead=SphereMesh.new()
		bead.radius=.091
		bead.height=.34
		bead.radial_segments=4
		bead.rings=1
		_piece(ring,bead,brass).position.y=side
	var glow=ShaderMaterial.new()
	glow.shader=Aura
	glow.set_shader_parameter("tint",tint)
	glow.set_shader_parameter("intensity",.38)
	lamp=_piece(self,QuadMesh.new(),glow)
	var motes=MultiMeshInstance3D.new()
	particles.transform_format=MultiMesh.TRANSFORM_3D
	particles.mesh=QuadMesh.new()
	particles.use_colors=true
	particles.use_custom_data=true
	particles.instance_count=80
	particles.visible_instance_count=0
	motes.multimesh=particles
	motes.material_override=ShaderMaterial.new()
	motes.material_override.shader=Scatter
	motes.material_override.set_shader_parameter("star",float(idx))
	motes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)

func _palm(actor,t,k):
	var rig = actor.rig
	var hand = actor.joints["leftHand"]
	var head = actor.joints["head"]
	var gaze = Vector3(0.,k*(.71 if idx else .53),k*(.054+.024*sin(t*1.47)))
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*Quaternion.from_euler(gaze))
	var wave=.025*sin(t*2.1)
	var from=actor.body.transform*rig.get_bone_global_pose(hand).origin
	var goal=Vector3(-.579,.036+wave,-.253)
	Aircraft._reach(actor,"left",from.lerp(goal,k),Vector3(-.63,-.94,.16))
	var x=Vector3(1,-.14-wave,.192).normalized()
	var z=x.cross(Vector3.UP).normalized()
	var palm=Basis(x,z.cross(x),z)
	var base=actor.body.basis*rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis
	var q=(base.inverse()*palm).orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(q,k))
	for digit in ["Index","Middle","Ring","Little"]:
		for segment in ["Proximal","Intermediate","Distal"]:
			Aircraft._rotate(actor,"left"+digit+segment,0.,0.,.215*(1.-.68*k))
	var spot=actor.body.transform*rig.get_bone_global_pose(hand).origin
	return actor.transform*(spot+Vector3(-.09,.164+.022*cos(t*2.25),-.008))

func _spark(pos,extent,color,alpha,angle,card=false):
	var dims=Vector3(1.,1.84 if card and not idx else 1.,1.)*extent
	particles.set_instance_transform(count,Transform3D(Basis.from_scale(dims),pos))
	particles.set_instance_color(count,Color(color,alpha))
	particles.set_instance_custom_data(count,Color(angle,float(card),0.,0.))
	count+=1

func pose(rider,t,age,motion):
	var arm=smoothstep(-.52,.61,age)*(.89+.11*sin(t*.97)) if motion else .92
	var k=smoothstep(.03,.68,age) if motion else 1.
	carrier.position=_palm(rider,t,arm)
	carrier.visible=k>.001
	carrier.scale=Vector3.ONE*(.105 if idx else .084)*maxf(.001,k)
	gem.rotation=Vector3(.19*sin(t),.17*cos(t),t*(.85 if idx else -1.07))
	ring.rotation=Vector3(.5+.27*sin(t*1.38),.55*cos(t),t)
	ring.scale=Vector3.ONE*(1.18 if idx else 1.28)
	lamp.position=carrier.position
	lamp.scale=Vector3.ONE*.44*maxf(.001,k)
	count=0
	if motion:
		for i in 13:
			var f=fposmod(i*.61+.52*t,1.)
			var r=.18+.04*sin(i+t)
			var angle=t+i*2.4
			var p=carrier.position+Vector3(cos(angle)*r,.33*f-.056,r*sin(angle))
			_spark(p,.037+.014*cos(i),Color("ffd680"),.72*sin(PI*f),angle)
		var origin=rider.transform*(rider.broom.transform*Vector3(0,.087,1.17) if idx else Vector3(-.11,-.32,.11))
		for i in 40:
			var f=fposmod(i*.618+t*.24,1.)
			var o=sin(PI*f)
			var angle=i*2.3+t*.67
			var p=origin+Vector3(2.63*f,.18*sin(4.3*f+t*.69)*o-.28*f+.23*o*cos(angle),-2.86*f+.15*sin(angle))
			if i%7==0: _spark(p,.119 if idx else .058,tint,.91*o,angle,true)
			_spark(p,.041+.027*sin(angle),tint,.8*o,angle)
	particles.visible_instance_count=count
