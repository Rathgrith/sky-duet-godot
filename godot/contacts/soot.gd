extends MultiMeshInstance3D
## ContactDamage. Deposit exactly one parcel per fixed simulation tick.
## The nozzle is a moving reference only. A camera change never deposits
## extra particles or drags a detached stream along with the aircraft.
const SHADER=preload("res://vfx/wing_soot.gdshader")
const Atmosphere=preload("res://cockpit/glass_weather.gd")
const LIMIT:=18
const STEP:=.04
const LIFE:=1.84
const SIZE:=47
const RELEASE:=1.14
const STRIDE:=16
const EPS:=.00000001
const SPIN:=.0096
const HOT:=Color(1.,.11697,.01298)
const FLARE:=Color(1.,.22323,.01764)
const SPARK:=Color(1.,.30054,.04817)
const GLOW:=Color(1.,.53948,.11193)

class Trail:
	var origin:float
	var tick:=0
	var seed_:float
	var width:float
	var nozzle:Vector3
	var tip:Vector3
	var last:float
	var heat:float
	var path:=PackedVector3Array()
	var strength:=PackedFloat32Array()

	func _init():
		path.resize(SIZE)
		strength.resize(SIZE)

	func reset(u,flank:float):
		tick=0
		seed_=fposmod(u.slot*.618034,1.)
		if u.sea_flight or u.kind in ["GUARD","CROWN","INTERCEPTOR"]:
			nozzle=Vector3(flank*3.6,.71,11.)
			width=.88
		elif u.aux:
			nozzle=Vector3(flank*5.4,1.01,7.)
			width=.79
		else:
			nozzle=Vector3(flank*9.7,1.76,14.)
			width=1.14

	func push(t:float,p:Vector3,current:float):
		var dt:=t-last
		if not tick or dt<0. or dt>.45+EPS or p.distance_squared_to(tip)>pow(800.*dt+10.,2.):
			origin=t
			tick=1
			path[0]=p
			strength[0]=current
		elif dt>0.:
			var end:=floori((t-origin+EPS)/STEP)
			while tick<=end:
				var w:=clampf((origin+tick*STEP-last)/dt,0.,1.)
				path[tick%SIZE]=tip.lerp(p,w)
				strength[tick%SIZE]=lerpf(heat,current,w)
				tick+=1
		elif absf(t-origin-(tick-1)*STEP)<EPS:
			path[(tick-1)%SIZE]=p
			strength[(tick-1)%SIZE]=current
		tip=p
		heat=current
		last=t

var tracks:Dictionary={}
var pool:Array[Trail]=[]
var ink:=ShaderMaterial.new()
var buffer:=PackedFloat32Array()
var count:=0
var embers:=0
var quiet:=false
var motion:=1.
var wind:Vector3
var storm:=false
var eye:Vector3
var clock:=-INF
var stage:=-1
var room:=LIMIT

func setup(_g):
	name="ContactSmoke"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level=true
	global_transform=Transform3D.IDENTITY
	hide()

func _build(g):
	# Allies already use this ellipsoid shader. Enemy aircraft have a
	# separate pool so formation replays can restore just the allied plume.
	ink.shader=SHADER
	ink.render_priority=5
	ink.set_shader_parameter("noise_map",g.sky._cloud.get_shader_parameter("detail"))
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.
	quad.material=ink
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=quad
	multimesh.instance_count=LIMIT*SIZE
	multimesh.visible_instance_count=0
	multimesh.custom_aabb=AABB(Vector3.ONE*-65000.,Vector3.ONE*130000.)
	buffer.resize(STRIDE*SIZE*LIMIT)
	for i in LIMIT*SIZE:
		buffer[i*STRIDE]=1.
		buffer[i*STRIDE+10]=1.

func clear():
	for u in tracks:pool.append(tracks[u])
	tracks.clear()
	count=0
	embers=0
	stage=-1
	clock=-INF
	if multimesh:multimesh.visible_instance_count=0
	hide()

func side(u)->float:
	# The mission slot (site) is stable across formation changes. The
	# sortie serial (slot) controls flicker, independently of the flank.
	return 1. if (u.site if u.site>=0 else u.slot)%2 else -1.

func burn(u)->float:
	if not tracks.has(u) or not u.alive:return 0.
	return smoothstep(.09,.77,1.-u.hp/maxf(.01,u.health))

func _release(u):
	pool.append(tracks[u])
	tracks.erase(u)

func _evict(lock,score:float)->bool:
	var victim=null
	for other in tracks:
		if other==lock:continue
		var trail:Trail=tracks[other]
		var detached:bool=not other.alive or other.offline or not is_instance_valid(other.body)
		var cost:=10000.+clock-trail.last if detached else eye.distance_to(other.pos)
		if cost>score:
			score=cost
			victim=other
	if not victim:return false
	_release(victim)
	return true

func _record(g,u):
	var d:=eye.distance_to(u.pos)
	if d>6600.:return
	var h:Trail=tracks.get(u)
	if not h:
		if tracks.size()>=room and not _evict(g.target,-1. if u==g.target else d):return
		h=Trail.new() if pool.is_empty() else pool.pop_back()
		h.reset(u,side(u))
		tracks[u]=h
	var source:Vector3=u.body.global_transform*h.nozzle
	var fire:=.21+.79*smoothstep(.015,.89,1.-u.hp/u.health)
	h.push(clock,source,fire)
	var heat:=fire*smoothstep(10.,51.,d)*(1.-smoothstep(2060.,3900.,d))
	if heat<.005:return
	var flicker:=.64 if quiet else .88+.12*cos(clock*31.+h.seed_*23.)
	g.fx._sprite(1,source,(3.1+6.4*fire)*h.width,Color(HOT,heat*flicker),0.,2.23)
	if not quiet and fire>.26:
		g.fx._sprite(1,source,(1.62+3.77*fire)*h.width,Color(FLARE,heat),11.,1.26,1.,h.seed_+clock)

func _lighting(g):
	var sky=g.sky
	var field:ShaderMaterial=sky._cloud
	storm=sky.lane.eye
	var deck:Vector2=-sky._center if storm else field.get_shader_parameter("deck")
	wind=Vector3(deck.x,-sky._lift,deck.y)
	var angle:float=sky.lane.time*SPIN
	var air:=Atmosphere.field_at(sky,g.pos) if DisplayServer.get_name()!="headless" else Color(0,1,1)
	var red:float=sky._dusk
	var cloud:float=sky.lane.cover
	var gold:float=sky._weather.w
	var tint:=Vector3(.29+.21*red,.46-.11*red,.86) if g.host.night else Vector3(1.17+.51*red-.56*cloud+.39*gold,1.27-.34*red-.46*cloud+.04*gold,1.47-.31*red-.24*cloud-.52*gold)
	tint*=.54+.26*air.g+.2*air.b+.42*sky.lane.flash
	ink.set_shader_parameter("cloud_field",field.get_shader_parameter("front" if storm else "volume"))
	ink.set_shader_parameter("offset",wind)
	ink.set_shader_parameter("motion",motion)
	ink.set_shader_parameter("cyclone",storm)
	ink.set_shader_parameter("vortex",Vector2(cos(angle),sin(angle)))
	ink.set_shader_parameter("ridge",g.mission==1)
	ink.set_shader_parameter("mist_light",tint)
	ink.set_shader_parameter("moment",sky._wind)
	ink.set_shader_parameter("moonlight",float(g.host.night))

func _parcel(fx,h:Trail,j:int,p:Vector3,travel:Vector3,at:float,age:float,fade:float):
	var fire:=h.strength[j%SIZE]
	var phase:=at*15.7+h.seed_*18.
	var loose:=age*(.42+.58*smoothstep(0.,.52,age))
	var spin:=phase+age*motion*3.17
	var curl:=loose*(2.1+fire*2.4)*motion
	var carry:=.33*age/(1.+6.*age)/STEP
	var flow:=Vector3((p.z+wind.z)*SPIN,0.,-(p.x+wind.x)*SPIN) if storm else Vector3(-9.,0.,-2.)
	var center:=p+travel*carry+flow*loose+Vector3(sin(spin*.68),cos(spin),sin(spin*.81))*curl
	center.y+=loose*(4.8+age*2.1)
	var radius:=(2.46+age*8.26)*h.width*(.77+.46*fire)*(1.+.13*sin(spin))
	var d:=center.distance_to(eye)
	var near_far:=smoothstep(4.+radius*2.6,19.+radius*6.,d)*(1.-smoothstep(3200.,6200.,d))
	var opacity:=(.3+fire*1.62)*smoothstep(0.,.061,age)*(1.-smoothstep(.24,LIFE,age))*near_far*fade
	if opacity<.003:return
	# MultiMesh packs each affine transform as three rows of four floats.
	# The shader reads travel from its lower triangle, plus the radius,
	# world position and four custom channels. One upload for all streams.
	var n:=count*STRIDE
	buffer[n+3]=center.x
	buffer[n+4]=travel.x
	buffer[n+5]=radius
	buffer[n+7]=center.y
	buffer[n+8]=travel.y
	buffer[n+9]=travel.z
	buffer[n+11]=center.z
	buffer[n+12]=age
	buffer[n+13]=fire
	buffer[n+14]=opacity
	buffer[n+15]=h.seed_
	count+=1
	if quiet or age>.44 or d>1820. or fire<.23:return
	if (j*17+floori(h.seed_*51.))%37>4.+fire*9.:return
	var shine:=near_far*fire*fade*(1.-smoothstep(.12,.44,age))*(1.-smoothstep(810.,1820.,d))
	var tumble:=phase*5.24
	var drift:=.43*age/(1.+age*2.5)/STEP
	var ember:=center+Vector3(21.*sin(tumble),18.*cos(tumble)-age*26.,21.*cos(tumble*.83))*age+travel*drift
	fx._line(0,ember,ember-travel*.34,.125,.018,Color(SPARK,shine),2.64)
	fx._sprite(1,ember,.94,Color(GLOW,shine*.86),0.,1.13)
	embers+=1

func _draw(fx,h:Trail):
	var fade:=1.-smoothstep(.12,RELEASE,clock-h.last)
	if fade<=.001:return
	var tip:=h.tip
	var last:=h.last
	for j in range(h.tick-1,maxi(0,h.tick-SIZE)-1,-1):
		var at:=h.origin+j*STEP
		var dt:=last-at
		if dt<=EPS:continue
		var age:=clock-at
		if age>LIFE+EPS:break
		var p:=h.path[j%SIZE]
		var delta:=tip-p
		# A very short final interval may span a last-minute pose change.
		# Bound the tangent without clipping a legitimate high speed turn.
		var duration:=dt if dt>=STEP*.5 else maxf(dt,delta.length()/630.)
		_parcel(fx,h,j,p,delta*(STEP/duration),at,minf(age,LIFE),fade)
		tip=p
		last=at

func advance(g):
	var now:float=g.duo.simulation_time
	if g.cut or g.down or g.phase_done:
		clear()
		return
	if now<clock or stage!=g.phase:clear()
	clock=now
	stage=g.phase
	eye=g.cam.global_position
	quiet=not g.host.hud_shake
	motion=.35 if quiet else 1.
	count=0
	embers=0
	if tracks:
		for u in tracks.keys():
			if now-tracks[u].last>=RELEASE:_release(u)
	# Reserve the same global 18-stream budget as the web renderer. Live
	# allied tracks have already been submitted by WingWreck this frame.
	var allied=g.wing_wreck.soot
	room=LIMIT-(allied.tracks.size() if allied else 0)
	while tracks.size()>room:
		if not _evict(g.target,-1.):break
	for u in g.enemies:
		if u.air and u.alive and not u.offline and not u.friend and u.hp>0. and u.hp<u.health and is_instance_valid(u.body) and u.body.visible:
			_record(g,u)
	if tracks:
		if not multimesh:_build(g)
		_lighting(g)
		for u in tracks:_draw(g.fx,tracks[u])
	if count:multimesh.buffer=buffer
	if multimesh:multimesh.visible_instance_count=count
	visible=count>0
