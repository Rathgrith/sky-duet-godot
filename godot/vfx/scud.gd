extends MultiMeshInstance3D
## Mid-sized cloud wisps between the distant volume and the short
## droplet streaks. Their immutable seeds are shared by every camera.
const COUNT:=528
const BALANCED:=336
var paint:=ShaderMaterial.new()
var amount:=0.
var _host
var _seed:=42176

func _random()->float:
	_seed=(_seed+0x6d2b79f5)&0xffffffff
	var t:=((_seed^(_seed>>15))*(1|_seed))&0xffffffff
	t=((t+((t^(t>>7))*(61|t)))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func _init():
	hide()
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(Vector3.ONE*(-65000.),Vector3.ONE*130000.)
	ignore_occlusion_culling=true
	paint.shader=preload("res://vfx/scud.gdshader")
	paint.render_priority=2
	material_override=paint

func seeds()->PackedFloat32Array:
	_seed=42176
	var data:=PackedFloat32Array()
	data.resize(COUNT*16)
	for i in range(0,data.size(),16):
		data[i]=1.
		data[i+5]=1.
		data[i+10]=1.
		for j in 4:data[i+12+j]=_random()*(1. if j==3 else 216.)
	return data

func setup(g):
	_host=g.host
	paint.set_shader_parameter("wind",g.sky._cloud.get_shader_parameter("detail"))
	paint.set_shader_parameter("light_dir",g.sky.SUN.normalized())
	var card:=QuadMesh.new()
	card.size=Vector2.ONE*2.
	var field:=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	field.mesh=card
	field.instance_count=COUNT
	field.buffer=seeds()
	multimesh=field

func _process(_dt:float):
	# The simulation stops when an orbit or photo is opened. Never leave
	# a near-lens patch frozen on top of an independently moving camera.
	if visible and _host.page not in ["play","lesson"]:hide()

func reset():
	amount=0.
	hide()

func advance(g,air:Color):
	reset()
	if not _host.hud_shake or not _host.quality or g.down or g.cut or g.pass_cam.active:return
	var speed:float=g.velocity.length()
	var water:=smoothstep(.12,.56,air.r)
	var flow:=smoothstep(15.,107.,speed)
	if water<=0. or flow<=0.:return
	amount=water*flow*(.53+.16*smoothstep(96.,311.,speed))*(1.-.17*g.seat.blend)
	var sky=g.sky
	var weather:Vector4=sky._weather
	var r:=weather.y
	var k:=weather.z
	var gold:=weather.w
	var shade:Vector3
	var silver:Vector3
	if _host.night:
		shade=Vector3(.015+.04*r,.032,.087)
		silver=Vector3(.19+.11*r,.34,.72)*(.59+.32*air.b)
	else:
		shade=Vector3(.092+.11*r-.043*k+.19*gold,.17-.076*r-.067*k,.36-.11*r-.13*k-.16*gold)*(.8+air.g*.97+.52*air.b)
		silver=Vector3(.84+.37*r-.46*k+.65*gold,1.08-.46*r-.56*k-.12*gold,1.47-.53*r-.55*k-.92*gold)*(.43+.68*air.g+.33*air.b)
	multimesh.visible_instance_count=BALANCED if _host.quality==1 else COUNT
	paint.set_shader_parameter("shade",shade)
	paint.set_shader_parameter("silver",silver)
	paint.set_shader_parameter("amount",amount)
	paint.set_shader_parameter("age",sky.lane.time if sky.lane.eye else sky._wind)
	show()
