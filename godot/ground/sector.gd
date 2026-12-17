extends RefCounted
## The objective counts only casualties credited in this sortie. Personal
## bonuses (including a successful dodge) belong to the results screen.
const Pool=preload("res://ground/motor_pool.gd")
const Cords=preload("res://ground/links.gd")
const Pressure=preload("res://ground/pressure.gd")
var points:=0
var relays:=0
var bases:=0
var chains:=0
var air_kills:=0
var ground_kills:=0
var age:=0.
var complete:=false
var clear_left:=0.
var pulse:Dictionary={}
var next:=1.8
var wave:MeshInstance3D
var garrison:Node3D
var sites:=[]
var camps:=[]
var chain_log:Array[Dictionary]=[]
var fuses:=[]
var kill_unit
var kill_score:=0
var pool=Pool.new()
var river:Node3D
var tandem=preload("res://ground/river/tandem.gd").new()
var surfaces=preload("res://ground/surfaces.gd").new()
var pressure=Pressure.new()
var lark=preload("res://ground/lark.gd").new()
var express=preload("res://express/crossing.gd").new()
var phoenix=preload("res://ground/phoenix/suzaku.gd").new()
var storm=preload("res://ground/raiju.gd").new()
var announced_at:=-2.
var streak:=0

func reward(g)->int:
	var variant:int=g.host.assault
	var left:=maxf(0.,[600.,230.,92.][variant]-g.time)
	var tally:float=g.health*21.+left*13.
	return roundi(tally*[.8,1.,1.5][g.host.difficulty]/10.)*10

func grade(g)->String:
	if not g.victory: return "D"
	var t:float=g.time
	var hp:float=g.health
	match g.host.assault:
		0: return "S" if t<550. and hp>62. else "A" if hp>38. and t<700. else "B" if hp>15. else "C"
		2: return "S" if t<72. and hp>80. else "A" if hp>56. and t<110. else "B" if hp>25. else "C"
	return "S" if t<230.*.72 and hp>65. else "A" if hp>42. and t<230. else "B" if hp>20. else "C"

func setup(g):
	for u in g.enemies:
		if u.kind=="CORE": sites.append(u)
		elif u.kind=="RELAY": camps.append(u)
		elif u.kind=="HANGAR": pool.garages.append(u)
	pressure.setup(g)
	river=preload("res://ground/river/flotilla.gd").new()
	g.add_child(river)
	river.setup(g)
	wave=Cords.make_wave(g)
	g.ridge_fall=preload("res://ground/fall/finale.gd").new()
	g.add_child(g.ridge_fall)
	g.ridge_fall.setup(g)
	surfaces.setup(g)
	garrison=preload("res://ground/posts/garrison.gd").new()
	g.add_child(garrison)
	garrison.setup(g)

func source(u):
	if not u or not u.alive or u.offline or u.retreat or complete: return null
	var root=u.depot if u.depot else u.owner_
	return root if root and root.alive and not root.offline else null

func children_of(g,u):
	return g.enemies.filter(func(child):return child.alive and not child.offline and child.owner_==u and u!=null)

func _rank(u)->int:
	var category:=0
	if u.air: category=1
	elif u.kind=="RELAY": category=2
	elif u.owner_: category=3 if u.owner_.kind=="CORE" else 4
	elif u.kind=="HANGAR": category=5+2*(u.yard%2)
	elif u.depot: category=6+2*(u.depot.yard%2)
	elif u.sail: category=10
	elif u.kind!="CORE": category=9
	return u.site*20+category

func focus(g,u):
	if g.target==u: return
	g.target=u
	g.lock=0.
	g.scan=0.
	g.duo.focus(u)

func _live(u)->bool:
	return u and u.alive and not u.offline and not u.retreat

# Manual taps cycle the whole patrol. Automatic selection after a kill
# only follows the group when another contact is ahead on this pass.
func _patrol(g,group:Array,automatic:bool):
	var ranked:=[]
	for u in group:
		if not _live(u):continue
		var delta:Vector3=g.aim(u)-g.pos
		var d:=delta.length()
		var ahead:=delta.normalized().dot(g.front)
		if automatic and (d>3650. or ahead<.24):continue
		var cost:=d+2450.*(1.-ahead)+(3600. if ahead<0. else 0.)
		ranked.append([cost,u.slot,u])
	if not ranked:return null
	return _cycle(g,ranked)

func _cycle(g,roster:Array):
	roster.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1])
	for i in roster.size():
		if roster[i][2]==g.target:return roster[(i+1)%roster.size()][2]
	return roster[0][2]

func select(g,required:bool,group:String):
	if complete: return
	if group in ["aa","sea"]:
		var contact=_patrol(g,g.patrol if group=="sea" else g.terrain_units,false)
		if contact:focus(g,contact)
		return
	if required:
		if tandem.priority(g) or phoenix.priority(g):return
		var parent=source(g.target)
		if parent:
			focus(g,parent)
			g.announced(("增援车库" if parent.kind=="HANGAR" else "所属中继" if parent.kind=="RELAY" else "所属核心")+"    /    "+parent.name_,.85)
			return
	var roster=[]
	for u in g.enemies:
		if not u.alive or u.offline or u.retreat or required and not g.objective(u): continue
		var rank:float=g.pos.distance_squared_to(g.aim(u)) if required else _rank(u)
		roster.append([rank,u.slot,u])
	if roster:focus(g,_cycle(g,roster))

func _vehicle(g,garage):
	var best
	var cost:=INF
	for u in g.enemies:
		if u.depot!=garage or not _live(u):continue
		var delta:Vector3=g.aim(u)-g.pos
		var d:=delta.length()
		var ahead:=delta.normalized().dot(g.front)
		if d>2950. or ahead<.21:continue
		var rating:=d+1070.*(1.-ahead)
		if rating<cost:
			cost=rating
			best=u
	return best

func _relay(g):
	var best
	var cost:=INF
	for u in camps:
		if not _live(u):continue
		var delta:Vector3=g.aim(u)-g.pos
		var d:=delta.length()
		var rating:=d+(1.-delta.dot(g.front)/maxf(1.,d))*minf(1500.,d*.75)
		if rating<cost:
			cost=rating
			best=u
	return best

# Only invoked when a lock is lost. A manual selection survives kills
# elsewhere, including the timed explosions from a previously hit tower.
func acquire(g):
	_fallback(g)
	if not complete and points<g.quota:
		# Explicitly plotted sites and standard-mode route navigation own
		# the steering solution. An automatic combat lock never changes them.
		if g.target and g.target.site in g.host.route:
			g.selection.pinned=g.target
		elif g.target and not g.expert and not g.human and g.target.kind in ["CORE","RELAY"]:
			# Let a pilot who detaches from this approach reacquire close contacts.
			g.selection.pinned=null
		else:g.selection.assist(g,g.target)

func _fallback(g):
	if complete or points>=g.quota:
		focus(g,null)
		return
	for i in g.host.route:
		if i>=0 and i<sites.size() and _live(sites[i]):
			focus(g,sites[i])
			return
	var last=g.target
	if last and not last.alive:
		var contact
		if last.sail:contact=_patrol(g,g.patrol,true)
		elif last in g.terrain_units:contact=_patrol(g,g.terrain_units,true)
		elif last.depot or last.kind=="HANGAR":contact=_vehicle(g,last.depot if last.depot else last)
		if contact:
			focus(g,contact)
			return
	var relay=_relay(g)
	var nearest:=INF
	var best
	var cost:=INF
	var penalty:=192. if g.human else 1020.
	for site in sites:
		if not _live(site):continue
		var delta:Vector3=g.aim(site)-g.pos
		var d:=delta.length()
		nearest=minf(nearest,d)
		var rating:=d+(1.-delta.normalized().dot(g.front))*penalty
		if rating<cost:
			cost=rating
			best=site
	if relay and (not best or g.pos.distance_to(g.aim(relay))<minf(nearest,2350.)):
		focus(g,relay)
		return
	if not best:
		# All towers and field relays have fallen. Continue with remaining
		# secondary objectives before the independent patrols.
		for u in g.enemies:
			if not _live(u):continue
			var delta:Vector3=g.aim(u)-g.pos
			var rating:=delta.length()+(1.-delta.normalized().dot(g.front))*penalty
			if u.sail or u in g.terrain_units:rating+=3000.
			if rating<cost:
				cost=rating
				best=u
	focus(g,best)

func _disconnect(g,root):
	var posts=children_of(g,root)
	var tower:bool=root.kind=="CORE"
	if tower:
		posts.sort_custom(func(a,b):return a.pos.distance_squared_to(root.pos)<b.pos.distance_squared_to(root.pos))
	var start:=0.
	for i in posts.size():
		var post=posts[i]
		var delay:float=.29+.31*i if tower else .20+.18*i
		post.offline=true
		post.stream={}
		post.flash=0.
		post.fuse_left=delay
		pressure.cancel(g,post)
		fuses.append({"unit":post,"origin":g.aim(root),"span":delay-start})
		start=delay
	if posts: g.calls.chain=true
	if pulse and pulse.site==root:
		pulse={}
		wave.hide()
		next=1.35
		g.announced("发光结界已消散",1.15)

func credit(g,u,chain:bool,paid:int):
	points+=paid
	pressure.cancel(g,u)
	if u==lark.pilot:lark.drop(g)
	if u==phoenix.actor:phoenix.close(g)
	if u==storm.ace:
		storm.cancel(g)
		g.calls.once(g,"stormEnd")
	if u.sail:river.loss(u,age)
	if u.kind=="CORE":
		bases+=1
		g.host.route.erase(u.site)
	else:
		if u.air: air_kills+=1
		else: ground_kills+=1
		if u.kind=="RELAY": relays+=1
	if u.kind in ["CORE","RELAY"]:
		_disconnect(g,u)
		if u.kind=="CORE" and u.site==3:
			kill_unit=u
			kill_score=paid
	elif u.depot or u.kind=="HANGAR": pool.loss(g,u,age)
	if chain: chains+=1
	chain_log.push_front({"label":u.name_,"at":g.time,"points":paid,"unit":u,"chain":chain})
	if chain_log.size()>16:chain_log.pop_back()
	if not chain or g.time-announced_at>1.35: streak=0
	streak+=paid
	announced_at=g.time
	if chain:
		g.feedback="CHAIN  ×%d    +%d"%[chains,streak]
		g.hit_time=1.25
		g.fx.burst(g.aim(u),34.)
		g.sound.play("explosion",-9.,.88+.07*(chains%4))
	if points>=g.quota:
		# The quota can be paid midway through the projectile list. Protect
		# the remaining hits without clearing that list during iteration.
		g.invulnerable=maxf(1.,g.invulnerable)
		g.host.route.clear()
		focus(g,null)
	elif not _live(g.target):acquire(g)

func _fuse(g,dt:float):
	var due=[]
	for line in fuses:
		var u=line.unit
		u.fuse_left-=dt
		if u.fuse_left<.000001: due.append(line)
	due.sort_custom(func(a,b):return a.unit.fuse_left<b.unit.fuse_left)
	for line in due:
		var u=line.unit
		fuses.erase(line)
		u.fuse_left=0.
		if u.alive: g.destroy(u,true)

func _secure(g):
	express.secure(g)
	lark.retire()
	tandem.clear()
	phoenix.close(g)
	storm.retire(g)
	complete=true
	pulse={}
	wave.hide()
	g.phase_done=true
	g.host.route.clear()
	g.resupply.clear()
	g.projectiles.clear()
	g.launches.clear()
	g.incoming.clear()
	g.inbound.clear()
	g.flash=0.
	g.beam_focus=null
	g.threat=0.
	g.lock_warning=null
	g.cues.reset(g)
	g.sigil._clear()
	g.invulnerable=maxf(3.,g.invulnerable)
	for u in g.enemies:
		u.stream={}
		u.offline=not u.air
		u.retreat=u.air
	focus(g,null)
	g.calls.pending.clear()
	g.sound.spoken.clear()
	clear_left=maxf(3.,g.sound.duration+3.)
	g.announced("山脊达标    /    AREA CLEAR",3.)

func _ripple(g,dt:float):
	var eye:=Vector2(g.pos.x,g.pos.z)
	if pulse:
		var info=pulse
		var left:float=info.time
		info.time-=dt
		var u=info.site
		var inside:bool=eye.distance_to(Vector2(u.pos.x,u.pos.z))<1660.
		var danger:=absf(g.pos.y-info.y)<112.
		if info.time>0.:
			if inside and danger and info.time<1.51 and ceili(info.time*2.)<ceili(left*2.):
				g.sound.play("danger",-12,1.18)
			return
		if inside and danger: g.damaged(10.)
		elif inside and g.pos.y<=2450.:
			g.bonus+=320
			g.duo.charge(g,8.)
			g.announced("躲过绯色波纹    +320",1.4)
		g.fx.burst(g.aim(u),32.)
		g.sound.play("explosion",-12,.67)
		pulse={}
		next=3.2/[.82,1.,1.24][g.host.difficulty]
		return
	if g.pos.y>2450. or g.sigil.active: return
	var nearest
	var best:=1660.
	for u in sites:
		if not u.alive: continue
		var d:=eye.distance_to(Vector2(u.pos.x,u.pos.z))
		if d<best:
			nearest=u
			best=d
	if not nearest: return
	next-=dt
	if next>0.: return
	var seconds:=2.9 if nearest.site==3 else 3.55
	pulse={"site":nearest,"time":seconds,"duration":seconds,"y":clampf(g.pos.y,1580.,2350.)}
	g.sound.play("lock",-11.,.73)

func tick(g,dt:float):
	age+=dt
	express._clock(g)
	_fuse(g,dt)
	if points<g.quota and not express.solo:
		tandem.advance(g,dt)
		if not express.active():phoenix.advance(g,dt)
		elif phoenix.casting():phoenix._over(g)
	if points<g.quota:express.advance(g,dt)
	if points>=g.quota:
		if not complete: _secure(g)
		else: clear_left-=dt
		if clear_left<=0. and not fuses:
			g.ended(true,"战果达标    /    全队返航")
		return
	if express.solo or g.cut:return
	pool.advance(g,age)
	if points>=g.quota*.5 and not g.check_half:
		g.check_half=true
		g.sound.song("escort")
	if points>=g.quota*.81:g.sound.score.cue(g.sound,3)
	elif not g.check_half and (points>=g.quota*.12 or g.calls.chain):g.sound.score.cue(g.sound,1)
	if express.active():return
	g.scramble.update(g,dt)
	if g.host.assault!=2:lark.tick(g,dt)
	if phoenix.casting() and phoenix.near:return
	storm.tick(g,dt)
	if not storm.guiding and g.foreshadow.sector!=1:_ripple(g,dt)

func render(g,dt:float):
	river.advance(g)
	lark.render(g)
	phoenix.draw(g)
	storm.render(g)
	Cords.display(g,self)
	g.ridge_fall.advance(g,dt)
	garrison.advance(g,dt)
