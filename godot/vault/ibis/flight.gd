extends RefCounted
## Ibis first skims towards the gate, then writes a broad S on the return.
## The actual travelled line is both the visual centre and the counter zone.
const M=preload("res://air/motion.gd")
const Attire=preload("res://vault/ibis/attire.gd")
const Silk=preload("res://vault/ibis/silk.gd")
const JET_TIME:=1.25
const PILOT_TIME:=.68
const WAKE:=166.
const REACH:=281.
const STANDOFF:=453.
var counters:=0
var active:=false
var point:=Vector3.ZERO
var charge:=.0
var inside:=false
var silk:=Silk.new()
var fans:Node3D
var _time:=.0
var _axis:=.0
var _yaw:=.0
var _bank:=.0
var _pitch:=.0
var _rate:=.0
var _grace:=.0
var _leg:=0
var _base:=Vector3.ZERO
var _home:=false
var _roam:=false
var _leg_time:=.0

static func decorate(body:Node3D):
	return Attire.fit(body)

func setup(g,u,gate):
	if active:clear(g)
	active=true
	counters=0
	charge=.0
	_grace=.0
	inside=false
	_home=false
	_roam=false
	_time=.0
	_leg=0
	_leg_time=.0
	_bank=.0
	_pitch=.0
	_rate=.0
	_axis=M.bearing(gate.station-u.pos)
	_yaw=_axis
	_base=u.pos
	M.enter(u,_yaw,.0,121.,_axis,1,0)
	u.body.position=u.pos
	fans=decorate(u.body)
	silk.begin(g,u)
	point=u.pos

func clear(_g):
	active=false
	inside=false
	silk.close()
	fans=null

func hint(g,u)->String:
	if counters:return "金羽到手"
	if not active or not u.alive:return ""
	if inside:return "吸取金羽" if g.human else "沿金流跟飞"
	if g.human:return "靠近尾流或朱鹮"
	if _roam:return "等待朱鹮折返"
	return "顺着金色尾流跟飞"

func _steer(g,u,gate,dt:float):
	# New passes use the gate as their fixed landmark. Keep the runway
	# inside the mission envelope even after a fight near its outer rim.
	var pivot:Vector3=gate.station
	var r:=Vector2(u.pos.x,u.pos.z).length()
	if r>16850.:_home=true
	elif r<15200.:_home=false
	var close:=minf(810.,_base.distance_to(pivot)*.42)
	_leg_time+=dt
	var goal:Vector3
	if not _roam and (_home or u.pos.distance_to(pivot)<close and _time>6.5 or _time>9.28):
		_roam=true
		_leg_time=.0
		_axis=M.route(pivot,M.bearing(_base-pivot),"gate")
	if not _roam:
		var t:=smoothstep(.0,1.,_time/8.4)
		goal=M.local(u.pos,_axis,-98.-59.*sin(TAU*t),.0,482.)
		goal.y=lerpf(_base.y,pivot.y,t*.5)+84.*sin(PI*t)
	else:
		var lateral:float=[664.,-582.,-730.,586.][_leg]
		var longitudinal:float=[2200.,2140.,-293.,-442.][_leg]
		goal=M.local(pivot,_axis,lateral,sin(_leg*1.65+.47)*320.,longitudinal)
		if Vector2(goal.x,goal.z).length()>16300.:
			var inset:=Vector2(goal.x,goal.z).normalized()*16300.
			goal.x=inset.x
			goal.z=inset.y
		if u.pos.distance_to(goal)<275. or _leg_time>19.:
			_leg=(_leg+1)%4
			_leg_time=.0
	if _home:goal=Vector3(0.,clampf(pivot.y,1750.,6200.),0.)
	var err:=wrapf(M.bearing(goal-u.pos)-_yaw,-PI,PI)
	var ease:=1.-exp(-dt*4.42)
	var cap:=1.23 if _roam else .74
	_rate=lerpf(_rate,clampf(err*2.37,-cap,cap),ease)
	_yaw=wrapf(_yaw+_rate*dt,-PI,PI)
	_bank=lerpf(_bank,-1.24*_rate/cap,ease)
	var floor_:float=g.sky.water_level
	for run in [0.,330.,655.]:
		var probe:Vector3=u.pos+M.direction(_yaw)*run
		floor_=maxf(floor_,g.sky.height_at(probe.x,probe.z))
	var aim:=clampf(goal.y,floor_+450.,6760.)
	_pitch=move_toward(_pitch,clampf((aim-u.pos.y)/462.,-.6,.81),dt*1.08)
	var speed:=108.+6.*sin(_time*1.31)
	if _roam:speed=168.+68.*absf(_rate)/cap
	if _home:speed=245.
	M.fly(u,M.direction(_yaw,_pitch),dt,_bank,150.,speed,absf(_rate)/cap,2.15,8.42)
	var minimum:float=g.sky.height_at(u.pos.x,u.pos.z)+114.
	if u.pos.y<minimum:
		u.pos.y=minimum
		u.vel.y=maxf(34.,u.vel.y)
	u.body.basis=M.attitude(_yaw,_pitch,_bank)
	u.motion.yaw=_yaw
	u.motion.bank=_bank
	u.motion.pitch=_pitch
	g.animate_traffic(u,dt,_bank,speed>210.)

func _follow(g,u,dt:float):
	# Adjacent knots are equally spaced in metres. A late turn can put
	# the player nearer to a crossing strip than to the one they follow.
	var best:=INF
	var closest:=u.pos as Vector3
	var line:PackedVector3Array=silk.line
	var a:=line[0]
	var good:bool=g.human and g.pos.distance_squared_to(u.pos)<STANDOFF*STANDOFF
	var radius:=REACH if g.human else WAKE
	var headed:Vector3=g.front
	if g.velocity.length_squared()>36.:headed=g.velocity.normalized()
	var left:=.0
	var entry:=line[0]
	for i in range(1,silk.count):
		var b:=line[i]
		var along:=a-b
		var length:=along.length()
		if length>.01:
			var at:=clampf((g.pos-b).dot(along)/(length*length),.0,1.)
			var foot:=b+along*at
			var dist:float=foot.distance_squared_to(g.pos)
			if dist<best:
				best=dist
				closest=foot
				entry=a
			var run:=left+length*(1.-at)
			if dist<=radius*radius and (g.human or (run>=34. and headed.dot(along)>.35*length)):
				good=true
			left+=length
		a=b
	point=entry
	# When already in the flow, move the cue one segment ahead of the nose.
	if good:
		point=closest.move_toward(u.pos,105.)
		_grace=.26
		charge=minf(1.,charge+dt/(PILOT_TIME if g.human else JET_TIME))
	else:
		_grace-=dt
		if _grace<=0.:charge=maxf(.0,charge-.44*dt)
	if good and not inside:g.sound.play("move",-11.,1.24)
	inside=good
	if charge>=.99999:
		charge=1.
		counters=1
		g.sound.play("magic",-8.,1.34)

func advance(g,u,gate,dt:float):
	if not active:return
	if not u.alive or not gate.alive or u.retreat or g.down or g.phase_done:
		clear(g)
		return
	if dt<=.0 or g.cut:return
	_time+=dt
	_steer(g,u,gate,dt)
	if not counters:
		silk.sample(u)
		_follow(g,u,dt)
		if counters:silk.close()
		else:silk.present(_time,charge)
	Attire.flex(fans,_time,charge,counters>0)
