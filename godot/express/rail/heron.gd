extends RefCounted
## Only the special livery, envelope, slipstream and three birds are added.
## The express, its path and its collision owner remain the valley's.
const Egret=preload("res://express/rail/egret.gd")
const Crest=preload("res://express/rail/crest.gdshader")
const PaintPass=preload("res://express/rail/porcelain.gdshader")
const Dome=preload("res://express/rail/canopy.gdshader")
const Wake=preload("res://express/rail/streaks.gdshader")

var coach:MeshInstance3D
var base:Material
var veil:Node3D
var paint:ShaderMaterial
var birds:ShaderMaterial
var shell:ShaderMaterial
var sparks:ShaderMaterial
var age:=.0
var impact:=.0
var hp:=3
var alert:=.0

func _attach(label_:String,mesh:ArrayMesh,code:Shader,extra:float)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=code
	var v:=MeshInstance3D.new()
	v.name=label_
	v.mesh=mesh
	v.material_override=m
	v.extra_cull_margin=extra
	v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.add_child(v)
	return m

func setup(g):
	clear(g)
	coach=g.sky._landmarks._train
	if not is_instance_valid(coach):return
	base=coach.material_override
	paint=ShaderMaterial.new()
	paint.shader=PaintPass
	paint.set_shader_parameter("night",float(g.host.night))
	coach.material_override=paint
	veil=Node3D.new()
	veil.name="WhiteHeron"
	coach.add_child(veil)
	var art:=Egret.new()
	birds=_attach("Egrets",art.birds(),Crest,211.)
	shell=_attach("Ward",art.canopy(),Dome,115.)
	sparks=_attach("Axles",art.streaks(),Wake,315.)
	impact=0.
	age=0.
	hp=3
	alert=0.
	_sync()

func clear(_g):
	if is_instance_valid(coach) and coach.material_override==paint:coach.material_override=base
	if is_instance_valid(veil):
		veil.hide()
		veil.queue_free()
	veil=null
	coach=null
	base=null
	paint=null
	birds=null
	shell=null
	sparks=null

func _sync():
	paint.set_shader_parameter("clock",age)
	paint.set_shader_parameter("hit",impact)
	for m in [birds,shell,sparks]:
		m.set_shader_parameter("clock",age)
		m.set_shader_parameter("hit",impact)
		m.set_shader_parameter("alarm",alert)
		m.set_shader_parameter("life",float(hp))

func advance(_g,dt:float,integrity:int,warning:bool):
	if not is_instance_valid(veil):return
	age+=dt
	impact=1. if integrity<hp else maxf(0.,impact-2.16*dt)
	hp=clampi(integrity,0,3)
	alert=move_toward(alert,(.64+.36*sin(age*8.)) if warning else .0,dt*6.)
	_sync()

func shot(g,t:float):
	if not is_instance_valid(coach):return
	t=clampf(t,.0,1.)
	g.sky._landmarks.sync_train((-1.+220.*t)/92.)
	age=t*3.6
	_sync()
	var p:=coach.global_position
	var aim:Vector3
	var roll:float
	if t<.52:
		var k:=t/.52
		g.cam.position=p+Vector3(280.+19.*k,13.+13.*k,15.-29.*smoothstep(.0,1.,k))
		aim=p+Vector3(231.-14.*k,12.55+.84*k,.0)
		roll=.079-.161*k
		g.cam.fov=39.-9.*k
	else:
		var k:=(t-.52)/.48
		g.cam.position=p+Vector3(130.-229.*k,36.+142.*k*k,-7.+17.*k)
		aim=p+Vector3(251.+64.*k,12.+16.*k,0.)
		roll=-.102+.192*k
		g.cam.fov=39.+9.*k
	g.cam.look_at(aim,Vector3.UP)
	g.cam.rotate_object_local(Vector3.BACK,roll)
