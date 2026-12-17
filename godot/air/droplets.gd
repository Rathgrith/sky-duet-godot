extends MultiMeshInstance3D
## Two world-anchored spray fields. The rider has a shorter shutter, a smaller
## repeat distance and an opening around both the rider and the selected contact.
const Field=preload("res://cockpit/glass_weather.gd")
var shader:=ShaderMaterial.new()
var amount:=0.
var _seed:=0
var _jet:MultiMesh
var _rider:MultiMesh

func _random()->float:
	_seed=(_seed+0x6d2b79f5)&0xffffffff
	var t:=((_seed^(_seed>>15))*(1|_seed))&0xffffffff
	t=((t+((t^(t>>7))*(61|t)))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func _field(count:int,initial:int)->MultiMesh:
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	var card:=QuadMesh.new()
	card.size=Vector2.ONE*2.
	mesh.mesh=card
	mesh.instance_count=count
	_seed=initial
	for i in count:
		mesh.set_instance_transform(i,Transform3D.IDENTITY)
		mesh.set_instance_custom_data(i,Color(_random(),_random(),_random(),_random()))
	return mesh

func _init():
	visible=false
	# Offsets are reconstructed in the shader, relative to the current camera.
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(Vector3.ONE*(-40000),Vector3.ONE*80000)
	shader.shader=preload("res://air/droplets.gdshader")
	shader.render_priority=6
	material_override=shader

func advance(g):
	hide()
	amount=0.
	if not g.host.hud_shake or g.host.quality<1 or g.down or g.cut or g.pass_cam.active or g.detach>0. or g.return_t>0.:return
	var glide:bool=g.human
	if glide and (g.lock_cam or g.tracker.look>.03):return
	var vel:Vector3=g.velocity
	var wet:float=g.vortices.wetness
	var cloud:float=g.vortices.density
	var mist:=Vector3(1.21,1.55,1.9)*(.47 if g.host.night else 1.)
	var wake:=0.
	var wind:=Vector3.ZERO
	if glide:
		var air:=Field.field_at(g.sky,g.pos) if DisplayServer.get_name()!="headless" else Color(0,1,1)
		cloud=air.r
		wet=smoothstep(.27,.65,cloud)
		var skim:float=1.-smoothstep(2.,28.,g.pos.y-g.sky.water_level) if g.sky.terrain_height(g.pos.x,g.pos.z)<=g.sky.water_level else 0.
		wake=g.rider.wind.air
		wind=g.rider.wind.flow
		amount=clampf(smoothstep(27.,98.,vel.length())*(.37+.47*clampf(cloud+.44*wet,0.,1.)+.28*skim)+.27*smoothstep(110.,275.,vel.length())+.79*wake,0.,1.)
		vel=vel.limit_length(162.)
		mist=Vector3(1.07+.26*air.g,1.48,1.93)*(.42 if g.host.night else 1.)
		var view:Transform3D=g.cam.transform.affine_inverse()
		var body:Vector3=view*g.pos
		var z:=1./maxf(.1,-body.z)
		shader.set_shader_parameter("focus",Vector3(body.x*z,body.y*z,z))
		var lock:=Vector2(8.,8.)
		if g.target and g.target.alive:
			var p:Vector3=view*g.target.pos
			if p.z<-.1:lock=Vector2(p.x,p.y)/-p.z
		shader.set_shader_parameter("target",lock)
	else:
		var charge=g.airload
		var driven:float=smoothstep(.56,1.23,charge.mach)*(.53+.47*g.control.throttle)
		var water:=clampf(.72*wet+.81*cloud,0.,1.)
		amount=clampf(driven*.78+water*.69+charge.pulse*.64+absf(charge.pull)*.43+g.control.high*.26,0.,1.)
	if amount<=.035:return
	if glide and not _rider:_rider=_field(1420,5031)
	if not glide and not _jet:_jet=_field(1440,1545)
	var field:=_rider if glide else _jet
	if multimesh!=field:multimesh=field
	field.visible_instance_count=820 if g.host.quality==1 else field.instance_count
	shader.set_shader_parameter("velocity",vel)
	shader.set_shader_parameter("glide",glide)
	shader.set_shader_parameter("mist",mist)
	shader.set_shader_parameter("clock",g.sky._wind)
	shader.set_shader_parameter("amount",amount)
	shader.set_shader_parameter("flow",wind)
	shader.set_shader_parameter("wake",wake)
	shader.set_shader_parameter("sun",g.sky.SUN.normalized())
	show()
