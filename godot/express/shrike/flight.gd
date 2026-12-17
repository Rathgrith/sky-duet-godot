extends RefCounted
## A red plume follows a single coach of the express. Only the escort
## owns the train's condition. An unopposed arrival emits one strike.
const M=preload("res://air/motion.gd")
const Plumage=preload("res://express/shrike/plumage.gd")
const WINDUP:=2.2
const FALL:=5.6
const SPELL:=WINDUP+FALL
const JAM:=1180.
const CATCH:=330.
const REACH:=420.
const COACHES:=[.0,143.,-143.]
var casts:=0
var strikes:=0
var counters:=0
var broken:=0
var casting:=false
var point:=Vector3.ZERO
var time_left:=.0
var recovery:=.0
var active:=false
var art:=Plumage.new()
var _last_player:=Vector3.ZERO
var _last_train:=Vector3.ZERO
var _sampled:=false
var _partner:=false
var _clock:=.0
var _rest:=3.2
var _flash:=.0
var _reverse:=false
var _swerve:=.0
var _evaded:=.0
var _hand:=1.
var _yaw:=.0
var _pitch:=.0
var _rate:=.0
var _bank:=.0

static func decorate(body:Node3D):
	Plumage.furnish(body)

func setup(g,u):
	active=true
	_last_player=g.pos
	_partner=g.human
	var nose:Vector3=u.vel.normalized() if u.vel.length_squared()>1. else -u.body.basis.z
	_yaw=M.bearing(nose)
	_pitch=asin(clampf(nose.y,-1.,1.))
	art.mount(g,u.body)

func clear(_g):
	active=false
	casting=false
	time_left=.0
	_flash=.0
	art.clear()

func _start(g):
	_swerve=.0
	_reverse=false
	casts+=1
	casting=true
	time_left=SPELL
	g.sound.play("magic",-8.,.83)

func _finish(success:bool):
	casting=false
	time_left=.0
	_rest=8.2
	_flash=.56
	_reverse=success
	_hand=-_hand
	art.hide_spell()

func _counter(g,u):
	_finish(true)
	counters+=1
	u.guard=.0
	recovery=6.
	u.armor_time=maxf(u.armor_time,recovery)
	u.alert=.0
	u.delay=maxf(u.delay,recovery)
	g.guard_breaks+=1
	g.aegis.touch(g,u,true,true,true,null,false)
	g.duo.charge(g,18.)
	g.fx.orb(point,89.,Plumage.CYAN)
	g.sound.play("ok",-8.,1.23)
	g.announced("截住赤羽    /    伯劳破防",1.65)

func hit(g,u,magic:bool):
	if not active or not u.alive:return
	if u.guard<=0.:
		_swerve=.0
		u.alert=.0
		if casting:
			broken+=1
			_finish(true)
			g.announced("打断赤羽    /    伯劳破防",1.65)
	elif not casting and _evaded<=.0 and recovery<=.0:
		_swerve=.46 if magic else .67
		_evaded=2.94
		_hand=-_hand

func _within(g)->bool:
	return g.pos.distance_squared_to(point)<=JAM*JAM and g.clear_path(g.pos,point)

func jam(g,u):
	if not active or not casting or g.cut or g.down or g.phase_done or u.retreat or not u.alive:return
	if u.guard>0. and _within(g):_counter(g,u)

func hint(g,u)->String:
	if not active or not u.alive:return ""
	if u.guard<=0. or recovery>0.:return "伯劳破防　搭档追击"
	if not casting:return "伯劳　击破架势"
	if _within(g) and g.recharge<=0.:return "赤羽　立即干扰"
	if time_left>FALL:return "赤羽蓄力　靠近红圈"
	return "飞入红圈拦截赤羽"

func _coach(train:Vector3)->Vector3:
	return train+Vector3(COACHES[(casts-1)%COACHES.size()],26.,.0)

func _plume(train:Vector3,left:float)->Vector3:
	# Shift fore/aft with the car. Vertical motion is continuous at release.
	var f:=clampf(1.-left/FALL,.0,1.)
	var arch:=sin(f*PI)
	return _coach(train)+Vector3(118.*_hand*arch,1040.*(1.-f*(.61+.39*f)),71.*sin(TAU*f)*arch)

func _caught(g,dt:float,left:float,train:Vector3)->bool:
	if left-dt>FALL:return false
	var radius:=REACH if g.human else CATCH
	# Clip both swept segments to the actual descending portion of the
	# frame. A recall or an instant form change is never a physical sweep.
	var begin:=clampf((left-FALL)/dt,.0,1.)
	var end:=clampf(left/dt,begin,1.)
	var start:Vector3=_last_player
	if _partner!=g.human or start.distance_to(g.pos)>maxf(185.,dt*700.):start=g.pos
	var a:=start.lerp(g.pos,begin)
	var b:=start.lerp(g.pos,end)
	var lo:=_plume(_last_train.lerp(train,begin),left-dt*begin)
	var p:=a-lo
	var v:Vector3=b-point-p
	var t:=clampf(-p.dot(v)/maxf(v.length_squared(),.00001),.0,1.)
	return (p+t*v).length_squared()<=radius*radius and g.clear_path(a.lerp(b,t),lo.lerp(point,t))

func _guide(g,u,dt:float,train:Vector3):
	# Two banking passes around the bridge moving east with the train.
	# On a break pull level, and trail the train within the partner's reach.
	var exposed:bool=recovery>0. or u.guard<=0.
	var phase:=_clock*.29
	var goal:=train+Vector3(360.+646.*cos(phase),655.+207.*sin(2.*phase),748.*sin(phase))
	if exposed:goal=train+Vector3(303.,437.,138.*_hand)
	elif _swerve>0.:goal=u.pos+M.direction(_yaw+_hand*1.15,.25)*861.
	var error:=wrapf(M.bearing(goal-u.pos)-_yaw,-PI,PI)
	var limit:=1.86 if _swerve>0. else .94 if exposed else 1.16
	var ease:=1.-exp(-dt*5.6)
	_rate=lerpf(_rate,clampf(error*2.2,-limit,limit),ease)
	_yaw=wrapf(_yaw+_rate*dt,-PI,PI)
	_bank=lerpf(_bank,-1.17*_rate/limit,ease)
	var ahead:=M.direction(_yaw)
	var floor_y:float=maxf(1270.,g.sky.water_level)
	for run in [0.,236.,540.]:
		var q:Vector3=u.pos+ahead*run
		floor_y=maxf(floor_y,g.sky.height_at(q.x,q.z))
	var rise:=clampf((maxf(floor_y+310.,goal.y)-u.pos.y)/460.,-.68,.88)
	_pitch=move_toward(_pitch,rise,dt*1.13)
	var speed:=152. if exposed else 290. if _swerve>0. else 238.
	if u.pos.distance_squared_to(train)>1680.*1680.:speed=320.
	M.fly(u,M.direction(_yaw,_pitch),dt,_bank,208.,speed,absf(_rate)/limit,2.35,8.9)
	var clearance:float=g.sky.height_at(u.pos.x,u.pos.z)+70.
	if u.pos.y<clearance:
		u.pos.y=clearance
		u.vel.y=maxf(38.,u.vel.y)
	u.body.basis=M.attitude(_yaw,_pitch,_bank)
	g.animate_traffic(u,dt,_bank,speed>265.)
	art.animate(g,u,_clock,casting,exposed)

func advance(g,u,dt:float,train:Vector3):
	if not active:return
	if not u.alive or u.retreat or g.down or g.phase_done:
		clear(g)
		return
	if g.cut or dt<=.0:return
	_clock+=dt
	_flash=maxf(.0,_flash-dt)
	_evaded=maxf(.0,_evaded-dt)
	_swerve=maxf(.0,_swerve-dt)
	recovery=maxf(.0,recovery-dt)
	if u.guard<=0. and casting:hit(g,u,false)
	if not _sampled or train.distance_to(_last_train)>maxf(dt*200.,320.):
		# A new bridge crossing is not connected to the previous car.
		if casting:
			_finish(false)
			_flash=.0
		_sampled=true
		_last_train=train
	var span:=dt
	if not casting:
		_rest=maxf(-dt,_rest-dt)
		if _rest<=.00001 and u.guard>0. and recovery<=.0:
			span=clampf(-_rest,.0,dt)
			_start(g)
			point=_plume(train,SPELL)
	if casting and span>0.:
		var left:=time_left
		time_left=maxf(.0,left-span)
		point=_plume(_last_train.lerp(train,minf(1.,left/span)),time_left)
		if left>FALL and time_left<=FALL:g.sound.play("pulse",-10.,1.31)
		if left>1.75 and time_left<=1.75:g.sound.play("lock",-12.,1.07)
		if _caught(g,span,left,train):
			_counter(g,u)
		elif time_left<=.00001:
			_finish(false)
			_rest-=maxf(.0,span-left)
			strikes+=1
			g.fx.orb(point,72.,Plumage.CARMINE)
	u.alert=_swerve
	_guide(g,u,dt,train)
	if casting:
		art.spell(g,u,_clock,point,_coach(train),time_left,FALL,REACH if g.human else CATCH)
	elif _flash>.0:
		art.bloom(g,point,_flash/.56,_reverse)
	_last_train=train
	_last_player=g.pos
	_partner=g.human
