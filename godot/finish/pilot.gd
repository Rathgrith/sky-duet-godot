extends RefCounted
const DECK := preload("res://scenery/cumulus.res")
const FRONT := preload("res://scenery/eyewall.res")
const GROUND := Vector3(.2462,.33245,.49693)
const CLEAR := Color(0.,1.,1.)
var seal:=preload("res://finish/seal_light.gd").new()
var viewing:=false

func hold(enabled:bool):
	viewing=enabled

# Match the 3D sky texture using the same CPU image already loaded by World.
# Red stores density, green the sun transmittance and blue the sky visibility.
static func _sample(volume: Image, at: Vector2, height: float) -> Color:
	var w := volume.get_width()
	var layers := floori(float(volume.get_height()) / w)
	var xz := (at/26000.+Vector2(.5,.5))*w-Vector2(.5,.5)
	var h := clampf(height*layers-.5,0.,layers-1.)
	var x := posmod(floori(xz.x),w)
	var z := posmod(floori(xz.y),w)
	var dx := xz.x-floorf(xz.x)
	var dz := xz.y-floorf(xz.y)
	var x2 := (x+1)%w
	var color := Color()
	for i in 2:
		var start := w*mini(floori(h)+i,layers-1)
		var k := start+z
		var k2 := start+(z+1)%w
		var a := volume.get_pixel(x,k).lerp(volume.get_pixel(x2,k),dx)
		var b := volume.get_pixel(x,k2).lerp(volume.get_pixel(x2,k2),dx)
		color = color.lerp(a.lerp(b,dz),1. if i == 0 else h-floorf(h))
	return color

static func _visibility(pos: Vector3, cloud: ShaderMaterial, cover: float) -> Color:
	if not cloud:
		return CLEAR
	var lift: float = cloud.get_shader_parameter("lift")
	var h := (pos.y-lift-720.)/5700.
	if h < 0. or h >= 1.:
		return CLEAR
	var wind: float = cloud.get_shader_parameter("wind")
	var deck: Vector2 = cloud.get_shader_parameter("deck")
	var at := Vector2(pos.x,pos.z)
	var light := CLEAR
	if cover < .999:
		light = _sample(DECK,at+deck+Vector2(9.,2.)*wind,h)
	if cover > .001:
		var center: Vector2 = cloud.get_shader_parameter("center")
		var eye:bool=cloud.get_shader_parameter("eye_active")
		var turn:float=cloud.get_shader_parameter("spin") if eye else .0046*wind
		light = light.lerp(_sample(FRONT,(at-center).rotated(turn),h),cover)
	var opening := (1.-cover)*smoothstep(720.,1500.,-lift)*(1.-smoothstep(460.,1580.,pos.y))
	if cloud.get_shader_parameter("ridge") or cloud.get_shader_parameter("area") == 6 and lift<.1:
		opening = maxf(opening,1.-smoothstep(2340.,3410.,pos.y))
	light.r = maxf(.0,light.r-.86*opening)
	light.g = lerpf(light.g,.82,opening)
	light.b = lerpf(light.b,1.,opening)
	# The cleared route through a bank exposes the pilot before they fully
	# emerge from the cloud texture. Mirror cloud_lane.gdshaderinc here.
	var p = cloud.get_shader_parameter("lane_params")
	if p is Vector4 and p.x > .0 and p.y > .0:
		var a: Vector4 = cloud.get_shader_parameter("lane_axis")
		var q := at-Vector2(a.x,a.y)
		var axis := Vector2(a.z,a.w)
		if p.w > 1.5:
			var ellipse: Vector2 = Vector2(q.dot(axis),q.cross(axis)*p.z)/p.y
			var cleared: float = p.x*(1.-smoothstep(.20,1.37,ellipse.length_squared()))
			light.g += maxf(.0,.87-light.g)*cleared
			light.b = lerpf(light.b,1.,cleared)
		else:
			var edge: float = (q.length() if p.w>.5 else absf(q.dot(axis)))-p.y
			var inside: float = p.x*(1.-smoothstep(-550.,510.,edge))
			var bank: float = p.x*p.z*smoothstep(-430.,695.,edge)*(1.-smoothstep(1260.,3820.,edge))*smoothstep(.022,.19,light.r)
			light.g = clampf(lerpf(light.g,.91,inside)-bank*.51,0.,1.)
			light.b = clampf(lerpf(light.b,1.,inside)-bank*.35,.0,1.)
	return light

func update(u, _dt:float, frame:Dictionary):
	if not u.body.visible:return
	var art:Sprite3D=u.body.get_node("FlightArt")
	var night:=float(frame.get("night",false))
	var fire:=clampf(float(frame.get("magic",.0))+.48*float(frame.get("fire",.0)),.0,1.)
	var paper:=Color.WHITE.lerp(Color(.77,.84,1.),night*.75 if not viewing else 0.)
	art.modulate=paper.lerp(Color(1.35,1.14,1.05),fire)
