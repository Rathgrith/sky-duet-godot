extends RefCounted
## Suzaku crosses the valley to defend a real supply point. One wingbeat
## has three answers: pass through the eye, knock out the site or break
## the caster. Only the flight through the eye turns the wheel back on her.
const Motion=preload("res://air/motion.gd")
const Evasion=preload("res://air/evasion.gd")
const Halo=preload("res://ground/phoenix/plumage.gd")
const WARNING:=4.2
const SWEEP:=19.
const RATE:=.325
const BANK:=1550
const SPAN:=TAU/3.
enum Phase {IDLE, INBOUND, SIGN, WHEEL, EXPOSED, CHASE, DONE}
var phase:=Phase.IDLE
var actor
var site
var visited:=[]
var hub:=Vector3.ZERO
var age:=.0
var turn:=.0
var safe:=.0
var hits:=0
var counters:=0
var casts:=0
var outcome:=""
var near:=false
var _next:=.0
var _entry:=.0
var _waiting:=-1.
var _redirected:=false
var _last:=Vector3.ZERO
var _eye_ready:=false
var art:=Halo.new()

func casting()->bool:
	return phase in [Phase.SIGN,Phase.WHEEL]

func live()->bool:
	return actor and actor.alive and not actor.retreat and phase!=Phase.DONE

func _open(u)->bool:
	return u and u.alive and not u.offline and not u.retreat

func _choose(g,again:bool):
	var best
	var rating:=INF
	var here:=Vector2(g.pos.x,g.pos.z)
	var course:=Vector2(g.velocity.x,g.velocity.z)
	var heading:=course.normalized()
	if heading==Vector2.ZERO:heading=Vector2(g.front.x,g.front.z).normalized()
	# The wheel takes about ten seconds to form. Score against where the
	# pilot will arrive, and favour the marked valley, not a building astern.
	var lead:=clampf(course.length()*11.,1870.,3230.)
	var ahead:=here+heading*lead
	var goal=g.target if _open(g.target) and not g.target.air else null
	var route:int=g.host.route.front() if g.host.route else -1
	for group in [g.ridge.pool.garages,g.ridge.camps,g.ridge.sites]:
		for u in group:
			if not _open(u) or u in visited:continue
			var where:=Vector2(u.pos.x,u.pos.z)
			var offset:=where-here
			var d:=offset.length()
			if d>5500. or d<620. and not again:continue
			var cost:=where.distance_to(ahead)+.25*absf(d-lead)
			if offset.dot(heading)<.0:cost+=1850.
			if u.site==route:cost-=420.
			if goal:
				cost+=minf(3600.,where.distance_to(Vector2(goal.pos.x,goal.pos.z)))*.34
				# A building already under fire often falls before the fly-in ends.
				if u==goal or goal.owner_==u:cost+=9000.
			if u.kind!="HANGAR":cost+=3500.
			if cost<rating:
				best=u
				rating=cost
	return best

func _set_site(g,unit):
	site=unit
	visited.append(unit)
	var base:Vector3=g.aim(site)
	hub=Vector3(base.x,maxf(site.pos.y+960.,base.y+335.),base.z)
	phase=Phase.INBOUND
	near=false
	age=.0
	_entry=atan2(hub.z-g.pos.z,hub.x-g.pos.x)
	outcome=""

func _enter(g,unit):
	_set_site(g,unit)
	var bearing:=Motion.bearing(-Vector3(hub.x,0.,hub.z))
	var at:=hub+Motion.direction(bearing+.58)*2750.+Vector3.UP*655.
	at.y=maxf(at.y,g.sky.height_at(at.x,at.z)+750.)
	actor=g.new_unit("GUARD",at,5,false,6)
	actor.name_="SUZAKU"
	actor.guard=217.
	actor.armor=actor.guard
	var exercise:bool=g.host.practice or g.rival.practice or g.host.intel.flight.active
	actor.health=550. if exercise else [620.,755.,970.][g.host.difficulty]
	actor.hp=actor.health
	actor.radius=26.
	actor.value=2550
	actor.cued=true
	actor.delay=3.6
	actor.body.get_meta("deck_finish").set_shader_parameter("phoenix",true)
	var yaw:=Motion.bearing(hub-at)
	Motion.enter(actor,yaw,-.08,301.,yaw,-1,6)
	actor.motion.stage="pursuit"
	if not g.sound.spoken:g.calls.once(g,"phoenixTrace")
	g.announced("SUZAKU    /    朱雀 →  "+site.name_,2.6)

func _offer(g):
	if g.host.assault==2 or g.rival.practice or g.host.intel.flight.active or g.host.practice:return
	if g.ridge.age<_next:return
	_next=g.ridge.age+.35
	var full:bool=g.host.assault==0
	if g.ridge.age<(74. if full else 31.) or g.ridge.points<g.quota*(.42 if full else .36) or g.ridge.points>=g.quota*.88:return
	if g.rival.active() or g.foreshadow.sector>=0 or g.ridge.express.route:return
	# A busy radio must not consume an entire encounter on the shorter
	# route. The aircraft can approach while another spell winds down.
	if _waiting<.0:_waiting=g.ridge.age
	if g.ridge.age-_waiting<3. and (g.sound.spoken or g.sound.duration>0. or g.sound.shout_time>.0 or g.ridge.storm.guiding or g.sigil.active):return
	var contact=_choose(g,false)
	if contact:_enter(g,contact)

func _over(g):
	phase=Phase.CHASE
	age=.0
	near=false
	outcome=""
	art.clear()
	site=null

func _sign(g):
	phase=Phase.SIGN
	age=.0
	turn=-_entry+.55
	near=true
	casts+=1
	_last=g.pos
	_eye_ready=false
	art.open(g,hub)
	g.calls.once(g,"phoenixWheel")
	g.sound.play("pulse",-7.,.81)

func _collapse(g,reason:String):
	art.clear()
	phase=Phase.EXPOSED
	age=.0
	near=false
	outcome=reason
	actor.delay=4.7
	actor.alert=.0
	g.sound.spoken.erase("phoenixWheel")
	if reason=="ground":
		g.announced("据点失守    /    朱雀失衡",1.7)
		g.hurt(actor,174.)
	elif reason=="break":
		g.announced("火翼消散    /    朱雀破防",1.6)

func _reverse(g):
	# Disable the field first. Both damage calls may run credit(), trigger
	# quota completion or remove the current selection on this frame.
	_collapse(g,"eye")
	counters+=1
	g.duo.charge(g,20.)
	g.sound.play("magic",-6.,1.16)
	g.calls.once(g,"phoenixEye")
	g.fx.burst(hub,88.)
	var start:int=g.score
	g.score+=BANK
	g.ridge.points+=BANK
	var depot=site
	if _open(depot):g.hurt(depot,1600.,true)
	if live():g.hurt(actor,245.)
	g.announced("火翼反转    /    据点过载   +%d"%(g.score-start),2.25)
	if g.ridge.points>=g.quota:g.invulnerable=maxf(1.,g.invulnerable)

func _touch(g,p:Vector3,a:float):
	var v:=p-hub
	var r:=Vector2(v.x,v.z).length()
	var reach:=Halo.EYE if not g.human else Halo.EYE+65.
	if r>reach+60. or absf(v.y)>reach+60.:_eye_ready=true
	if _eye_ready and v.length_squared()<=reach*reach and g.clear_path(hub,p):
		_reverse(g)
		return
	if r<Halo.INNER or r>Halo.OUTER or absf(v.y)>Halo.HEIGHT or safe>0.:return
	var angle:=atan2(-v.z,v.x)
	var origin:float=a-Halo.BEND*(r-Halo.INNER)
	var arc:=wrapf(angle-origin,-SPAN*.5,SPAN*.5)
	if absf(arc)*r>Halo.WIDTH:return
	if p.y<=g.sky.height_at(p.x,p.z) or not g.clear_path(Vector3(hub.x,p.y,hub.z),p):return
	var before:float=g.health
	g.damaged(7.,"FIELD",hub)
	if g.health<before:
		safe=2.5
		hits+=1

func _spin(g,dt:float):
	var t:float=minf(dt,SWEEP-age)
	var previous:=turn
	var distance:float=_last.distance_to(g.pos)
	turn+=RATE*t
	age+=t
	# Tight turns at high speed and low frame rates still cross the same
	# surface. Never trace a teleported player across the entire valley.
	if distance>1200.:
		_last=g.pos
		_eye_ready=false
	var slices:=clampi(ceili(maxf(t*45.,_last.distance_to(g.pos)/33.)),1,64)
	for i in slices:
		var k:=float(i+1)/float(slices)
		_touch(g,_last.lerp(g.pos,k),lerpf(previous,turn,k))
		if phase!=Phase.WHEEL or g.down:return
	_last=g.pos
	if age>=SWEEP:
		art.clear()
		var next=_choose(g,true) if casts<2 else null
		if next:_set_site(g,next)
		else:_over(g)

func advance(g,dt:float):
	if phase==Phase.DONE or dt<=.0:return
	if g.down or g.ridge.points>=g.quota or g.ridge.complete:
		close(g)
		return
	if phase==Phase.IDLE:
		_offer(g)
		return
	if not live():
		close(g)
		return
	if phase==Phase.CHASE:return
	if phase==Phase.EXPOSED:
		age+=dt
		if age>=5.:_over(g)
		return
	if not _open(site):
		_collapse(g,"ground")
		return
	if actor.guard<=.0:
		_collapse(g,"break")
		return
	near=g.pos.distance_squared_to(hub)<3500.*3500.
	if phase==Phase.INBOUND:
		age+=dt
		if age>28.:_over(g)
		elif not near and age>6. and not _redirected and (hub-g.pos).dot(g.velocity)<0.:
			var alternate=_choose(g,true)
			if alternate:
				_redirected=true
				_set_site(g,alternate)
				g.announced("朱雀转向    /    "+site.name_,1.8)
		elif age>=4.5 and actor.pos.distance_to(hub)<1450. and near and not g.ridge.pulse and not g.ridge.storm.guiding and not g.sigil.active and not g.rival.active() and g.foreshadow.sector<0 and not g.ridge.tandem.next and not g.ridge.express.route:_sign(g)
		return
	if phase==Phase.SIGN:
		age+=dt
		_last=g.pos
		if age>=WARNING:
			age=.0
			phase=Phase.WHEEL
			g.flourish.begin(g,4,actor)
			g.sound.play("lock",-10.,.8)
		return
	safe=maxf(.0,safe-dt)
	_spin(g,dt)

func close(g):
	if phase==Phase.DONE:return
	if actor and not actor.alive and g.ridge.points<g.quota and not g.down:
		g.sound.spoken.erase("phoenixWheel")
		g.calls.once(g,"phoenixDown")
	phase=Phase.DONE
	near=false
	site=null
	art.clear()

func priority(g)->bool:
	if not live() or not _open(site) or phase not in [Phase.INBOUND,Phase.SIGN,Phase.WHEEL]:return false
	if g.target==actor:
		g.ridge.focus(g,site)
	elif g.target!=site and not (g.target and (g.target.depot or g.target.owner_)):
		g.ridge.focus(g,actor)
	else:return false
	return true

func fly(g,u,dt:float):
	var chase:=phase in [Phase.CHASE,Phase.DONE]
	var slow:bool=phase==Phase.EXPOSED or u.armor_time>0.
	var goal:Vector3=g.pos+g.velocity*1.78
	var speed:=276.
	if u.retreat:
		goal=u.pos+(-u.body.basis.z+Vector3.UP*.24)*900.
	elif slow:
		goal=u.pos+Motion.direction(u.motion.yaw)*1650.
		speed=169.
	elif not chase:
		var drift:Vector3=u.pos-hub
		var angle:=atan2(-drift.z,drift.x)+.86
		goal=hub+Vector3(cos(angle)*910.,370.+85.*sin(g.time*.53),-sin(angle)*910.)
		speed=289. if phase==Phase.INBOUND else 225.
	else:
		Evasion.step(g,u,dt)
		if u.alert>0.:goal=u.pos+Motion.direction(u.motion.escape,u.motion.rise)*1500.
		elif g.pos.distance_to(u.pos)<1260.:goal=g.pos+u.body.basis.x*1180.+Vector3.UP*320.
	g.steer_plane(u,goal,dt,speed,.57 if slow else 1.53)
	u.motion.yaw=Motion.bearing(u.vel)
	u.motion.pitch=asin(clampf(u.vel.normalized().y,-1.,1.))
	if not slow and not u.retreat and not casting() and not g.ridge.express.active():g.cues.turn(g,u,dt)

func draw(g):
	if not live():return
	if casting():art.draw(g,self)
	elif phase==Phase.EXPOSED and outcome=="eye":art.reflect(g,self)

func warning(h,g):
	if not live() or g.map_open or g.cut or g.down or not site or g.ridge.tandem.next or g.ridge.express.active():return
	if phase not in [Phase.INBOUND,Phase.SIGN,Phase.WHEEL] or not near and age>4.:return
	if phase==Phase.INBOUND and age>4.2:return
	art.warning(h,g,self)
