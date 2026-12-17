extends RefCounted
## One of the remaining mirror guards leaves its post. Its projected wing
## freezes on one lane, so a pilot can go around it or turn it on its owner.
const Art=preload("res://solstice/mirage/shutter_art.gd")
const Frame=preload("res://solstice/wings/frame.gd")
const LOCK:=2.2
const WIDTH:=330.
const HEIGHT:=235.
const REACH:=2120.
const HOLD:=.42
enum State {WAIT, RUN, TRACK, SOLID, FADE, DONE}
var art:=Art.new()
var state:=State.WAIT
var actor
var station:=Vector3.ZERO
var approach:=Vector3.FORWARD
var at:=Vector3.ZERO
var forward:=Vector3.FORWARD
var side:=Vector3.RIGHT
var base:=Vector3.ZERO
var old:=Vector3.ZERO
var offset:=1.
var time:=.0
var age:=.0
var fade:=.0
var power:=.0
var returning:=false
var broken:=false
var hit:=false
var slipped:=false
var gold:=false
var lanes:=false
var hint:=""
var remaining:=.0
var runs:=0

func clear():
	art.clear()
	state=State.WAIT
	actor=null
	hint=""
	time=.0
	age=.0
	power=.0
	fade=.0
	returning=false
	broken=false
	hit=false
	gold=false
	lanes=false
	slipped=false

func start(g,s,p):
	if state!=State.WAIT or not p.chosen:return
	if g.host.intel.flight.active and g.host.intel.flight.key!="SHUTTER":return
	var site:Dictionary=p.chosen
	if site.pair.size()!=2 or site.pos.distance_to(g.pos)<13800.:return
	station=site.pos
	approach=g.pos.direction_to(station)
	actor=site.first
	state=State.RUN
	runs+=1

func fly(g,s,dt:float):
	var delta:Vector3=g.pos-actor.pos
	var d:=delta.length()
	if d<1440. or (actor.pos-station).length()>13400. or time>33. or delta.dot(approach)>900.:returning=true
	var bank:=approach.cross(Vector3.UP).normalized()
	var aim:Vector3=station+bank*650. if returning else g.pos+g.velocity.limit_length(404.)*2.2+bank*340.+Vector3.UP*137.
	s._drive(g,actor,aim,dt,254. if returning else 316.,1.27)
	Frame.animate(actor,time,.07 if returning else .97,true)
	if d<3300. and not broken and state==State.DONE:g.cues.turn(g,actor,dt)
	if returning and actor.pos.distance_to(station)<3650.:actor=null

func _place(g,p):
	var c=p.current
	var run:float=clampf(g.speed*9.2,3150.,4250.)
	var lane:bool=c.busy and c.ahead.dot(approach)>.88
	lanes=lane
	forward=c.ahead if lane else g.pos.direction_to(station)
	side=forward.cross(Vector3.UP).normalized()
	offset=c.offset if lane else -1. if p.chosen.id%2==0 else 1.
	base=g.pos+forward*run
	if lane:
		base=c.origin+forward*((g.pos-c.origin).dot(forward)+run)
	at=base
	old=g.pos
	age=.0
	state=State.TRACK
	g.calls.once(g,"glassBlock")
	g.sound.play("move",-10.,.79)

func _finish(g,s,reflect:bool):
	state=State.FADE
	fade=.0
	hint=""
	broken=reflect
	if reflect:
		g.bonus+=1050
		g.duo.charge(g,16.)
		g.sound.play("magic",-6.,1.32)
		g.calls.once(g,"glassBreak")
		s.tell(g,"镜翼反射    +1050    /    镜卫失衡",2.5)
	elif slipped:
		g.bonus+=380
		g.duo.charge(g,7.)
		g.sound.play("ok",-10.,1.21)
		s.tell(g,"掠过镜翼    +380    /    同调 +7",1.8)

func _cross(g,s,from:float,to:float):
	var contact:Vector3=old.lerp(g.pos,clampf(from/(from-to),.0,1.))
	var v:=contact-at
	var dx:=v.dot(side)/WIDTH
	var dy:=v.dot(side.cross(forward))/HEIGHT
	var inside:=dx*dx+dy*dy<=1.
	if inside and g.clear_path(actor.pos,contact) and g.clear_path(old,contact):
		var hp:float=g.health
		g.damaged(6.,"FIELD",at)
		hit=g.health<hp
	elif not inside and v.length()<1080. and g.clear_path(old,contact):
		slipped=true
	_finish(g,s,false)

func _hold(g,dt:float):
	var d:Vector3=at-g.pos
	if not g.human:
		hint="金流封锁    /    转向蓝流或切搭档" if gold else "蓝流封锁    /    转向金流或切搭档"
		if not lanes:hint="镜翼封路    /    横移绕过或切换搭档"
		return
	var visible:bool=g.clear_path(g.pos,at)
	var face:bool=g.front.dot(d.normalized())>.68
	var can:bool=visible and face and not g.duo.recall and g.detach<=.0 and g.return_t<=.0 and d.length()<=REACH
	if can and (Input.is_action_pressed("primary") or Input.is_key_pressed(KEY_SPACE)):
		power=minf(1.,power+dt/HOLD)
		g.fx.streak(g.pos+g.front*7.,at,1.6+power*3.,Color("80ffed"))
	else:power=maxf(.0,power-dt*2.3)
	if not visible:hint="镜翼受遮挡"
	elif not face:hint="面向镜核持续开火"
	elif not can:hint="靠近镜核至 2120 m 内"
	else:hint=("按住 A" if g.host.pad else "按住 J")+"   击碎镜翼    %d%%"%roundi(power*100.)

func advance(g,s,p,dt:float):
	if state==State.WAIT and p.cleared==1:start(g,s,p)
	if state in [State.WAIT,State.DONE]:return
	if not actor or not actor.alive or actor.retreat or not actor in p.actors:
		stop()
		return
	time+=dt
	if state==State.RUN:
		if time>=4.8 and not g.sound.spoken and g.sound.duration<=.0:g.calls.once(g,"glassRush")
		if g.pos.distance_to(station)<12300. or time>26.:
			stop()
			return
		if time<8.8 or g.front.dot(g.pos.direction_to(station))<.72:return
		_place(g,p)
	age+=dt
	remaining=(at-g.pos).dot(forward)
	if state==State.TRACK:
		gold=lanes and (g.pos-base).dot(side)*offset>(317. if gold else 353.)
		at=base+side*(offset*670. if gold else .0)
		hint="镜卫正在瞄准    /    等镜翼定形再换道"
		if age>=LOCK:
			state=State.SOLID
			g.sound.play("danger",-12.,.87)
	if state in [State.TRACK,State.SOLID] and (not g.clear_path(actor.pos,at) or age>18. or remaining>5400. or remaining< -900. or g.pos.distance_to(station)<10100.):
		_finish(g,s,false)
	if state==State.SOLID:
		var prior:float=(at-old).dot(forward)
		if not p.current.busy:lanes=false
		_hold(g,dt)
		if power>=1.:_finish(g,s,true)
		elif remaining<=.0 and prior>.0:_cross(g,s,prior,remaining)
	if state==State.FADE:
		fade=minf(1.,fade+dt)
		if fade>=1.:
			state=State.DONE
			art.clear()
			if broken and g.clear_path(at,actor.pos):
				var u=actor
				u.alert=.0
				u.delay=maxf(u.delay,5.)
				g.Evasion.expose(g,u)
				g.fx.orb(u.pos,68.,Color("80ffed"))
				g.hurt(u,86.,true)
			return
	old=g.pos
	art.draw(g,at,forward,actor.pos,age,clampf(age/LOCK,.0,1.),power,fade,broken)

func stop():
	art.clear()
	state=State.DONE
	actor=null
	hint=""
