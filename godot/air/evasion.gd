extends RefCounted
## Arcade dodge, opening and rest are distinct timers. Only steering changes.
## Hits are always resolved by combat.gd against the aircraft's normal volume.
const TEMPO:=[.82,1.,1.24]
const PRESSURE:=[.73,.5,.31]
const AGE:=[.22,.17,.10]
const APPROACH:=[.58,.63,.61]
const TURNS:=[.29,.43,.74]
const DURATION:=[.92,1.09,1.21]
const OPEN:=[2.6,2.2,1.88]
const REST:=[1.8,1.1,.46]

static func expose(g,u,link:=false):
	if not u or not u.motion:return
	var f:Dictionary=u.motion
	u.alert=0.
	f.level=f.yaw
	if link:
		f.opening=maxf(f.opening,1.25)
		return
	var squad:bool=u.important and not g.training_active()
	f.opening=1.7 if u==g.boss else 1.84 if squad else 4.8
	f.rest=.36 if u==g.boss else .65 if squad else 5.

static func step(g,u,dt:float):
	var f:Dictionary=u.motion
	var rank:int=2 if u.important else 0 if u.aux else 1
	var tempo:float=TEMPO[g.host.difficulty]
	var squad:bool=u.important and not g.training_active()
	if u.alert>0.:
		u.alert=maxf(0.,u.alert-dt)
		if u.alert<=0.:
			f.opening=(1.12 if u==g.boss else 1.05 if squad else OPEN[rank])/tempo
			f.level=f.yaw
			f.heading=f.yaw
		return
	if squad:
		# A committed formation pass has its own exit course and clock.
		var path=g.squad._paths.get(u)
		if path and path.leave-g.squad._elapsed>1. and u.pos.distance_squared_to(g.pos)>739600.:return
	if f.opening>0.:
		f.opening=maxf(0.,f.opening-dt)
		return
	f.rest=maxf(0.,f.rest-dt)
	if f.rest>0. or g.phase_done or g.air.pending or u.retreat:return
	var tracking:=false
	if u==g.target and g.time-g.primary_at<.6/5.14:
		var delta:Vector3=u.pos-g.pos
		var cap:float=g.duo.RANGE[g.host.pilot] if g.human else 1730.
		tracking=delta.length_squared()<cap*cap and (g.human or delta.normalized().dot(g.front)>.958)
	f.pressure=clampf(f.pressure+(dt if tracking else -2.*dt),0.,1.)
	var volley:bool=f.pressure>PRESSURE[rank]
	for s in g.projectiles:
		if s.who!=u or not s.arcade_speed or s.cold or s.seen or s.left<=0. or s.age<=AGE[rank]:continue
		var gap:float=s.arcade_speed*APPROACH[rank]
		if u.pos.distance_squared_to(s.p)>=gap*gap:continue
		s.seen=true
		volley=true
		break
	if not volley:return
	f.pressure=0.
	var chance:float=.93 if u==g.boss else (.89 if u.site==0 else .82) if squad else TURNS[rank]
	if randf()>chance*[.6,1.,1.2][g.host.difficulty]:
		f.rest=1.93
		return
	var away:Vector3=u.pos-g.pos
	var angle:=wrapf(atan2(away.x,-away.z)-f.yaw,-PI,PI)
	f.spin=(-f.spin if f.spin else f.side) if absf(sin(angle))<.22 else signf(angle)
	f.escape=f.yaw+f.spin*((2.31 if rank==2 else 1.72)+.32*randf())
	f.rise=(1. if u.pos.y<2110. else -1. if u.pos.y>6470. else 1. if randf()<.5 else -1.)*(.54+rank*.1)
	f.duration_roll=DURATION[rank]
	u.alert=f.duration_roll
	f.rest=REST[rank]/tempo

# Finite steering authority makes launch angle matter. Once the seeker
# loses the target or the motor commits to its last line it cannot reacquire.
static func standard(s,delta:Vector3,d:float,dt:float)->Vector3:
	var axis:Vector3=s.v.normalized()
	if s.cold or d<.001:return axis
	var line:=delta/d
	var released:bool=s.who.alert>0. and (s.seen or d<s.arcade_speed*.46)
	var crossing:float=line.cross(s.who.vel).length()
	var beam:=smoothstep(65.,235.,crossing)
	var coast:float=s.arcade_speed*lerpf(.34,.402,beam)
	if released or (s.age>.17 and axis.dot(line)<.73) or (s.age>.35 and d<coast):
		s.cold=1.
		s.left=minf(s.left,1.1)
		return axis
	var lead:=minf(.5,d/s.arcade_speed)*lerpf(.94,.82,beam)
	var aim:Vector3=(delta+s.who.vel*lead).normalized()
	var error:=axis.angle_to(aim)
	if error<.00001:return axis
	var rate:=lerpf(2.27,1.38,smoothstep(.15,.5,s.age))
	var gain:=3. if s.age<.172 else 6.1
	var turn:=minf(error*(1.-exp(-gain*dt)),rate*dt)
	return axis.rotated(axis.cross(aim).normalized(),turn)

# Original airborne projectiles commit to their last path for the final
# fraction of a second. A missed pass never turns around for another try.
static func advance(s,delta:Vector3,d:float,dt:float):
	var direction:Vector3=s.v.normalized()
	if s.special_id<0:
		direction=standard(s,delta,d,dt)
	elif not s.cold:
		var drift:=.16 if s.special_id==3 else .23 if s.special_id==2 else .328
		if s.age>.35 and d<s.arcade_speed*drift:
			s.cold=1.
			s.left=minf(s.left,1.1)
		else:
			var aim:Vector3=(delta+s.who.vel*minf(.53,d/s.arcade_speed)).normalized()
			var snap:float=(3.2 if s.age<.172 else 9.)+24.*(1.-smoothstep(50.,240.,d))
			direction=direction.lerp(aim,1.-exp(-snap*dt)).normalized()
	s.v=direction*s.arcade_speed*lerpf(.23,1.,smoothstep(0.,.483,s.age))
