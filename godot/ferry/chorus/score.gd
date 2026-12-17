extends RefCounted
## Three voluntary counters, one cast per intact wire. No additional shield,
## movement override or vulnerability window is required to clear the ice.
const Light=preload("res://ferry/chorus/light.gd")
const NAMES:=["绯燕","苍鲸","白隼"]
const BONUS:=[780,880,1080]
const SPAN:=[7.2,5.8,6.8]
const TIDE_LOCK:=2.2
const CATCH:=165.
const ROLL:=.42
const MIN_RANGE:=3000.
const MAX_RANGE:=5800.
const GAP:=134.
const HALF_HEIGHT:=196.
var hint:=""
var active:=-1
var age:=0.
var left:=0.
var actor
var aim:=Vector3.ZERO
var started:=0
var won:=0
var failed:=0
var last_id:=-1
var last_bonus:=0
var locked:=false
var level:=0.
var used:=0
var cancelled:=0
var success_mask:=0
var origin:=Vector3.ZERO
var axis:=Vector3.FORWARD
var up:=Vector3.UP
var side:=Vector3.RIGHT
var surface:=Vector3.ZERO
var escape:=1.
var rise:=210.
var flake_offset:=.0
var _previous:=Vector3.ZERO
var _prev_aim:=Vector3.ZERO
var _roll_until:=-1.
var _roll_ready:=false
var _input:=false
var _height_speed:=.0
var _speed:=.0
var _flash:=.0
var _reflection:=Vector3.ZERO
var _return_to

func _end():
	active=-1
	hint=""
	left=.0
	locked=false
	actor=null

func clear():
	_end()
	age=.0
	aim=Vector3.ZERO
	used=0
	success_mask=0
	cancelled=0
	started=0
	won=0
	failed=0
	last_id=-1
	last_bonus=0
	_flash=.0
	_return_to=null

func _choose(g,v):
	var best
	var best_range:=MAX_RANGE+1.
	for u in v.rime:
		var r:Dictionary=v.rime[u]
		if not r.tied or not u.alive or u.retreat or used&(1<<r.id):continue
		var delta:Vector3=u.pos-g.pos
		var d:=delta.length()
		if d<MIN_RANGE or d>MAX_RANGE or d>=best_range and u!=g.target:continue
		var toward:=delta/d
		if g.front.dot(toward)<.74 or g.velocity.dot(toward)<34. or not g.clear_path(g.pos,u.pos):continue
		if u==g.target:return u
		best_range=d
		best=u
	return best

func _floor(g,p:Vector3)->float:
	return maxf(g.sky.height_at(p.x,p.z),g.ferry.height(p))

func _start(g,v,u):
	var id:int=v.rime[u].id
	var towards:Vector3=g.pos.direction_to(u.pos)
	origin=g.pos
	_speed=clampf(g.velocity.length(),90.,440.)
	axis=g.front.lerp(towards,.35).normalized()
	side=axis.cross(Vector3.UP).normalized()
	if side.is_zero_approx():return
	up=side.cross(axis).normalized()
	# The western gap sits directly in the current flight corridor. At a
	# ridge the gate moves up before it opens and never follows the pilot.
	var ahead:=clampf(_speed*3.75,440.,1500.)
	aim=origin+axis*ahead
	aim.y=maxf(aim.y,_floor(g,aim)+235.)
	if id==0 and (aim.y>6870. or not g.clear_path(origin,aim)):return
	if id==2:
		# Place the gold crystal away from the uncorrected intercept. It
		# crosses the formation from high and outside towards the wake.
		flake_offset=clampf(_speed*1.46,285.,445.)
		if u.vel.dot(side)>0.:flake_offset*=-1.
		aim=_flake(g,.0)
		if not g.clear_path(origin,aim):return
	active=id
	last_id=id
	last_bonus=0
	actor=u
	age=.0
	left=SPAN[id]
	used|=1<<id
	started+=1
	_previous=origin
	_prev_aim=aim
	_roll_until=-1.
	_roll_ready=false
	_input=false
	locked=false
	level=origin.y
	g.sound.play("danger",-10.,[1.14,.74,1.38][id])

func _success(g,v):
	var link:Dictionary=v.rime[actor]
	v._break_wire(g,actor,link,false)
	link.stun=6.4
	last_bonus=BONUS[active]
	g.bonus+=last_bonus
	g.duo.charge(g,12.)
	won+=1
	success_mask|=1<<active
	g.sound.play("magic",-6.,[1.12,.83,1.35][active])
	g.ferry.notice(g,["双羽穿行","潮汐逆流","金晶反射"][active]+"    /    已破光索   +%d"%last_bonus,2.6)
	_flash=.84
	_reflection=aim if active==2 else g.pos
	_return_to=actor
	_end()

func _miss(g,hit:bool):
	failed+=1
	if hit and g.health>7. and not g.duo.recall and g.detach<=0. and g.return_t<=0.:
		g.damaged(4.,"FIELD",actor.pos)
	_end()

func _west(g,v):
	var pos:Vector3=g.pos
	var remaining:float=axis.dot(aim-pos)
	var bank:=absf(sin(g.bank))
	if bank<.26:_roll_ready=true
	# A brief input just before the crossing counts in assisted flight,
	# where the controls start levelling the moment the stick is centred.
	if remaining<maxf(275.,_speed*.86):
		if g.human:
			if absf(g.velocity.dot(side))>=34.:_roll_until=age+.35
		elif _roll_ready and bank>=sin(ROLL) and (g.expert or g.control.manual>0.):
			_roll_until=age+.54
	hint=("横移穿过双羽" if g.human else "侧滚穿过双羽")+"   %d m"%maxi(0,roundi(remaining))
	Light.wings(g,self)
	var last:=axis.dot(aim-_previous)
	if remaining<=.0 and last>.0:
		var p:=_previous.lerp(pos,last/(last-remaining))-aim
		var x:=absf(p.dot(side))
		var y:=absf(p.dot(up))
		if x<=GAP and y<=HALF_HEIGHT and age<=_roll_until:
			_success(g,v)
		else:
			_miss(g,x>GAP and x<635. and y<HALF_HEIGHT and age>.95)
	elif left<=.0:_miss(g,false)

func _east(g,v):
	if not locked:
		level=g.pos.y
		rise=155. if g.human else 210.
		surface=g.pos
		_height_speed=g.velocity.y
		var flat:=Vector3(axis.x,.0,axis.z).normalized()
		var check:=surface+flat*clampf(_speed*3.6,480.,1650.)
		escape=-1. if level>6350. or _height_speed< -18. and _floor(g,check)+rise+380.<level else 1.
		if age>=TIDE_LOCK:
			locked=true
			g.sound.play("move",-6.,.83)
	var diff:float=g.pos.y-level
	aim=g.pos+Vector3(axis.x,.0,axis.z).normalized()*905.
	aim.y=level+escape*(rise+90.)
	aim.y=maxf(_floor(g,aim)+150.,aim.y)
	if locked:
		# No hands-off capture on the assisted climb towards the aircraft.
		if g.human:
			if absf(g.velocity.y)>=28.:_input=true
		elif g.expert:
			if absf(g.pitch_rate)>.10 or absf(g.velocity.y-_height_speed)>54.:_input=true
		elif g.control.manual>0.:_input=true
		hint="升降脱离潮面   %d / %d m"%[mini(roundi(absf(diff)),roundi(rise)),roundi(rise)]
	else:hint="潮汐追踪高度    /    等待定高"
	Light.wave(g,self)
	if left>.0:return
	if absf(diff)>=rise and _input:
		_success(g,v)
	else:_miss(g,absf(diff)<rise*.68 and g.pos.distance_to(surface)<2250. and g.clear_path(actor.pos,g.pos))

func _flake(g,t:float)->Vector3:
	var far:=clampf(_speed*6.95,1490.,2590.)
	var reach:=lerpf(far,-390.,t)
	var shift:=flake_offset*(1.+.67*pow(1.-t,3.))
	var p:=origin+axis*reach+side*shift+up*(415.*pow(1.-t,2.)-63.*t)
	p.y=clampf(p.y,_floor(g,p)+148.,6810.)
	return p

func _north(g,v):
	aim=_flake(g,age/SPAN[2])
	hint="贴近金色雪晶   %d m"%roundi(g.pos.distance_to(aim))
	Light.flurry(g,self)
	# Sweep in the crystal's translating frame. Frame rate and a partner
	# boost must not let a valid crossing tunnel through the capture sphere.
	var a:=_previous-_prev_aim
	var b:Vector3=g.pos-aim
	var d:=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b)
	if age>.32 and d.length_squared()<=CATCH*CATCH and g.clear_path(g.pos,aim):
		_success(g,v)
	elif left<=.0:_miss(g,false)

func advance(g,v,dt:float):
	if dt<=.0 or g.cut or g.down:return
	if v.mode!=v.ICE:
		if active>=0:_end()
		_return_to=null
		_flash=.0
		return
	if _flash>.0:
		_flash=maxf(.0,_flash-dt)
		if _return_to and _return_to.alive:Light.returning(g,self,_reflection,_return_to.pos,_flash)
		if _flash<=.0:_return_to=null
	if active<0:
		if _flash>.0 or g.duo.recall or g.detach>.0 or g.return_t>.0:return
		var unit=_choose(g,v)
		if not unit:return
		_start(g,v,unit)
		if active<0:return
	if not actor.alive or actor.retreat or not v.rime.has(actor) or not v.rime[actor].tied:
		cancelled+=1
		_end()
		return
	age=minf(SPAN[active],age+dt)
	left=maxf(.0,SPAN[active]-age)
	match active:
		0:_west(g,v)
		1:_east(g,v)
		2:_north(g,v)
	_previous=g.pos
	_prev_aim=aim
