extends MeshInstance3D
## The close camera needs a narrower roll-sensitive ribbon than the six
## second trails on distant aircraft. Keep each sample in its own wing frame.
const Aircraft=preload("res://aircraft.gd")
const LIFE:=1.03
class Shed:
	var t:float
	var pos:Vector3
	var point:Vector3
	var axis:Vector3
	var lift:Vector3
	var width:float
	var amount:float

var tape:=[[],[]]
var material:=ShaderMaterial.new()
var shape:=ArrayMesh.new()
var data:=[]
var positions:=PackedVector3Array()
var tangents:=PackedVector3Array()
var flow:=PackedVector2Array()
var power:=PackedVector2Array()
var indices:=PackedInt32Array()
var amount:=0.
var wetness:=0.
var density:=0.
var sheet:=MeshInstance3D.new()
var collar:=MeshInstance3D.new()
var wing:=ShaderMaterial.new()
var vapour:=ShaderMaterial.new()
const GLASS=preload("res://cockpit/glass_weather.gd")
const ROOTS:=[Vector4(1.39,.79,-3.08,2.42),Vector4(1.04,.48,-3.35,1.39),Vector4(1.73,.48,-2.88,1.14),Vector4(.89,.23,-2.76,1.57)]
var now:=-1.
var scud:=preload("res://vfx/scud.gd").new()
var illumination:=Vector3.ONE
var _chapter:=-1
var _weather_clock:=-1.

func _init():
	mesh=shape
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader=preload("res://air/vortices.gdshader")
	material.render_priority=5
	material_override=material
	extra_cull_margin=5.
	data.resize(Mesh.ARRAY_MAX)

func setup(g):
	g.fx.add_child(scud)
	scud.setup(g)
	# Siblings keep the close volume independent of the ribbon's culling.
	var box:=BoxMesh.new()
	box.size=Vector3.ONE*2.
	sheet.mesh=box
	sheet.custom_aabb=AABB(Vector3(-12.,-4.,-7.),Vector3(24.,8.,23.))
	sheet.material_override=wing
	wing.shader=preload("res://air/wing_mist.gdshader")
	wing.render_priority=5
	wing.set_shader_parameter("player_wings",true)
	wing.set_shader_parameter("leading",ROOTS[g.host.plane])
	wing.set_shader_parameter("volume",g.sky._cloud.get_shader_parameter("volume"))
	var noise=g.sky._cloud.get_shader_parameter("detail")
	wing.set_shader_parameter("noiseMap",noise)
	var screen:=QuadMesh.new()
	screen.size=Vector2.ONE*2.
	collar.mesh=screen
	collar.extra_cull_margin=30000.
	collar.material_override=vapour
	vapour.shader=preload("res://air/collar.gdshader")
	vapour.render_priority=12
	vapour.set_shader_parameter("inverse_size",20./g.pass_cam.LENGTH[g.host.plane])
	vapour.set_shader_parameter("wind",noise)
	vapour.set_shader_parameter("veilsun",g.sky.SUN.normalized())
	for node in [sheet,collar]:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.fx.add_child(node)
		node.hide()

# Sample the same cloud and simulation clock for both wings, the linked
# aircraft and the passing wisps. A pause must not integrate more moisture.
static func sunlight(weather:Vector4,night:bool,field:Color,flash:float)->Vector3:
	var red:=weather.y
	var cover:=weather.z
	var gold:=weather.w
	var light:=Vector3(.29+.21*red,.46-.11*red,.86) if night else Vector3(1.17+.51*red-.56*cover+.39*gold,1.27-.34*red-.46*cover+.04*gold,1.47-.31*red-.24*cover-.52*gold)
	return light*(.54+.26*field.g+.2*field.b+.42*flash)

func weather(g,field:Color):
	var sky=g.sky
	var clock:float=sky.lane.time if sky.lane.eye else sky._wind
	var elapsed:=clock-_weather_clock
	if _chapter!=g.phase or _weather_clock<0. or elapsed<0. or elapsed>.25:
		wetness=0.
	else:
		var water:=smoothstep(.27,.65,field.r)
		wetness=lerpf(wetness,water,1.-exp(-elapsed*(4.4 if water>wetness else .87)))
	_chapter=g.phase
	_weather_clock=clock
	density=field.r
	illumination=sunlight(sky._weather,g.host.night,field,sky.lane.flash)
	if g.vapour.visible:
		g.vapour.film.set_shader_parameter("mistLight",illumination)
		g.vapour.mist.set_shader_parameter("mistLight",illumination)
	scud.advance(g,field)

func mist(g,dt:float)->float:
	var air=g.airload
	var wet:=clampf(.75*wetness+.73*density,0.,1.)
	amount=air.vapour(dt,g.speed,g.control.high,wet)
	var clear:bool=g.pass_cam.active or g.seat.blend<=.58
	sheet.visible=clear and amount>.028
	if sheet.visible:
		sheet.transform=g.hero.transform
		wing.set_shader_parameter("quality",float(g.host.quality))
		wing.set_shader_parameter("wingtip",Aircraft.wingtip(g.hero,1))
		wing.set_shader_parameter("strain",Vector4(amount,air.pull,air.roll,air.drift))
		wing.set_shader_parameter("mistLight",illumination)
	collar.visible=clear and air.pulse>.004 and not g.return_t>0.
	if collar.visible:
		collar.transform=g.hero.transform
		vapour.set_shader_parameter("veilPulse",Vector4(air.pulse,clampf(air.age/.72,0.,1.),density,[9.,13.,19.,26.][clampi(g.host.quality,0,3)]))
		vapour.set_shader_parameter("veilLit",illumination)
	return wet

func reset():
	wetness=0.
	density=0.
	_chapter=-1
	_weather_clock=-1.
	scud.reset()
	_release()

func _release():
	sheet.hide()
	collar.hide()
	tape[0].clear()
	tape[1].clear()
	amount=0.
	hide()

func render_trail(j:int,g,curl:float):
	var history:Array=tape[j]
	var side:=2*j-1
	var jet:Node3D=g.hero
	var point:Vector3=jet.transform*Aircraft.wingtip(jet,side)
	if history and (now<history[0].t or now-history[0].t>.24 or point.distance_squared_to(history[0].point)>21025.):history.clear()
	while history and now-history.back().t>=LIFE:history.pop_back()
	var live:=Shed.new()
	live.t=now
	live.width=.081+.216*curl
	live.amount=.24+.56*curl
	var add:bool=not history or now-history[0].t>=1./63.
	if not add:
		# Above the sampling frequency only the endpoint moves. Preserve
		# the width and opacity of the last distinct wing sample.
		live.width=history[0].width
		live.amount=history[0].amount
	live.point=point
	live.axis=side*jet.basis.x
	live.lift=jet.basis.y
	live.pos=point
	for item:Shed in history:
		var t:=now-item.t
		var bend:=(.11+.39*t)*item.amount*smoothstep(0.,.14,t)
		var phase:=19.*item.t+7.*t+side*.83+.62*sin(item.t*11.2)
		item.pos=item.point+item.axis*(bend*cos(phase)-t*.95)+item.lift*(bend*sin(phase)-t*(.65*item.amount+t*1.8))
	var start:=positions.size()
	for k in history.size():
		var a:Shed=history[k-1] if k else live
		var b:Shed=history[k]
		var prev:Shed=history[k-2] if k>1 else live
		var post:Shed=history[k+1] if k+1<history.size() else b
		var span:=a.t-b.t
		var slices:=3 if span>.022 else 2
		var tail:=(b.pos-prev.pos)*(span/maxf(.0001,prev.t-b.t))
		var next:=(post.pos-a.pos)*(span/maxf(.0001,a.t-post.t))
		var delta:=b.pos-a.pos
		for segment in slices+int(k==history.size()-1):
			var f:=float(segment)/slices
			var p:=a.pos+delta*smoothstep(0.,1.,f)+tail*f*(1.-f)*(1.-f)-next*f*f*(1.-f)
			var axis:=(delta*(6.*f*(1.-f))+tail*(1.+f*(3.*f-4.))+next*(f*(3.*f-2.))).normalized()
			var age:=clampf((now-a.t+span*f)/LIFE,0.,1.)
			var strength:=lerpf(a.amount,b.amount,f)*pow(1.-age,1.23)
			var w:=lerpf(a.width,b.width,f)*(.75+3.4*age+.93*smoothstep(0.,.14,age))+.61*age*age
			var i:=positions.size()
			for sign_ in [-1,1]:
				positions.append(p)
				tangents.append(axis)
				flow.append(Vector2(w*sign_,age))
				power.append(Vector2(strength,side))
			if i>start:indices.append_array(PackedInt32Array([i-2,i-1,i,i,i-1,i+1]))
	if add:history.push_front(live)

func advance(g,dt:float):
	if g.cut or g.down:
		reset()
		return
	weather(g,GLASS.field_at(g.sky,g.pos))
	if g.human or g.duo.recall:
		_release()
		return
	if dt<=0. or now==g.duo.simulation_time:return
	now=g.duo.simulation_time
	positions.clear()
	tangents.clear()
	flow.clear()
	power.clear()
	indices.clear()
	var wet:=mist(g,dt)
	var intensity:=clampf(amount+float(g.boost)*.34+wet*.21,0.,1.)
	var twist:=0.
	if tape[1]:
		var last:Shed=tape[1][0]
		var step:=now-last.t
		if step>.0001 and step<.24 and last.point.distance_squared_to(g.hero.transform*Aircraft.wingtip(g.hero,1))<21025.:twist=clampf(-last.axis.dot(g.hero.basis.y)/(step*3.2),-1.,1.)
	render_trail(0,g,intensity*(1.+.21*twist))
	render_trail(1,g,intensity*(1.-.21*twist))
	visible=not indices.is_empty()
	if not visible:return
	material.set_shader_parameter("clock",now)
	material.set_shader_parameter("illumination",illumination)
	shape.clear_surfaces()
	data[Mesh.ARRAY_VERTEX]=positions
	data[Mesh.ARRAY_NORMAL]=tangents
	data[Mesh.ARRAY_TEX_UV]=flow
	data[Mesh.ARRAY_TEX_UV2]=power
	data[Mesh.ARRAY_INDEX]=indices
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
