extends Node3D
## A core's four satellites sit on their own terraces. Keep their graphics
## separate from the short-lived contact so the base survives a cascade.
const Paint=preload("res://ground/posts/lacquer.gdshader")
const Heads={
	"AA":preload("res://ground/posts/aa.res"),
	"FLAK":preload("res://ground/posts/flak.res"),
	"SAM":preload("res://ground/posts/sam.res"),
}
const Tints={"AA":Color("61dcff"),"FLAK":Color("ff8530"),"SAM":Color("ea78ff")}

class Post:
	var contact
	var holder:Node3D
	var base:MeshInstance3D
	var shaft:MeshInstance3D
	var head:MeshInstance3D
	var remains:MeshInstance3D
	var tint:Color
	var offset:Vector3
	var spin:=.0
	var hp:=.0
	var hit:=.0
	var age:=-1.
	var index:=0

var stations:Array[Post]=[]
var halos:MultiMesh
var chips:MultiMesh
var moonlight:=.0
var lit:=0
var fragments:=0

func _piece(parent:Node3D,shape:Mesh)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=shape
	var lacquer:=ShaderMaterial.new()
	lacquer.shader=Paint
	lacquer.set_shader_parameter("moonlight",moonlight)
	part.material_override=lacquer
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _batch(count:int,shape:Mesh,shader:Shader)->MultiMesh:
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_custom_data=true
	m.mesh=shape
	m.instance_count=count
	m.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	var paint:=ShaderMaterial.new()
	paint.shader=shader
	node.multimesh=m
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=180.
	add_child(node)
	return m

func setup(g):
	moonlight=float(g.host.night)
	for u in g.enemies:
		if not u.owner_ or u.owner_.kind!="CORE" or not Heads.has(u.kind):continue
		var s:=Post.new()
		s.contact=u
		s.hp=u.hp
		s.index=stations.size()
		s.spin=g.time
		s.holder=Node3D.new()
		s.holder.position=g.aim(u)-Vector3.UP*110.
		s.holder.rotation.y=.21*sin(s.index*7.3)
		add_child(s.holder)
		s.base=_piece(s.holder,preload("res://ground/posts/base.res"))
		s.shaft=_piece(s.holder,preload("res://ground/posts/shaft.res"))
		s.shaft.position.y=4.
		s.shaft.scale.y=.81
		s.remains=_piece(s.holder,preload("res://ground/posts/ruin.res"))
		s.remains.hide()
		s.head=_piece(s.holder,Heads[u.kind])
		s.tint=Tints[u.kind].srgb_to_linear()
		s.offset=Vector3.UP*18. if u.kind=="SAM" else Vector3.BACK*20.
		stations.append(s)
		u.body.hide()
	halos=_batch(stations.size(),QuadMesh.new(),preload("res://ground/posts/flare.gdshader"))
	chips=_batch(stations.size()*12,preload("res://ground/posts/chip.res"),preload("res://ground/posts/chip.gdshader"))
	advance(g,.0)

func _flare(p:Vector3,w:float,tint:Color,k:float):
	if k<=.001:return
	halos.set_instance_transform(lit,Transform3D(Basis.from_scale(Vector3.ONE*w),p))
	halos.set_instance_custom_data(lit,Color(tint,k))
	lit+=1

func _spin(s:Post,t:float,dt:float):
	var u=s.contact
	var power:=float(not u.offline)
	var flash:float=power*u.flash
	s.hit=1. if u.hp<s.hp else maxf(.0,s.hit-5.5*dt)
	s.hp=u.hp
	if not u.offline:s.spin=t
	var phase:=s.index*1.7+s.spin
	var h:=s.head
	h.position.y=110.+2.*sin(phase*2.2)-5.*flash-7.*(1.-power)
	if u.kind=="SAM":h.rotation.y=phase*1.1
	else:
		h.rotation=Vector3(-.72+.14*sin(phase)+.16*flash,.65*sin(phase*.63),phase*(2.3 if u.kind=="AA" else .21))
	h.material_override.set_shader_parameter("hit",s.hit)
	h.material_override.set_shader_parameter("intensity",.023+power*(.94+.14*sin(phase*5.))+flash*2.+s.hit)
	_flare(s.holder.transform*(h.transform*s.offset),120.+140.*flash+84.*s.hit,s.tint,.49*power+.6*flash+s.hit)

func _breakup(s:Post,t:float,dt:float):
	if s.age<.0:
		s.age=.0
		s.shaft.hide()
		s.head.hide()
		s.remains.show()
	else:s.age+=dt
	var age:=s.age
	if age-dt<=1.02:
		var cut:=smoothstep(.03,.16,age)-.28*smoothstep(.16,.21,age)*(1.-smoothstep(.21,.31,age))
		var smoke:=smoothstep(.06,1.02,age)
		s.base.material_override.set_shader_parameter("light_mix",Vector3.ONE*(1.-.994*cut))
		s.base.material_override.set_shader_parameter("gain",Vector3.ONE-Vector3(.52,.58,.53)*smoke)
		s.remains.material_override.set_shader_parameter("gain",Vector3.ONE*(1.-.63*smoke))
	if age-dt<=18.:
		s.remains.material_override.set_shader_parameter("light_mix",Vector3.ONE-Vector3(.77,.94,.95)*smoothstep(1.,18.,age))
	var center:=s.holder.position
	var flicker:=(.64+.16*sin(9.*t+s.index))*(1.-.88*smoothstep(1.,13.,age))
	_flare(center+Vector3.UP*36.,97.+180.*(1.-smoothstep(.0,.49,age)),Color("ff5714").srgb_to_linear(),flicker)
	if age>=1.73:return
	# Shared debris batch; all trajectories are evaluated at the same clock
	# as the remains so they freeze during the summit close-up.
	var fade:=1.-smoothstep(.69,1.73,age)
	for j in 12:
		var a:=2.4*j+s.index
		var y:=110.+age*(77.+40.*cos(4.*a)-110.*age)
		if y<8.:continue
		var radius:=age*(65.+38.*sin(a*13.))
		var p:=center+Vector3(radius*cos(a),y,radius*sin(a))
		var b:=Basis.from_euler(Vector3(a+age*4.,a*2.,age*7.),EULER_ORDER_XYZ)
		b=b*Basis.from_scale(Vector3(3.,9.+5.*sin(a),4.)*fade)
		var tint:=Color("352839").srgb_to_linear() if j%3==1 else (s.tint if j%3 else Color("ff7224").srgb_to_linear())*3.
		chips.set_instance_transform(fragments,Transform3D(b,p))
		chips.set_instance_custom_data(fragments,tint)
		fragments+=1

func advance(g,dt:float):
	lit=0
	fragments=0
	for s in stations:
		if s.contact.alive:_spin(s,g.time,dt)
		else:_breakup(s,g.time,dt)
	halos.visible_instance_count=lit
	chips.visible_instance_count=fragments
