extends RefCounted
## One persistent flight per sortie. A command points at a live contact,
## never the player's selection slot or the next occupant of a site.
const Pass=preload("res://air/wing_pass.gd")
const M=preload("res://air/motion.gd")
const SLOTS=[Vector3(39,6,-76),Vector3(91,18,-154),Vector3(54,14,82),Vector3(111,32,166)]
var wing:Dictionary={}
var horizon:=Basis.IDENTITY
var command:=0
var target
var clock:=0.
var cruise:=190.
var boost:=378.

func setup(g):
	wing.clear()
	command=0
	g.order=0
	target=null
	clock=g.duo.simulation_time
	cruise=g.duo.CRUISE[g.host.plane]
	boost=g.control.BOOST[g.host.plane]
	var yaw:=M.bearing(g.front)
	for u in g.friends:
		if u.kind!="FALCON" or not u.alive:continue
		var i:int=u.site
		var pair:=i>>1
		var side:=1. if i%2 else -1.
		u.body.basis=M.attitude(yaw)
		u.pos=g.pos+u.body.basis*(g.WING[pair]*Vector3(side,1.,1.))
		u.vel=-u.body.basis.z*cruise
		wing[i]={"pair":pair,"side":side,"yaw":yaw,"pitch":0.,"bank":0.,
			"rate":0.,"phase":"","focus":null,"review":0.,"offset":0.,"break_until":0.,
			"under_fire":0.,"probe_at":0.,"floor_y":0.,"last":-INF,"shoot":.86+i*.253,
			"gun_ready":0.,"gun_at":-INF,"gun_side":side,"burst":{},"fire":0.,
			"thanks_at":-INF,"salute":{},"hit":-INF}

func _returning(g)->bool:
	return g.down or g.phase_done or g.air.pending or g.bastion.regroup or g.bastion.lost or g.ridge.complete

func _active(g)->bool:
	for u in g.friends:
		if u.kind=="FALCON" and u.alive:return true
	return false

func issue(g,mode:int)->bool:
	if mode<0 or mode>2 or not _active(g):return false
	var contact=g.target if mode==2 else null
	if mode==2 and (_returning(g) or not _present(g,contact)):return false
	if command==mode and target==contact:return true
	command=mode
	g.order=mode
	target=contact
	for u in g.friends:
		if u.kind!="FALCON" or not u.alive:continue
		var a:Dictionary=wing[u.site]
		a.focus=target
		a.review=0.
		a.break_until=0.
		a.burst={}
		if target:
			# Changing contacts can't bypass the previous release cooldown.
			a.shoot=maxf(.22+u.site*.107,a.last+2.5-g.duo.simulation_time)
	return true

func _present(g,u)->bool:
	return u!=null and u.alive and not u.offline and not u.retreat and u in g.enemies

func _choose(g,u,a:Dictionary):
	var best
	var floor_cost:=INF
	for e in g.enemies:
		if not e.alive or e.retreat or e.offline or e.kind=="CROWN" and e==g.boss or e.hp<=1.: continue
		var point:Vector3=g.aim(e)
		var range2:=point.distance_squared_to(g.pos)
		if range2>3420.*3420.: continue
		var cost:=point.distance_to(u.pos)+.35*sqrt(range2)
		if e.aux: cost-=2300.
		if e==g.target and a.pair==0: cost-=1050.
		if e.drain or e.stream or e.kind=="RELAY": cost-=420.
		for f in g.friends:
			if f==u or not f.alive or f.kind!="FALCON" or f.site%2: continue
			if wing[f.site].focus==e: cost+=1220.
		if cost<floor_cost:
			best=e
			floor_cost=cost
	return best

# Resolve all pair assignments before moving any aircraft. Surviving
# wingmen without a leader choose independently and retain their slots.
func tick(g,dt:float):
	clock=g.duo.simulation_time
	if dt<=0.:return
	if not _active(g):
		target=null
		command=0
		g.order=0
		return
	horizon=M.attitude(M.bearing(g.front),asin(clampf(g.front.y,-1.,1.)))
	var returning:=_returning(g)
	if command==2 and (returning or not _present(g,target)):issue(g,0)
	for u in g.friends:
		if u.kind!="FALCON" or not u.alive:continue
		var a:Dictionary=wing[u.site]
		a.shoot-=dt
		a.fire=maxf(0.,a.fire-4.*dt)
		if returning or command==1:
			a.focus=null
			a.review=0.
			a.break_until=0.
			a.burst={}
			continue
		if command==2:continue
		var lead=wing.get(u.site-1) if u.site%2 else null
		if lead and g.friends.any(func(f):return f.alive and f.kind=="FALCON" and f.site==u.site-1):
			a.focus=lead.focus
		elif clock>=a.review or a.focus and not _present(g,a.focus):
			a.focus=_choose(g,u,a)
			a.offset=16.*sin(clock+a.pair)
			a.review=clock+(2.3+randf()*1.7 if a.focus else .3)

func _course(g,u,a:Dictionary)->Vector3:
	var side:float=a.side
	var pair:int=a.pair
	var beat:float=clock*(.48+pair*.053)+pair*2.27
	var forming:=_returning(g)
	if not forming:
		if a.under_fire>clock:
			if a.phase!="evade":a.escape=a.yaw+side*1.23
			a.phase="evade"
			return M.direction(a.escape,.46)*boost
		if u==g.rescue.wing and command!=1:
			a.phase="run"
			return g.rescue.run_in(g)
		var flyby=Pass.course(g,u,a,horizon,clock)
		if flyby!=null:return flyby
	var e=a.focus
	if e and (command==2 or pair>0 and g.aim(e).distance_squared_to(g.pos)<2950.*2950.):
		var point:Vector3=g.aim(e)
		var d:=point.distance_to(u.pos)
		var ground:bool=g.mission==1 and not e.air
		if a.break_until<=clock and d<(416. if ground else 238.):
			a.break_until=clock+1.4+.18*pair
			a.exit=a.yaw+side*.64
		if a.break_until>clock:
			a.phase="break"
			return M.direction(a.exit,.21+.08*pair)*cruise*1.4
		a.phase="engage"
		var delta:Vector3=point-u.pos+e.vel*minf(.78,d/980.)
		delta+=Vector3(cos(a.yaw),0.,sin(a.yaw))*side*(62.+pair*33.+a.offset)
		delta.y+=165.+38.*pair if ground else side*38.+pair*22.
		return delta.normalized()*cruise*(.88+1.04*smoothstep(350.,1840.,d))
	if pair==0 or command==1 or forming:
		a.phase="form"
		var slot:Vector3=SLOTS[pair]
		slot.x=side*(slot.x+cos(beat)*4.)*(1.8 if g.human else 1.)
		slot.y+=sin(beat*1.6+u.site)*4.
		slot.z-=9.*cos(beat*.8+u.site)
		return (horizon*slot+g.pos-u.pos)*1.45+g.velocity
	a.phase="patrol"
	var radius:=pair*206.+111.
	var travel:=beat*.783+side*.43
	var offset:=Vector3(side*radius*cos(travel),cos(travel*1.76+side)*91.*pair,-420.+radius*sin(travel))
	return horizon*offset+g.pos-u.pos+g.velocity*.74

func _low_pass(g,u,a:Dictionary,pitch:float)->float:
	if u.pos.y+minf(0.,u.vel.y)*2.2>2490.: return pitch
	if clock>=a.probe_at:
		a.probe_at=clock+.115+u.site*.004
		a.floor_y=0.
		for i in (25 if command==1 else 13):
			var t:=i*(.085 if command==1 else .17)
			var p:Vector3=u.pos+u.vel*t
			var h:=maxf(g.sky.water_level,g.sky.height_at(p.x,p.z))
			a.floor_y=maxf(a.floor_y,h+44.-42.*maxf(0.,t-1.))
	var available:float=u.pos.y-a.floor_y+minf(u.vel.y,0.)*.54
	return maxf(pitch,clampf(-available/maxf(72.,u.vel.length()*.56),-1.,.98))

func _steer(g,u,a:Dictionary,course:Vector3,dt:float):
	var close:bool=a.pair==0 or command==1
	var limit:=(1.92 if close else 1.57)*clampf(232./maxf(1.,u.vel.length()),.64,1.1)
	var error:=wrapf(M.bearing(course)-a.yaw,-PI,PI)
	var side:=signf(error)
	if absf(error)>3.: side=signf(a.rate) if a.rate else a.side
	var turn:=side*minf(limit,absf(error)*3.1)
	a.rate=lerpf(a.rate,turn,1.-exp(-6.*dt))
	a.yaw+=a.rate*dt
	var pitch:=atan2(course.y,Vector2(course.x,course.z).length())
	pitch=_low_pass(g,u,a,clampf(pitch,-1.,1.))
	if u.pos.y>6630.: pitch=lerpf(pitch,-.56,smoothstep(6630.,7040.,u.pos.y))
	var rise:=clampf((pitch-a.pitch)*3.5,-limit,limit)
	a.pitch+=rise*dt
	a.bank=lerpf(a.bank,-1.16*a.rate/limit,1.-exp(-5.8*dt))
	var demand:=clampf(course.length(),98. if close else 121.,boost*(1.2 if close else 1.06))
	M.fly(u,M.direction(a.yaw,a.pitch),dt,a.bank,cruise,demand,Vector2(a.rate,rise).length()/limit,2.33,9.)
	u.body.basis=M.attitude(a.yaw,a.pitch,a.bank)
	g.animate_traffic(u,dt,a.bank,u.vel.length()>cruise*1.28)

func _support(g,u,a:Dictionary):
	var e=a.focus
	if not e or not e.alive or e.offline or e.retreat or command==1 or e.hp<=1. and not e.aux or a.phase in ["evade","run","break"]:
		a.burst={}
		return
	var point:Vector3=g.aim(e)
	var delta:Vector3=point-u.pos
	var distance:=delta.length()
	var facing:=delta.normalized().dot(u.vel.normalized())
	var attack:=command==2
	var ground:bool=g.mission==1 and not e.air
	var amount:float=1.45 if a.pair==0 else .76
	if e.aux:amount=27. if attack else 17.7
	elif attack:amount=21. if e.armor>0. else 3. if ground and e.kind!="CORE" else 7.
	if distance<1120. and facing>.67:_burst(g,u,a,e,point,amount)
	else:a.burst={}
	if a.shoot>0. or distance>2710. or facing<.19:return
	a.last=clock
	a.fire=1.
	var stagger:float=.17*((u.site*3)%8) if ground else 1.37*randf()
	a.shoot=(2.55 if attack else 2.48 if e.aux else 4.65)+stagger
	var origin:Vector3=u.pos+u.body.basis*Vector3(3.93*a.side,-.91,.72)
	g.launch_shot(origin,delta,e,"MSL",1,amount)
	var shot=g.projectiles.back()
	shot.v=delta.normalized()*1680.
	shot.color=Color("50f9ff")
	shot.left=3.41
	shot.radius=2.47

func _burst(g,u,a:Dictionary,e,point:Vector3,amount:float):
	if a.burst.get("target")!=e:
		a.burst={}
		if clock<a.gun_ready: return
		var at:float=clock+.037*((u.site*3)%8)
		a.burst={"target":e,"at":at,"seq":0}
		a.gun_ready=at+(2.54 if command==2 else 2.77 if e.aux else 4.29)+a.pair*.137
	var b:Dictionary=a.burst
	if clock<b.at: return
	var side:float=-a.side if b.seq%2 else a.side
	var origin:Vector3=u.pos+u.body.basis*Vector3(side*.86,.03,-5.7)
	g.launch_shot(origin,point-origin,e,"AA",1,amount*.015)
	var shot=g.projectiles.back()
	shot.v=shot.v.normalized()*2450.
	shot.left=.54
	shot.color=Color("b8faff")
	shot.radius=.61
	a.gun_at=clock
	a.gun_side=side
	b.at+=.082
	b.seq+=1
	if b.seq==4: a.burst={}

func step(g,u,dt:float):
	if dt<=0. or not u.alive:return
	var a:Dictionary=wing[u.site]
	_steer(g,u,a,_course(g,u,a),dt)
	_support(g,u,a)

# Wing shots follow the support path in the original, without the
# acceleration profile used by the player's standard shots.
func amend(g,s,dt:float,live:bool):
	if not live or s.who.retreat or _returning(g):
		s.left=0.
		return
	if not s.guided:return
	var delta:Vector3=g.aim(s.who)-s.p
	var distance:=delta.length()
	var goal:Vector3=(delta+s.who.vel*minf(.29,distance/1680.*.55)).normalized()
	var bend:=7.+24.*(1.-smoothstep(50.,240.,distance))
	s.v=s.v.normalized().lerp(goal,1.-exp(-dt*bend)).normalized()*1680.

func hit(g,s):
	var u=s.who
	if not u or not u.alive or not u in g.friends or _returning(g):return
	var a:Dictionary=wing[u.site]
	a.under_fire=clock+1.2
	a.fire=.84
	if clock-a.hit<.38:return
	a.hit=clock
	u.hit_at=g.time
	var before:float=u.hp
	var amount:=55. if s.guided else 12. if s.ground_stream or s.deck_id>=0 else 22.
	g.hurt(u,amount*(.72 if g.host.difficulty==0 else 1.),false,false)
	if u.hp>0.:
		g.wing_wreck.hit(g,u)
		if before>50. and u.hp<=50.:g.wing_notice(u,false)

func lost(g,u):
	if wing.has(u.site):
		var a:Dictionary=wing[u.site]
		a.focus=null
		a.burst={}
	for e in g.enemies:
		if e.motion.get("partner")==u:e.motion.partner=null
		if e.stream.get("ally")==u:e.stream={}
	for s in g.projectiles:
		if s.who==u:s.left=0.
	g.ridge.pressure.until=-1.
	if not _active(g):
		target=null
		command=0
		g.order=0

func thanks(g,u):
	if not wing.has(u.site):return
	var a:Dictionary=wing[u.site]
	a.thanks_at=g.duo.simulation_time
	a.break_until=0.
	a.salute={}
