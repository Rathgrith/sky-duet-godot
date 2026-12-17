extends RefCounted
## One frame of reference for the moving hull, exposed nodes and launch doors.
const Motion=preload("res://air/motion.gd")
const Door=preload("res://citadel/flight.gd")
const Lamps=preload("res://citadel/watch.gd")
const STATIONS=[Vector3(-461,122,151),Vector3(461,122,151),Vector3(-206,-78,136),Vector3(206,-78,136)]
var age:=0.
var open:=0.
var sink:=0.
var next:=0.
var elapsed:=0.
var phrase:=3
var down:=0
var lost:=false
var regroup:=false
var kill_score:=0
var watch:=[]
var seals:=[]
var escape:Array[Dictionary]=[]
var chain_log:Array[Dictionary]=[]
var center:=Vector3.ZERO
var yaw:=0.
var q:=Basis.IDENTITY
var hull
var lamps=Lamps.new()
var deck

func build(g,axis):
	center=Motion.local(g.pos,axis,0.,0.,3020. if g.human else 3340.)
	center.y=clampf(lerpf(4200.,g.pos.y,.54),2980.,5280.)
	yaw=axis
	q=Motion.attitude(yaw)
	var core=g.new_unit("FORTRESS",center)
	g.boss=core
	core.body.basis=q
	core.station=Vector3(0,28,211)
	core.vel=Motion.direction(axis)*32.
	core.radius=76.
	core.delay=randf_range(.9,3.3)
	core.name_="FORTRESS CORE"
	var art=core.body.get_node("FlyingShrine")
	art.scale=Vector3.ONE
	var short_route:bool=g.training_active()
	if short_route:
		g.drill.tune(g,core,2340.,290.)
		core.offline=true
	for j in (4 if short_route else 2):
		var side:=1 if j%2 else -1
		var hub=g.new_unit("SEAL",center,0,false,side,"lantern")
		hub.name_="PORT SEAL" if side<0 else "STBD SEAL"
		hub.socket=j
		hub.station=Vector3(-271 if side<0 else 277,19,126) if j<2 else Vector3(side*119.,94.,154.)
		if j<2:art.get_node("Port" if side<0 else "Starboard").position=hub.station
		else:hub.name_="UPPER L" if side<0 else "UPPER R"
		hub.hp=550.
		hub.health=hub.hp
		hub.armor=98.
		hub.guard=hub.armor
		hub.important=true
		hub.radius=44.
		hub.delay=randf_range(.9,3.3)
		if short_route:
			g.drill.tune(g,hub,567.,144.)
			hub.delay=3.1+1.27*j
			hub.cued=true
			hub.radius=43.
		seals.append(hub)
	for j in STATIONS.size():
		var u=g.new_unit("AA" if j<2 else "CIWS",center,0,false,signi(int(STATIONS[j].x)),"lantern")
		u.station=STATIONS[j]
		u.deck_id=j
		u.socket=j if short_route else j%2
		u.hp=134. if j<2 else 110.
		u.health=u.hp
		u.radius=31. if j<2 else 27.
		u.name_=("PORT " if u.site<0 else "STBD ")+u.kind
		watch.append(u)
	g.storm_pattern.reset(g)
	if short_route:next=4.9
	pose(g,0.)
	hull=preload("res://citadel/art/hull.gd").new()
	core.body.add_child(hull)
	hull.setup(g)
	deck=preload("res://citadel/pattern/lantern.gd").new()
	core.body.add_child(deck)
	deck.setup(g)
	g.target=core
	g.movie("fort",6.8,center,"SKY CITADEL    /    空中要塞")

func release(g):
	g.storm_pattern.clear(g)
	if lost and g.boss and is_instance_valid(g.boss.body): g.boss.body.queue_free()
	if escape: g.tracker.reset()
	for j in escape: j.jet.queue_free()
	escape.clear()
	regroup=false

func pose(g,dt:float):
	var core=g.boss
	core.pos=center-Vector3.UP*20.*sink*sink
	core.body.basis=q*Motion.attitude(0.,-sink*.078,-sink*.202)
	if lost: return
	for u in seals+watch:
		if not u.alive: continue
		var origin:Vector3=core.body.transform*u.station
		u.vel=(origin-u.pos)/dt if dt>0. else core.vel
		u.pos=origin
		u.body.basis=q

func advance(g,dt:float):
	age+=dt
	var course:=yaw+.154*sin(age*.22)
	q=Motion.attitude(course,sin(age*.27)*.031,.047*sin(age*.33))
	g.boss.vel=Motion.direction(course)*(21. if g.training_active() and g.drill.index==3 else 32.)
	g.boss.vel.y=10.*cos(age*.36)
	center+=g.boss.vel*dt
	if lost: sink+=dt
	pose(g,dt)
	if not lost:
		g.storm_pattern.tick(g,dt)
		lamps.tick(g,dt)
		for u in [g.boss]+seals:
			if u.alive and not u.offline: g.cues.mount(g,u,dt)
	hull.advance(g,dt)
	deck.advance(g,dt)

func deflect(g):
	if lost or not g.boss: return
	var d:Vector3=g.boss.body.to_local(g.pos)
	var x:=absf(d.x)
	if x>595. or d.z< -305. or d.z>221. or d.z< -279.+x*.59: return
	if d.z>(172. if x<179. else 140.-.125*(x-180.)): return
	var h:float=(108. if x<113. else 58. if x<360. else 34.)+12.
	if absf(d.y)>=h: return
	var side:=1. if d.y>=-12. else -1.
	g.pos.y+=side*(h-side*d.y)
	if g.human: g.pilot.position=g.pos
	else:
		g.hero.position=g.pos
		if not g.expert: g.control.pitch=lerpf(g.control.pitch,.40*side,.53)

func record(g,u,value:int):
	chain_log.push_front({"label":u.name_,"points":value,"at":g.time})
	if u.deck_id>=0:
		lamps.stop(g,u)
		if u.offline:
			g.fx.burst(u.pos,48)
			g.sound.play("explosion",-9,.96 if u.deck_id>=2 else .77)
		return
	if u.kind=="SEAL":
		down+=1
		g.calls.cracked=true
		if not g.training_active():g.storm_pattern.breach(g)
		for lamp in watch:
			if not lamp.alive or lamp.socket!=u.socket: continue
			lamp.offline=true
			lamp.fuse_left=.17 if lamp.deck_id>=2 else .38
			lamps.stop(g,lamp)
		if not g.target or g.target.offline:
			if g.boss.offline:
				g.target=null
				for next_seal in seals:
					if next_seal.alive:
						g.target=next_seal
						break
			else:g.target=g.boss
			g.lock=0.
		return
	lost=true
	kill_score=value
	g.message_time=0.
	g.hit_time=0.
	g.cues.reset(g)
	g.sound.spoken.clear()
	g.lock_warning=null
	g.flash=0.
	g.storm_pattern.clear(g)
	for other in watch+seals:
		if not other.alive: continue
		other.alive=false
		g.enemies.erase(other)
		other.body.queue_free()
	# Damage can arrive in the middle of the reverse projectile walk.
	for s in g.projectiles: s.left=0.
	g.incoming.clear()
	g.inbound.clear()
	g.launches.clear()
	g.target=null
	g.lock=0.
	g.invulnerable=maxf(g.invulnerable,3.)

func collapse(g,dt:float):
	sink=clampf(g.cut_duration-g.cut_left,0.,g.cut_duration)
	pose(g,0.)
	hull.advance(g,dt)
	deck.advance(g,dt)
	var t:float=sink/g.cut_duration
	var arc:float=t if g.host.hud_shake else .32+.34*t
	var aspect:float=g.cam.get_viewport().get_visible_rect().size.aspect()
	var eye:=Vector3(-376.+914.*arc,197.+260.*t,772.+586.*t)*clampf(1.52/aspect,1.,1.56)
	g.cam.position=center+q*eye
	g.cam.look_at(center+q*Vector3(0,27.-153.*t*t,0))
	g.cam.rotate_object_local(Vector3.BACK,.09-.15*t)
	g.cam.fov=43.+8.*t
	cast_visible(g,false)

func cast_visible(g,shown:bool):
	g.hero.visible=shown
	g.pilot.visible=shown
	for u in g.friends+g.enemies:
		if u.alive: u.body.visible=shown

func egress(g,dt:float):
	elapsed+=dt
	Door.advance(g,elapsed,escape)
