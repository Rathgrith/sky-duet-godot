extends RefCounted
## Short encounters run inside the mission's own airspace, using the same
## enemy actors, flight model, objective interactions and damage handlers.
const Index=preload("res://intel/index.gd")
const EXPRESS=preload("res://express/crossing.gd").IDS
const Motion=preload("res://air/motion.gd")
var key:String
var marked:Array=[]
var active:=false
var clock:=0.
var limit:=0.
var grade:=""
var summary:=""
var improved:=false
var hits:=0
var resolved:=false
var breakwing
var reversal:=0.

func launch(a,id:String):
	active=true
	key=id
	clock=0.
	grade=""
	hits=0
	improved=false
	resolved=false
	marked.clear()
	breakwing=null
	reversal=0.
	if id=="BREAKWING":breakwing=preload("res://intel/breakwing.gd").new()
	limit=maxf(50.,Index.FILES[id][5]*2.55)
	if id in Index.SPECIAL:limit=64.
	if id in EXPRESS or id in ["IBIS","OWL"]:limit=28.
	if id in Index.FAIRIES:limit=14.
	if breakwing:limit=15.
	if id=="RAIDER":limit=9.
	if id=="SHUTTER":limit=22.
	if id=="SUZAKU":limit=17.
	if id=="OSPREY":limit=26.
	if id in Index.RIME or id in ["ECHO","PRISM"]:limit=maxf(limit,90.)
	a.mission=Index.SECTORS[Index.ROSTER.map(func(row):return row.has(id)).find(true)]
	a.assault=1
	a.immediate=true
	a.practice=true
	a.training=false
	a.start_at={"SENTRY":2,"GUARD":3,"IBIS":3,"OWL":3,"KNIGHT":5,"CROWN":7,"BREAKWING":7}.get(id,0)
	a.launch()

func align(g,p:Vector3,goal:Vector3):
	g.pos=p
	g.pos.y=maxf(p.y,g.sky.height_at(p.x,p.z)+600.)
	var yaw:=Motion.bearing(goal-g.pos)
	var basis:=Motion.attitude(yaw)
	g.front=-basis.z
	g.velocity=g.front*g.speed
	g.up=basis.y
	g.hero.transform=Transform3D(basis,g.pos)
	g.duo.pod_rotation=basis
	g.pilot.position=g.hero.to_global(g.duo.offset)
	g.pilot.basis=basis
	g.rider.basis=basis
	g.control.reset(g)
	for u in g.friends:
		if not u.alive or u.kind!="FALCON":continue
		u.pos=g.pos+basis*(g.WING[u.site/2]*Vector3(-1 if u.site%2==0 else 1,1,1))
		u.body.basis=basis
		u.vel=g.velocity
	g.orders.setup(g)
	g.camera_reset=true
	g.camera_view(0.)

func focus(g,u):
	if not u or not u.alive:return
	g.target=u
	g.selection.pinned=u
	g.duo.focus(u)

func _struck(_kind:String,_source:Vector3,loss:float,_human:bool):
	if loss>0.:hits+=1

func setup(g):
	if g.cut:g.skip()
	g.struck.connect(_struck)
	# A scored duel must never be won by unattended escort fire.
	for u in g.friends.duplicate():
		if u.kind!="FALCON":continue
		g.friends.erase(u)
		u.alive=false
		u.body.queue_free()
	g.orders.setup(g)
	g.calls.pending.clear()
	g.sound.silence()
	g.calls.seen.clear()
	g.target=null
	g.selection.clear()
	g.selection.pinned=null
	g.duo.focus(null)
	g.stage_time=0.
	g.message_time=0.
	g.fx.begin()
	var optional:=Index.SPECIAL.find(key)
	if optional>=0 or key in Index.FAIRIES:
		# Keep the environment but no ordinary waves, escorts or score gates.
		for u in g.enemies.duplicate():
			if g.mission==4:g.solstice._retire(g,u)
			elif g.mission==1:u.offline=true
			else:
				u.alive=false
				g.enemies.erase(u)
				u.body.queue_free()
		if g.mission==3:g.ferry.skuas.clear()
		if g.mission==4:
			g.solstice.runs.clear()
			g.solstice.wing.clear()
		g.calls.spell_preview=true
		if optional>=0:
			g.rival.train(g,optional)
			marked.append(g.rival.actor)
		else:_fairy(g)
		g.invulnerable=1.65
		g.fx.finish(.016)
		return
	match g.mission:
		0:
			if breakwing:breakwing.stage(g,marked)
			elif key=="RAIDER":_raider(g)
			elif key in ["IBIS","OWL"]:
				g.phase=3 if key=="IBIS" else 4
				g.part=1
				g.calls.spell_preview=true
				g.air.deploy(g)
				marked.append(g.air.vault.actor)
			elif key in ["PEREGRINE","SENTRY","GUARD"]:
				g.part={"PEREGRINE":3,"SENTRY":1,"GUARD":2}[key]
				g.air.deploy(g)
				if g.cut:g.skip()
			for u in g.enemies:
				if not breakwing and u.alive and u.important and not g.air.vault and u.site<(2 if key=="KNIGHT" else 1):marked.append(u)
		1:
			g.scramble.next_time=1000.
			g.ridge.next=1000.
			if key=="SUZAKU":_suzaku(g)
			elif key in EXPRESS:
				for u in g.enemies:u.offline=true
				g.calls.spell_preview=true
				var train=g.ridge.express
				align(g,train.START+Vector3(-1840.,760.,460.),train.START+Vector3(830.,720.,0.))
				train.exercise(g,int(key=="MAGPIE"))
				marked.append(train.actor)
			elif key=="LARK":
				var site:Vector3=g.sky.bases[0]
				var direction:=Motion.bearing(g.pos-site)
				var at:Vector3=site+Vector3.UP*1560.
				var u=g.new_unit("INTERCEPTOR",at,5,false,0)
				u.name_="SKYLARK"
				u.hp=160.
				u.health=160.
				u.launch=0.
				u.value=500
				u.delay=3.
				Motion.enter(u,direction+.33,0.,168.,direction,1,1)
				g.ridge.lark.exercise=true
				g.ridge.lark.assign(u)
				marked.append(u)
				align(g,at+Motion.direction(direction)*3050.,at)
			else:
				# The exercise crosses a live installation before the violet lock
				# closes. Interference can commit the bolt during the overflight.
				var site:Vector3=g.sky.bases[0]
				for actor in g.enemies:
					if actor.alive and actor.kind=="CORE" and actor.site==0:
						site=actor.pos
						break
				var axis:Vector3=g.planar(site-g.pos)
				var high:=maxf(1800.,site.y+1630.)
				var at:=Vector3(site.x,high,site.z)
				align(g,at-axis*g.speed*3.12,at)
				g.ridge.storm.started=true
				g.ridge.storm.approach=g.pos+g.planar(g.front)*3300.+Vector3.UP*160.
				g.ridge.storm._launch(g)
				g.ridge.storm.rest=.3
				if g.cut:g.skip()
				marked.append(g.ridge.storm.ace)
		3:_ferry(g)
		4:_eclipse(g)
	if g.cards.sample and marked:
		var goal:Vector3=marked[0].pos
		var back:Vector3=g.planar(g.pos-goal)
		align(g,goal+back*1660.+Vector3.UP*98.,goal)
		if g.mission==4:g.solstice.previous_player=g.pos
		g.duo.sync=100.
	if marked:focus(g,marked[0])
	g.invulnerable=1.65
	if g.cards.sample:
		# Keep the one-cast preview clear of unrelated campaign tutorials.
		g.calls.spell_preview=true
		g.calls.pending.clear()
		g.sound.silence()
		g.announced("试用    /    "+("X 脱离    十字键右 释放" if g.host.pad else "V 脱离    G 释放"),2.6)
	else:
		if key not in ["IBIS","OWL","SUZAKU"]:g.announced(Index.FILES[key][4],2.8)
		var slot:int=g.cards.duel
		if slot>=0 and not g.host.cards.owns(slot):
			g.sound.say(["sealCrown","sealStorm","sealPrism","sealFlare"][slot],true)
	g.fx.finish(.016)

func _suzaku(g):
	var s=g.ridge.phoenix
	var site=g.ridge.pool.garages[0]
	for u in g.enemies:
		if u!=site:u.offline=true
	# Start one wingbeat away. A level flight will miss the eye to port.
	# The gap between the first two blades is open for the first pass.
	var entry:=Vector3(-350.,62.,1540.)
	# The usual break-guard lesson would interrupt the three Suzaku calls.
	g.calls.seen["metalGuard"]=true
	g.calls.seen["stagger"]=true
	g.pos=site.pos+entry
	s._enter(g,site)
	var at:Vector3=s.hub+entry
	align(g,at,at+Vector3.FORWARD*1500.)
	s._sign(g)
	s.turn-=.71
	g.control.manual=1.
	marked.append(s.actor)

func _raider(g):
	# Enter mid-escort, as the lead of the second pass begins its pull.
	# Only its live pulse can score a block. Straight flight misses to port.
	g.phase=4
	g.part=0
	align(g,Vector3(2300.,3280.,4380.),Vector3(2300.,3280.,0.))
	g.air.deploy(g)
	if g.cut:g.skip()
	var escort=g.air.escort
	g.wave_count=1
	escort.arrive(g,2)
	var d=escort.diversion
	var lead:Vector3=g.recon.pos
	var entry:=Motion.local(lead,escort.axis,-825.,130.,-822.)
	align(g,entry,entry+Motion.direction(escort.axis)*1600.)
	var u=d.source
	u.pos=Motion.local(lead,escort.axis,-760.,176.,1350.)
	u.vel=u.pos.direction_to(d.goal(g.recon,escort.axis))*150.
	u.body.basis=Basis.looking_at(u.vel.normalized(),Vector3.UP)
	d.age=d.DRAW-2.
	marked.append(u)

func _fairy(g):
	# Fly behind an ordinary carrier. Keep both contacts live, so selecting
	# the other target is a real alternative to interrupting the cast.
	var slot:=Index.FAIRIES.find(key)
	var at:=Vector3(320.,2760.,-480.) if slot==0 else Vector3(-1800.,3230.,1370.)
	var carrier=g.new_unit("BANDIT",at,5,false,0)
	carrier.name_="BANDIT 01"
	# Bank across the eclipse instead of launching the starry wings into
	# the sun. Leave a little lateral separation for the two target tags.
	var axis:=.0 if slot==0 else .51
	var side:=1 if slot==0 else -1
	Motion.enter(carrier,axis+.16*side,.0,144.,axis,side,1)
	var entry:=Motion.local(at,axis,-42.*side,25.,-1650.)
	align(g,entry,entry+Motion.direction(axis)*1650.)
	if g.mission==4:
		var s=g.solstice
		s.launched=4
		s.linger=.0
		s.previous_player=g.pos
		s.cancel_route()
		for gate in s.gates:gate.active=false
	if not g.fairies.deploy(g,carrier,slot):return
	# Combat chatter stays muted in the drill. Play just the dodge cue.
	g.sound.say(g.fairies.RADIO[slot])
	marked.assign([g.fairies.actor,carrier])
	focus(g,g.fairies.actor)
	g.announced(Index.FILES[key][4],2.25)

func _ferry(g):
	var f=g.ferry
	var v=f.operations
	for u in g.enemies.duplicate():
		u.alive=false
		g.enemies.erase(u)
		u.body.queue_free()
	f.skuas.clear()
	f.wave=f.WAVES.size()
	f.lane=4400.
	f._place()
	if key in ["KITE","SKUA"]:
		var boat=f._spawn(g,"SKUA",1,0)
		var kite=f._spawn(g,"KITE",1,1)
		var pass_:Dictionary=f.skuas[boat]
		boat.pos=f.ships[pass_.boat].pos+Vector3(1890.,990.,-780.)
		pass_.state=1
		pass_.charge=4.1
		kite.pos=boat.pos+Vector3(520.,270.,-150.)
		marked.append(kite if key=="KITE" else boat)
		align(g,boat.pos+Vector3(-2450.,320.,1660.),boat.pos)
	elif key=="AURORA":
		f._ignite(g,f.towers[0])
		f.active=1
		f._ignite(g,f.towers[1])
		f.lane=-2800.
		f._place()
		v.checkpoint=2
		align(g,Vector3(-800.,1800.,-1080.),Vector3(-2160.,1720.,-4530.))
		f._ace(g)
		marked.append(f.leader)
	else:
		v.start(g,v.RESCUE if key in ["ECHO","OSPREY"] else v.ICE)
		if key=="ECHO":
			v.selected=0
			v._spoof(g,0)
			# Let the pilot opt into beacon guidance. The default rescue
			# autopilot would cross the 610 m objective without any input.
			v.cancel_route()
			v.sites[0].called=true
			for i in range(1,v.sites.size()):
				v.sites[i].done=true
				v.sites[i].node.hide()
			marked.append(v.echo)
		elif key=="OSPREY":
			for i in 2:
				v.sites[i].done=true
				v.sites[i].node.hide()
			v.rescued=2
			v.sent_echo=true
			v.selected=2
			v._raise_basket(g,2)
			v.lift_time=17.
			v.sites[2].called=true
			v.cancel_route()
			g.sound.silence()
			var p:=Vector3(-3500.,2290.,-2530.)
			align(g,Vector3(-530.,1950.,1050.),p)
			v.hunter.launch(g,v,p,true)
			marked.append(v.hunter.actor)
		else:
			# Only the chosen wire and its collision geometry are live.
			for u in v.rime.keys():
				var link:Dictionary=v.rime[u]
				if link.id==Index.RIME.find(key):
					marked.append(u)
					continue
				v.rime.erase(u)
				v.hearts.erase(link)
				link.wall.queue_free()
				u.alive=false
				g.enemies.erase(u)
				u.body.queue_free()
		var p:Vector3=marked[0].pos
		if key=="ECHO":align(g,p+Vector3(4150.,510.,2670.),p)
		elif key in Index.RIME:
			var axis:Vector3=g.planar(Vector3.ZERO-p)
			align(g,p+axis*4750.+Vector3.UP*170.,p)
			g.sound.silence()
	if g.cut:g.skip()
	f.remaining=0.

func _eclipse(g):
	var s=g.solstice
	if key in ["SUNBIRD","MANTIS"]:
		var bird=s.runs.keys().front()
		marked.append(bird if key=="SUNBIRD" else s.wing.keys().front())
		align(g,bird.pos+Vector3(1800.,140.,2450.),marked[0].pos)
		s.linger=0.
		return
	for u in g.enemies.duplicate():s._retire(g,u)
	s.runs.clear()
	s.wing.clear()
	for gate in s.gates:gate.active=false
	if key=="CORONA":
		s.taken=3
		s.launched=4
		s.prelude=true
		s.through=1
		align(g,Vector3(3800.,3210.,4330.),Vector3.ZERO)
		s.contact=s._position(g)
		s._ace(g)
		marked.append(s.leader)
	else:
		var leg:int={"GLASS":1,"SHUTTER":1,"SUNDOG":3,"PRISM":4}[key]
		var site:Vector3=({1:s.patrol.MIRRORS,3:s.patrol.LINKS,4:s.patrol.COVERS})[leg][0]
		var spacing:=17000. if key=="SHUTTER" else 3150.
		align(g,site+site.direction_to(Vector3(0.,site.y,0.))*spacing,site)
		s.launched=1 if leg==1 else 2
		s.stage=s.launched-1
		s.taken=s.launched
		s.leg_start(g,leg,true)
		# Keep inactive slots so clearing the one live station cannot start
		# the next campaign leg before the drill has scored the crossing.
		for remote in s.patrol.sites.slice(1):
			remote.clear=true
			for u in remote.pair:
				s.patrol.actors.erase(u)
				s._retire(g,u)
			remote.pair.clear()
			remote.first=null
			if remote.core:
				remote.core.queue_free()
				remote.core=null
		if leg==4:s.patrol.sites[0].alarm=2.45
		if key=="SHUTTER":
			# The first mirror has already been cleared. Reacquire the
			# distant surviving pair after retiring the nearer station.
			var p=s.patrol
			p.cleared=1
			p.guide(g,s,false)
			p.shutter.start(g,s,p)
			p.shutter.time=7.4
			g.sound.silence()
		marked.append(s.patrol.sites[0].pair[0])
	s.previous_player=g.pos
	if g.cut:g.skip()
	s.linger=0.

func _test(g)->int:
	if breakwing:return breakwing.test(g)
	if g.down:return 1 if g.victory else -1
	if key in Index.FAIRIES:
		if marked.size()!=2:return -1
		if g.fairies.repulsed>0 or not marked[1].alive and not marked[1].retreat:return 1
		return 0 if g.fairies.active() else -1
	if key in ["IBIS","OWL"] and g.air.vault.shattered:return 1 if g.air.vault.perfect else -1
	if key in EXPRESS and g.ridge.express.counters>0:return 1
	match key:
		"RAIDER":
			var d=g.air.escort.diversion
			if d.result in ["block","kill"]:return 1
			return 0 if d.live else -1
		"SUZAKU":
			var s=g.ridge.phoenix
			if s.counters>0:return 1
			return 0 if s.casting() and s.site.alive and s.actor.guard>0. else -1
		"SHUTTER":
			var pane=g.solstice.patrol.shutter
			if pane.state!=pane.State.DONE:return 0
			return 1 if pane.slipped or pane.broken else -1
		"LARK":
			if g.ridge.lark.taken:return 1
			if g.ridge.lark.done:return -1
			return 0
		"RIME","TIDE","SNOW":return int(g.ferry.operations.cracked>0)
		"OSPREY":
			var o=g.ferry.operations.hunter
			if o.success or o.phase==o.Phase.DOWN:return 1
			if o.phase in [o.Phase.LOST,o.Phase.OUT]:return -1
			return int(o.actor!=null and not o.actor.alive and not o.actor.retreat)
		"ECHO":return int(g.ferry.operations.masked<0)
		"SKUA","AURORA":
			if g.ferry.survivors()<3:return -1
		"SUNBIRD":return 1 if g.solstice.taken else -1 if g.solstice.lost else 0
		"MANTIS":
			if g.solstice.lost or g.solstice.taken:return -1
		"GLASS","SUNDOG","PRISM":return int(g.solstice.patrol.cleared>0)
	if marked.is_empty():return -1
	for u in marked:
		if u.alive:return 0
	return 1

func step(a,dt:float):
	var g=a.game
	if not active or not g or a.page!="play":return
	if key=="SUZAKU":
		# Keep standard controls, but don't let pursuit pull the nose off the
		# ring as soon as the player releases the rudder.
		g.control.manual=1.
		if g.ridge.phoenix.counters>0 and not g.cut and not g.down:
			# Let the reflected feathers hit their caster before debriefing.
			g.invulnerable=maxf(g.invulnerable,.25)
			reversal+=dt
			if reversal<g.sound.airtime("phoenixEye")+.05:return
	if not g.cut and not resolved and reversal==0.:clock+=dt
	if g.cut and not g.down:return
	if key=="KNIGHT" and marked.size()==2 and marked[0].alive!=marked[1].alive:
		marked=marked.filter(func(u):return u.alive)
		if marked and not g.selection.valid(g,g.selection.pinned):focus(g,marked[0])
	var result:=_test(g)
	if g.cards.sample and g.cards.uses>0 and not g.cards.power.live:
		g.cards.ended+=dt
		if g.cards.ended>=1.:
			result=1 if g.cards.total>0 else -1
	if result==0 and clock<limit:return
	var win:=result>0
	var par:float=Index.FILES[key][5]
	grade=("S" if clock<=par and hits==0 else "A" if clock<=par or hits==0 else "B") if win else "D"
	summary=Index.FILES[key][4] if win else g.reason if g.down and g.reason else "超过演练时限" if clock>=limit else "目标逃离" if key=="MANTIS" else "雷珠已落地" if key=="LARK" else "演练目标未达成"
	if breakwing:
		if win:summary="金翼断裂，搭档命中一号"
		elif breakwing.reason:summary=breakwing.reason
	if not win and key in ["IBIS","OWL"] and g.air.vault.shattered:
		summary="结界已破。演练需跟飞取羽或击落朱鹮" if key=="IBIS" else "结界已破。演练需反射月光或击落夜枭"
	if key in Index.FAIRIES and not g.down:
		if win:summary="已驱离"+Index.FILES[key][1] if g.fairies.repulsed else "载机击落，施法中断"
		elif clock<limit:summary="妖精已回收。下次在她归队前打断施法或击落载机"
	if key=="RAIDER" and not g.down:
		if win:summary="截住脉冲，白鹤二号归队" if g.air.escort.diversion.result=="block" else "牵引机已击落，白鹤二号归队"
		else:summary="未能拦下脉冲。朝金环前方切入"
	if key=="SUZAKU" and not g.down:
		if win:summary="蓝环穿越，朱雀失衡"
		elif clock<limit:summary="赤翼已消散。留住朱雀和据点，穿过蓝环"
		else:summary="错过蓝环。起飞后短按右偏航，对准蓝环后松开"
	if key=="SHUTTER" and not g.down:
		var pane=g.solstice.patrol.shutter
		if win:summary="镜翼反射，镜卫失衡" if pane.broken else "成功换道，掠过镜翼"
		elif pane.hit:summary="撞上镜翼。等它定形后切到另一条光流"
		else:summary="未通过镜翼。贴近外缘绕过，或用搭档反射"
	if g.cards.sample:
		grade=""
		summary=g.cards.review()
	resolved=true
	if win and not g.cards.sample:improved=a.intel.record(a.difficulty,grade,clock)
	a.audio.silence()
	a.audio.quiet()
	if g.cards.won>=0:a.audio.say("sealEarn")
	elif not g.cards.sample:a.audio.say(("rangeHit" if grade=="S" else "rangeCleared") if win else "rangeRetry")
	a.audio.play("ok" if win else "move")
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	a.go("trial_result")
	a.save()
