extends RefCounted
## The four factory sky arts. Keep all motion in the sortie's existing
## projectile clock, with no callbacks, timers or detached scene objects.
const Tracking=preload("res://magic/options/tracking.gd")
const INK:=[Color(.073,.53,1.),Color(.09,1.,.54),Color(1.,.48,.049),Color(.71,.24,1.)]
const IVORY:=Color(1.,.91,.78)
const WIND:=[-1.,-.235,-.068,.068,.235,1.]
const CHARGE:=.46
const SECOND:=.28
const OUTER:=167.

class Trace:
	var type:int
	var slot:int
	var group:Dictionary
	var span:float
	var origin:Vector3
	var focus:Vector3
	var direction:Vector3
	var ink:Color
	var frame:Basis
	var flashed:=false
	var bend_time:=.0
	var bend_end:=.38
	var bore:Vector3

static func _enemy(u)->bool:
	return u and u.alive and not u.offline and not u.retreat and not u.friend

static func _axes(v:Vector3)->Basis:
	if v.is_zero_approx():return Basis.IDENTITY
	return Basis.looking_at(v.normalized(),Vector3.RIGHT if absf(v.normalized().y)>.95 else Vector3.UP)

static func enqueue(g,targets:Array):
	var mode:int=g.host.plane
	var count:=6 if mode==3 else targets.size()
	var group:={"left":count,"hits":0,"first":targets[0]}
	for i in count:
		var u=targets[0 if mode==3 else i]
		var r:=Trace.new()
		r.slot=i
		r.type=mode
		r.group=group
		r.ink=INK[mode]
		var delay:=i*(.095 if mode==3 else .052)
		var point:Vector3=g.aim(u)
		var length:float=g.pos.distance_to(point)
		r.frame=_axes(point-g.pos)
		var drift:Vector3=u.vel if u.air else Vector3.ZERO
		# A snapshot, not a homing reference. World-space aim survives
		# target cycling, banking, and the subject leaving the formation.
		r.span=[.28+length*.00057,.93+length*.000137,CHARGE+.13+length*.000066,.16+length*.00039][mode]
		if mode==0:
			# Spend the opening bend on lead. A difficult shot keeps its
			# radial prediction but cannot buy a full lateral correction.
			r.bore=g.front
			var loss:=Tracking.loss(u,r.bore,point-g.pos,.64)
			drift-=drift.slide(-r.frame.z)*(.27*loss)
			r.bend_end*=1.-loss
		r.focus=point+drift*(delay+r.span)
		if mode==3:
			var breadth:=clampf(length*.085,51.,153.)
			r.focus+=r.frame.x*WIND[i]*breadth
		var power:float=[117.,134.,178.+round(178.*minf(1.,length/3200.)),47.][mode]
		g.magic_queue.append([delay,u,power,i,"SP",r])

static func start(g,s,item:Array):
	var r:Trace=item[5]
	var side:float=-1. if r.slot%2==0 else 1.
	r.origin=g.pos+g.hero.basis*Vector3(side*3.4,-.51,-1.)
	r.direction=r.origin.direction_to(r.focus)
	s.signature=r
	s.kind="SP"
	s.side=0
	s.special_id=r.type
	s.power=item[2]
	s.who=item[1]
	s.p=r.origin
	s.color=r.ink
	s.guided=true
	s.left=r.span+(.36 if r.type==1 else .17)
	# Participate in the native dodge cue. Steering of the contact remains
	# the encounter's responsibility, independently of the spell's result.
	s.arcade_speed=r.origin.distance_to(r.focus)/r.span
	s.v=r.direction*s.arcade_speed
	g.projectiles.append(s)
	match r.type:
		0:g.sound.play("magic",-9.,1.02+.083*r.slot)
		1:g.sound.play("pulse",-7.,.86)
		2:g.sound.play("switch",-7.,1.33)
		3:g.sound.play("magic",-10.,1.21+.065*r.slot)

static func _score(g,s,u,p:Vector3,power:float):
	var before:float=u.hp
	var guard:float=u.guard
	g.hurt(u,power,false,true,false,false,true,p)
	if u.hp<before or u.guard<guard:s.signature.group.hits+=1

static func _finish(g,s)->bool:
	var group:Dictionary=s.signature.group
	group.left-=1
	s.left=.0
	# A single verdict for the entire sweep, so the last outer blade
	# cannot cover up a successful pass with a misleading MISSED.
	if not group.left and not group.hits and _enemy(group.first) and not g.down:
		g.verdict.miss(g,group.first)
		if g.hit_time<=0.:
			g.feedback="MISSED"
			g.hit_time=.86
	return true

static func _loop(g,center:Vector3,frame:Basis,r:float,c:Color,spin:float,steps:=28):
	var p:=center+(frame.x*cos(spin)+frame.y*sin(spin))*r
	for i in range(1,steps+1):
		var a:=spin+i*TAU/steps
		var q:=center+(frame.x*cos(a)+frame.y*sin(a))*r
		if i%7!=0:g.fx.streak(p,q,maxf(.49,r*.017),c)
		p=q

static func _pulse(g,s,r:Trace,outer:bool):
	var width:=OUTER if outer else 82.
	var emit:=r.focus+Vector3.UP*.73
	g.fx.burst(emit,27. if outer else 19.)
	g.fx.orb(emit,width*1.12,Color(r.ink,.38))
	g.sound.play("explosion",-7. if outer else -10.,.77 if outer else 1.36)
	for u in g.enemies.duplicate():
		if not _enemy(u):continue
		var point:Vector3=g.aim(u)
		if emit.distance_squared_to(point)>pow(width+u.radius,2.):continue
		if not g.visible_contact(emit,u):continue
		g.fx.streak(emit,point,2.1,r.ink)
		_score(g,s,u,point,96. if outer else s.power)

static func _bloom(g,s,r:Trace,dt:float)->bool:
	# The emblem stays where it first appeared even if the carrier leaves.
	# Opponents entering the circle between beats can take the second hit.
	var t:=clampf(s.age/r.span,.0,1.)
	var travel:=smoothstep(.0,.61,t)
	var p:=r.origin.lerp(r.focus,travel)+Vector3.UP*sin(travel*PI)*91.
	if travel<1. or s.p!=r.focus:
		if not g.clear_path(s.p,p):return _finish(g,s)
		g.plumes.follow(g,s,s.p,p,dt)
		g.fx.streak(s.p,p,1.52,r.ink)
		s.p=p
	var face:=r.frame.rotated(r.frame.x,.68)
	_loop(g,r.focus,face,OUTER,Color(r.ink,.56),t*1.34)
	_loop(g,r.focus,r.frame,OUTER*(1.-t*.81),r.ink,-1.7*t)
	g.fx.orb(r.focus,36.+44.*t,Color(r.ink,.59),2)
	if s.age>=r.span and not r.flashed:
		r.flashed=true
		_pulse(g,s,r,false)
	if s.age>=r.span+SECOND:
		_pulse(g,s,r,true)
		return _finish(g,s)
	return false

static func _contact(g,s,r:Trace,end:Vector3)->bool:
	var first
	var closest:=INF
	var touch:=end
	var others:Array=[s.who] if r.type==0 else g.enemies
	var reach:float=s.p.distance_to(end)+120.
	for u in others:
		# Large scene contacts can have their exposed socket hundreds
		# of units from the parent pivot. Cull by the actual contact.
		if not _enemy(u):continue
		var pin:Vector3=g.aim(u)
		if s.p.distance_squared_to(pin)>reach*reach:continue
		var near:=Geometry3D.get_closest_point_to_segment(pin,s.p,end)
		var d:float=s.p.distance_squared_to(near)
		if d>=closest or near.distance_squared_to(pin)>pow(u.radius+(4. if r.type==2 else 8.),2.):continue
		first=u
		touch=near
		closest=d
	if not g.clear_path(s.p,touch):
		g.fx.orb(s.p,11.,r.ink)
		return true
	if not first:return false
	g.fx.streak(s.p,touch,2.,r.ink)
	g.fx.burst(touch,18. if r.type==2 else 11.)
	_score(g,s,first,touch,s.power)
	return true

static func _flash(g,s,r:Trace):
	# A short fixed gold sightline appears during the wind-up. Its end
	# point does not swivel when the selected contact changes course.
	var t:=clampf(s.age/CHARGE,.0,1.)
	var p:Vector3=r.origin+r.direction*minf(202.,r.origin.distance_to(r.focus)*.27)
	_loop(g,p,r.frame,7.+19.*(1.-t),r.ink,t*2.9,21)
	_loop(g,r.focus,r.frame,12.+98.*(1.-t),Color(r.ink,.65),-t*2.9)
	g.fx.streak(p,r.focus,.69,Color(r.ink,.24+.28*t))
	g.fx.orb(p,5.+10.*t,r.ink,2)

static func _star(g,s,r:Trace,t:float)->Vector3:
	# Four separate blue arcs can bend slightly in their opening beat.
	# Once the star finishes its bend it always passes the committed mark.
	if t<=r.bend_end and s.who.alert<=.0:
		var point:Vector3=g.aim(s.who)
		var loss:=Tracking.loss(s.who,r.bore,point-r.origin,.64)
		r.bend_end=minf(r.bend_end,.38*(1.-loss))
		var drift:Vector3=point+s.who.vel*(r.span-s.age)
		var dt:=r.span*maxf(.0,minf(t,r.bend_end)-r.bend_time)
		r.focus+=(drift-r.focus).limit_length(96.*dt*(1.-loss))
	r.bend_time=t
	var bow:=minf(167.,r.origin.distance_to(r.focus)*.147)
	var side:float=1. if r.slot%2 else -1.
	var spine:=r.frame.x*side+r.frame.y*(.42 if r.slot<2 else .96)
	return r.origin.lerp(r.focus,t)+spine*bow*sin(minf(t/.74,1.)*PI)*(1.-t)

static func advance(g,s,dt:float)->bool:
	var r:Trace=s.signature
	if g.down or g.phase_done or g.cut:return true
	if dt<=.0:return false
	if r.type==1:return _bloom(g,s,r,dt)
	if r.type==0 and not _enemy(s.who):return _finish(g,s)
	if r.type==2 and s.age<CHARGE:
		_flash(g,s,r)
		return false
	var delay:=CHARGE if r.type==2 else .0
	var t:float=(s.age-delay)/(r.span-delay)
	var end:=_star(g,s,r,t) if r.type==0 else r.origin.lerp(r.focus,t)
	if r.type==2 and not r.flashed:
		r.flashed=true
		g.sound.play("pulse",-5.,1.54)
		g.sound.play("magic",-6.,.66)
		if g.host.hud_shake:g.kick=maxf(g.kick,1.05)
	if _contact(g,s,r,end):return _finish(g,s)
	if r.type==2:
		g.fx.streak(r.origin,end,3.51,Color(r.ink,.69))
		g.fx.streak(r.origin,end,.81,IVORY)
		g.fx.orb(end,27.,r.ink,2)
	else:
		g.plumes.follow(g,s,s.p,end,dt)
		g.fx.streak(s.p,end,1.46,r.ink)
		if r.type==3:
			var wing:=r.frame.x*5.1
			g.fx.streak(end-wing,end+wing,1.29,r.ink)
		else:g.fx.orb(end,9.,r.ink,2)
	s.v=(end-s.p)/dt
	s.p=end
	if t>=1.12 or s.left<=.0:return _finish(g,s)
	return false
