extends RefCounted
## MAGPIE carries the train's energy up a visible, moving chain. Each
## crossing or pulse is settled once, on the same clock as the carriages.
const Fan=preload("res://express/magpie/fan.gd")
const Links=preload("res://express/magpie/links.gd")
const WINDUP:=3.8
const SPAN:=6.6
const REST:=8.4
const GAP:=134.
# The current is drawn into a clasp above the suspension cables. Only the
# silver chain above that clasp can be crossed. Keep its swept corridor
# away from the train collision volume.
const RISE:=241.
var counters:=0
var strikes:=0
var casts:=0
var casting:=false
var point:=Vector3.ZERO
var time_left:=0.
var recovery:=0.
var pulse:=false
var radius:=GAP
var anchor:=Vector3.ZERO
var endpoint:=Vector3.ZERO
var elapsed:=0.
var cast_age:=0.
var after:=0.
var jammed:=false
var severed:=false
var cuts:=0
var flips:=0
var interrupted:=0
var art:Fan
var fx:Links
var _wait:=WINDUP
var _side:=1.
var _bank:=.0
var _before:=Vector3.ZERO
var _swaps:=0
var _was_pilot:=false
var _last_train:=Vector3.ZERO

static func decorate(body:Node3D)->Node3D:
	var found:=body.get_node_or_null("MagpieFan")
	if found:return found
	var fan:=Fan.new()
	body.add_child(fan)
	fan.build(body)
	return fan

func setup(g,u):
	if is_instance_valid(fx):clear(g)
	art=decorate(u.body)
	fx=Links.new()
	g.add_child(fx)
	_before=g.pos
	_swaps=g.duo.swaps
	_was_pilot=g.human
	point=u.pos

func clear(_g):
	if is_instance_valid(fx):fx.queue_free()
	fx=null
	art=null
	casting=false
	pulse=false
	time_left=.0

func _live(g,u)->bool:
	return is_instance_valid(fx) and is_instance_valid(u.body) and u.alive and not u.retreat and not u.offline and not g.down and not g.phase_done

func _start(g):
	casting=true
	casts+=1
	jammed=false
	pulse=false
	severed=false
	after=.0
	cast_age=.0
	radius=GAP
	time_left=SPAN
	g.sound.play("magic",-9.,1.28)

func _stop():
	casting=false
	pulse=false
	time_left=.0
	after=.0
	_wait=REST
	_side=-_side

func _counter(g,u,swapped:bool):
	_stop()
	counters+=1
	if swapped:flips+=1
	else:cuts+=1
	severed=true
	recovery=5.5
	u.guard=.0
	u.armor_time=maxf(8.,u.armor_time)
	u.alert=.0
	u.delay=maxf(4.,u.delay)
	g.guard_breaks+=1
	g.aegis.touch(g,u,true,true,true,null,false)
	g.duo.charge(g,18.)
	g.sound.play("ok",-6.,1.51)
	g.fx.orb(point,67.,Color(.32,1.37,1.54))

func jam(g,u):
	if not casting or jammed or not _live(g,u) or g.cut or u.guard<=0.:return
	jammed=true
	radius=GAP+63.
	g.sound.play("pulse",-10.,1.34)

func hit(g,u,magic:bool):
	if not _live(g,u):return
	if u.guard<=.0:
		if casting:
			interrupted+=1
			_stop()
			recovery=2.18
		_bank=.0
	elif not casting and _bank<=.0:
		_bank=.61 if magic else .43

func _steer(g,u,dt:float,train:Vector3):
	# Approach parallel to the track, describe a wide climbing arc when
	# charging and dip across the track between flights. Use the campaign's
	# terrain lookahead instead of snapping to the train's transform.
	var height:=622.+sin(elapsed*.79)*122.
	var reach:=819.+cos(elapsed*.58)*188.
	var lead:=322.+sin(elapsed*.44)*280.
	var cruise:=202.
	var turn:=1.23
	if u.guard<=.0:
		cruise=146.
		height=571.
		reach=463.
	elif casting:
		cruise=159.
		turn=.96
		u.alert=.0
		reach+=sin(cast_age*.68)*235.
		lead+=274.
	elif _bank>0.:
		height+=395.
		reach+=384.
		cruise=260.
		turn=1.89
	var goal:=train+Vector3(lead,height,_side*reach)
	var gap:float=goal.distance_to(u.pos)
	cruise=lerpf(cruise,324.,smoothstep(580.,1680.,gap))
	g.steer_plane(u,goal,dt,cruise,turn)
	art.pose(u.body.time,smoothstep(.0,SPAN,cast_age) if casting else .0,u.guard<=.0)

# Motion is sampled in the moving tether's frame. A large discontinuity
# (camera reposition, forced recall, or carriage loop) is never a crossing.
func _cut(g,prev_a:Vector3,prev_b:Vector3,dt:float)->bool:
	if _was_pilot!=g.human or g.duo.recall or g.return_t>0.:return false
	var now:Vector3=g.pos
	var step:=_before.distance_to(now)
	if step>maxf(98.,dt*680.):return false
	var motion:=step+maxf(prev_a.distance_to(anchor),prev_b.distance_to(endpoint))
	var count:=clampi(ceili(motion/(radius*.52)),1,14)
	for j in range(1,count+1):
		var f:=float(j)/count
		var a:=prev_a.lerp(anchor,f)
		var b:=prev_b.lerp(endpoint,f)
		var p:=_before.lerp(now,f)
		var q:=Geometry3D.get_closest_point_to_segment(p,a,b)
		if p.distance_squared_to(q)<=radius*radius and g.clear_path(p,q):return true
	return false

func advance(g,u,dt:float,train:Vector3):
	if not _live(g,u):
		if is_instance_valid(fx):fx.hide()
		casting=false
		pulse=false
		return
	if g.cut or dt<=.0:return
	var teleport:=_last_train!=Vector3.ZERO and _last_train.distance_to(train)>maxf(700.,dt*210.)
	_last_train=train
	elapsed+=dt
	recovery=maxf(.0,recovery-dt)
	_bank=maxf(.0,_bank-dt)
	after+=dt
	if teleport:
		casting=false
		pulse=false
		time_left=.0
		after=1.
		_wait=WINDUP
	if casting and u.guard<=.0:hit(g,u,false)
	_steer(g,u,dt,train)
	var was_casting:=casting
	var prev_a:=anchor
	var prev_b:=endpoint
	anchor=train+Vector3.UP*RISE
	endpoint=u.pos+u.body.basis*Vector3(0.,1.9,3.2)
	point=anchor.lerp(endpoint,.52)
	if not casting:
		_wait-=dt
		if _wait<=.00001 and u.guard>0. and recovery<=.0:
			_start(g)
			cast_age=maxf(.0,-_wait)
			prev_a=anchor
			prev_b=endpoint
	if casting:
		# A change made a frame before the amber ring must not register
		# later. Only voluntary changes on an already visible cue count.
		var swap:bool=pulse and g.duo.swaps>_swaps and g.human!=_was_pilot and not g.duo.last_forced
		if was_casting:cast_age+=dt
		time_left=maxf(.0,SPAN-cast_age)
		var threshold:float=1.55+(.6 if jammed else .0)+(.39 if g.host.difficulty==0 else .0)
		if not pulse and time_left<=threshold:
			pulse=true
			g.sound.play("lock",-8.,1.49)
		if swap or cast_age>.24 and _cut(g,prev_a,prev_b,dt):
			_counter(g,u,swap)
		elif time_left<=.00001:
			strikes+=1
			_stop()
			recovery=1.26
			g.sound.play("magic",-8.,.56)
	if casting or casts>0 and after<.89:fx.draw(g,self)
	else:fx.hide()
	_swaps=g.duo.swaps
	_was_pilot=g.human
	_before=g.pos

func hint(g,u)->String:
	if casting:
		if pulse:return ("金光　切回战机 %.1f" if g.human else "金光　切换搭档 %.1f")%time_left
		return "穿链　金光时切换 %.1f"%time_left
	if u.guard<=.0:return "断链　追击盗鹊" if severed else "盗鹊失衡　追击本体"
	if recovery>0.:return "盗鹊夺走了灵力"
	return "拦截盗鹊　准备穿链"
