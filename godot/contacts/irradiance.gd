extends RefCounted
## FormationAir. The scene lights follow the lead, so correct for the
## difference at this aircraft before adding mist along the sightline.
## x = direct diffuse/specular multiplier, y = indirect multiplier,
## z = final blend toward the sun-tinted fog colour, in linear light.
const Field=preload("res://finish/pilot.gd")
const NEUTRAL:=Vector3(1.,1.,0.)

# The CPU copy of the same volume stores density, sun and sky in RGB.
# Sample with wrapping in XZ and a clamped height. No GPU readback.
static func _tap(sky,p:Vector3,offset:Vector2,lift:float,turn:float)->Color:
	var lane=sky.lane
	var uv:=Vector2(p.x,p.z)
	var h:=(p.y-lift-720.)/5700.
	var air:=Field.CLEAR
	if h>=0. and h<1.:
		air=Field._sample(Field.FRONT,(uv+offset).rotated(turn),h) if lane.eye else Field._sample(Field.DECK,uv+offset,h)
		var opening:=0. if lane.eye else smoothstep(720.,1500.,-lift)*(1.-smoothstep(460.,1580.,p.y))
		if sky._area==6:opening=maxf(opening,1.-smoothstep(2340.,3410.,p.y))
		air.r=maxf(0.,air.r-.86*opening)
		air.g=lerpf(air.g,.82,opening)
		air.b=lerpf(air.b,1.,opening)
	var params:Vector4=lane.params
	if params.x<=0. or params.y<=0.:return air
	var a:Vector4=lane.axis
	var d:=uv-Vector2(a.x,a.y)
	var axis:=Vector2(a.z,a.w)
	if params.w>1.5:
		var ellipse:=Vector2(d.dot(axis),d.cross(axis)*params.z)/params.y
		var clear:=params.x*(1.-smoothstep(.20,1.37,ellipse.length_squared()))
		air.r=maxf(0.,air.r-.73*clear)
		air.g+=maxf(0.,.87-air.g)*clear
		air.b=lerpf(air.b,1.,clear)
	else:
		var edge:=(d.length() if params.w>.5 else absf(d.dot(axis)))-params.y
		var inside:=params.x*(1.-smoothstep(-550.,510.,edge))
		var bank:=params.x*params.z*smoothstep(-430.,695.,edge)*(1.-smoothstep(1260.,3820.,edge))*smoothstep(.022,.19,air.r)
		air.r=clampf(air.r+bank-.85*inside,0.,1.)
		air.g=clampf(lerpf(air.g,.91,inside)-.51*bank,0.,1.)
		air.b=clampf(lerpf(air.b,1.,inside)-.35*bank,0.,1.)
	return air

static func sample(g,p:Vector3)->Vector3:
	if not g or not g.sky or not g.cam or g.cut=="takeoff":return NEUTRAL
	var origin:Vector3=g.cam.global_position if g.cam.is_inside_tree() else g.cam.position
	var d:=origin.distance_to(p)
	if d<=43.:return NEUTRAL
	var sky=g.sky
	var material:ShaderMaterial=sky._cloud
	if not material:return NEUTRAL
	var lift=material.get_shader_parameter("lift")
	var deck=material.get_shader_parameter("deck")
	if lift==null or deck==null:return NEUTRAL
	var offset:Vector2=-sky._center if sky.lane.eye else deck+Vector2(9.,2.)*sky._wind
	var turn:float=sky.lane.time*.0096
	var lead:=_tap(sky,g.pos,offset,lift,turn)
	var target:=_tap(sky,p,offset,lift,turn)
	var day:float=0. if g.host.night else 1.-.73*sky._weather.z
	var amount:=smoothstep(43.,268.,d)*(.42+.58*day)
	var delta:=target.g-lead.g
	var key:=1.+amount*clampf(.86*delta/(.45+.55*lead.g),-.57,.94)
	var fill:=1.+amount*(.29*(target.b-lead.b)+.14*delta)
	if d<=95.:return Vector3(key,fill,0.)
	# Fixed fractions of the ray prevent popping through a distance threshold.
	var steps:=3 if g.host.quality>0 else 1
	var cloud:=.5*smoothstep(.15,.55,target.r)
	for j in range(1,steps+1):
		var mid:=origin.lerp(p,float(j)/(steps+1))
		cloud+=smoothstep(.15,.55,_tap(sky,mid,offset,lift,turn).r)
	var mist:=1.-exp(-d*(.000108+.0031*cloud/(steps+.5)))
	var haze:=mist*smoothstep(95.,509.,d)*(.39+.48*day)*(1.-.37*smoothstep(.17,.52,lead.r))
	return Vector3(key,fill,minf(.64,haze))
