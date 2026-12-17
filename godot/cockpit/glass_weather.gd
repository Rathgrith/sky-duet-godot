extends RefCounted
## Film and ice are attached to the aircraft. Camera pose changes only
## which part of the curved canopy is visible, never the flow velocity.
const Field = preload("res://finish/pilot.gd")
const RIME = preload("res://cockpit/rime.res")
var _ice:ImageTexture
var _detail:Texture3D
var _time := -1.
var _chapter := -1
var density := 0.
var sun := 1.
var wet := 0.
var frost := 0.
var flow := 0.
var side := 0.
var rise := 0.
var rain := 0.
var flash := 0.

# Same air mass as clouds.gdshader. The low-frequency bytes are in RAM,
# so neither weather nor changing the camera needs a GPU readback.
static func field_at(sky, pos:Vector3) -> Color:
	var cloud:ShaderMaterial=sky._cloud
	var lane=sky.lane
	var lift:float=cloud.get_shader_parameter("lift")
	var h:float=(pos.y-lift-720.)/5700.
	if h<0. or h>=1.:return Field.CLEAR
	var wind:float=cloud.get_shader_parameter("wind")
	var at:=Vector2(pos.x,pos.z)
	var result:Color
	if lane.eye:
		var center:Vector2=cloud.get_shader_parameter("center")
		var spin:float=cloud.get_shader_parameter("spin")
		result=Field._sample(Field.FRONT,(at-center).rotated(spin),h)
	else:
		var deck:Vector2=cloud.get_shader_parameter("deck")
		result=Field._sample(Field.DECK,at+deck+Vector2(9.,2.)*wind,h)
	# The runway and the valley are carved out of the same volume.
	var opening:=0. if lane.eye else smoothstep(720.,1500.,-lift)*(1.-smoothstep(460.,1580.,pos.y))
	if sky._area==6:opening=maxf(opening,1.-smoothstep(2340.,3410.,pos.y))
	if sky._area==5:opening=maxf(opening,.61*(1.-smoothstep(2450.,3340.,pos.y)))
	result.r=maxf(.0,result.r-.86*opening)
	result.g=lerpf(result.g,.82,opening)
	var shape:Vector4=lane.params
	if shape.x>0. and shape.y>0.:
		var a:Vector4=lane.axis
		var d:=at-Vector2(a.x,a.y)
		var axis:=Vector2(a.z,a.w)
		if shape.w>1.5:
			var q:=Vector2(d.dot(axis),d.cross(axis)*shape.z)/shape.y
			var cleared:=shape.x*(1.-smoothstep(.20,1.37,q.length_squared()))
			result.r-=.73*cleared
			result.g+=maxf(0.,.87-result.g)*cleared
		else:
			var edge:float=(d.length() if shape.w>.5 else absf(d.dot(axis)))-shape.y
			var clear:float=shape.x*(1.-smoothstep(-550.,510.,edge))
			var rim:float=shape.x*shape.z*smoothstep(-430.,695.,edge)*(1.-smoothstep(1260.,3820.,edge))*smoothstep(.022,.19,result.r)
			result.r+=rim-.85*clear
			result.g=clampf(lerpf(result.g,.91,clear)-.51*rim,0.,1.)
	result.r=clampf(result.r,0.,1.)
	return result

func advance(g):
	var now:float=g.time
	var elapsed:float=now-_time
	_time=now
	var chapter:int=g.sky.lane._chapter
	var enabled:bool=g.host.quality>0 and g.host.hud_shake and not g.human
	if not enabled or chapter!=_chapter or elapsed<0. or elapsed>.7:
		_chapter=chapter
		frost=0.
		wet=0.
		rain=0.
		flash=0.
		side=0.
		rise=0.
		flow=0.
		density=0.
		sun=1.
		elapsed=0.
	if not enabled:return
	rain=g.sky.lane.rainfall
	flash=g.sky.lane.flash
	if elapsed<=0.:return
	var dt:=minf(.24,elapsed)
	var field:=field_at(g.sky,g.pos)
	density=field.r
	sun=field.g
	var speed:float=g.velocity.length()
	var airspeed:=clampf(speed/202.,.25,2.)
	var local:Vector3=g.hero.basis.orthonormalized().inverse()*g.velocity/maxf(60.,speed)
	var gravity:=.034/(airspeed*airspeed+.31)
	flow+=dt*(.22+.78*airspeed)
	side=lerpf(side,clampf(.22*local.x+gravity*sin(g.bank),-.084,.084),1.-exp(-4.4*dt))
	rise=lerpf(rise,clampf(.19*local.y+gravity*cos(g.bank),-.083,.083),1.-exp(-5.7*dt))
	# Simultaneous deposition and defrosting, integrated over this step.
	var cold:=smoothstep(2170.,3530.,g.pos.y)
	var dense:=smoothstep(.26,.67,density)
	var growth:=dense*cold*(.81+.19*airspeed)
	var thaw:=(.36+.59*sun+.62*(1.-cold)+.18*airspeed)*(1.-dense*cold)
	var rate:=growth+thaw
	frost=lerpf(frost,growth/rate,1.-exp(-rate*dt))
	var water:=smoothstep(.27,.65,density)
	wet=lerpf(wet,water,1.-exp(-dt*(4.4 if water>wet else .87))) if elapsed<=.25 else 0.

func project(g,mat:ShaderMaterial):
	advance(g)
	if frost>.004:
		if not _ice:
			_ice=ImageTexture.create_from_image(RIME)
			mat.set_shader_parameter("rime",_ice)
		if not _detail:
			_detail=g.sky._cloud.get_shader_parameter("detail")
			mat.set_shader_parameter("wind",_detail)
	mat.set_shader_parameter("glassFlow",Vector4(flow,side,rise,frost))
	mat.set_shader_parameter("rainState",Vector4(rain,flash,wet,g.host.quality))
