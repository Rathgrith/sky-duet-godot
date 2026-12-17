extends RefCounted
## The four short encounters use the same weather, audio bank and actors
## as the campaign. They never visit or replace a campaign checkpoint.
const M=preload("res://air/motion.gd")
const TIERS:=[.78,1.,1.28]
const ACE_HULL:=1.35
const TASKS=["拦截高速符机","清除浮游结界","破坏四处结界枢纽","摧毁核心"]
const SCENES=["sweep","gate","core","core"]
const SCRIPT=[
	[[.35,"call"],[4.,"orbit"],[7.9,"warn"],[11.6,"engage"],[16.,"echo*"],[23.,"pair"]],
	[[.1,"relay"],[3.8,"gate"],[7.4,"break*"],[11.8,"push"],[17.,"pushBack"]],
	[[.15,"shrine"],[4.2,"fortress"],[10.,"charge*"],[16.,"awake"],[22.,"support"]],
	[[.1,"two"],[3.65,"found"],[8.,"boast"],[14.,"final*"],[19.,"finish"]]
]
var index:=0
var orbit_yaw:=0.
var reserve:=24.
var waves:=0
var leader:=false
var size:=0
var bridge:=[]
var elapsed:=0.
var waiting:=false

func task()->String:
	return TASKS[index]

func required(u)->bool:
	if u.aux or u.deck_id>=0 or u.offline or u.retreat:return false
	match index:
		0:return u.kind in ["BANDIT","GUARD"]
		1:return u.kind=="GATE"
		2:return u.kind=="SEAL"
	return u.kind=="FORTRESS"

func reward(g,u)->int:
	if u.aux:return 330
	var value:int=465 if u.deck_id>=0 else 1740 if u.kind=="GUARD" else [660,925,1580,6100][index]
	return roundi(value*(1.+.14*mini(g.calls.combo,9))*[.8,1.,1.5][g.host.difficulty]/10.)*10

func tune(g,u,hp:float,guard:float):
	# As in Battle.spawn / protect, apply the same tier to both layers.
	var rate:float=TIERS[g.host.difficulty]
	u.hp=hp*rate
	u.health=u.hp
	u.armor=guard*rate
	u.guard=u.armor

func _support(g,depth:float):
	waves+=1
	var launch:=index>=2
	var axis:float=g.bastion.yaw if launch else M.bearing(g.front)
	var origin:Vector3=g.bastion.center if launch else g.pos
	for j in 2:
		var side:=j*2-1
		var offset:=Vector3(362.,-36.,26.) if launch else Vector3(165.+randf_range(-38.,38.),sin(float(waves))*186.+side*76.,depth+j*169.)
		var p:=M.local(origin,axis,side*offset.x,offset.y,offset.z)
		var u=g.new_unit("BANDIT",p,0,false,j,"crow")
		u.aux=true
		u.radius=21.
		u.hp=152. if launch else 144.
		u.health=u.hp
		u.name_=("RAVEN " if launch else "CROW ")+"%02d"%(j+1)
		M.enter(u,axis+PI+side*(-.58 if launch else .22),0.,115. if launch else 167.,axis,side,waves)
		u.cued=true
		u.delay=randf_range(1.51,4.11)
		if launch:g.fx.burst(p,29.)

func _leaders(g,axis:float):
	for j in 2:
		var side:=j*2-1
		var p:=M.local(g.pos,axis,side*(565. if index==2 else 870.),203. if j else 324.,[3230.,1450.,2250.][index])
		var u=g.new_unit("GUARD",p,5 if index==0 else 4,false,j)
		u.name_=["SENTRY","GUARD","KNIGHT"][index]+" %02d"%(j+1)
		u.phase=PI*j
		u.radius=24.
		u.cued=true
		u.delay=5.46+1.7*j
		tune(g,u,355. if index==0 else 408.,128.)
		M.enter(u,axis+.24*side,0.,139.,axis,side,waves)

func _gates(g,axis:float):
	orbit_yaw=axis
	var center:=M.local(g.pos,axis,0.,0.,730. if g.human else 1630.)
	center.y=clampf(lerpf(4140.,g.pos.y,.58),2650.,5470.)
	for j in 4:
		var angle:=j*PI*.5+.48
		var point:=M.local(center,axis,sin(angle)*442.,sin(angle*2.)*123.,cos(angle)*341.)
		var u=g.new_unit("GATE",point,0,false,j)
		u.radius=42.
		u.name_="GATE %02d"%(j+1)
		u.phase=angle
		u.station=center
		u.body.basis=M.attitude(axis)
		u.cued=true
		u.delay=1.6+.82*j
		tune(g,u,410.,0.)

func _expose(g,axis:float):
	var ship=g.bastion
	if ship.center.distance_to(g.pos)>5600.:
		ship.center=M.local(g.pos,axis,0.,0.,2750.)
		ship.yaw=axis
		ship.q=M.attitude(axis)
		ship.age=0.
	ship.watch.clear()
	g.boss.offline=false
	g.boss.delay=2.4
	g.boss.cued=true
	g.enemies.append(g.boss)
	ship.pose(g,0.)
	ship.next=4.35
	ship.open=0.
	g.ruptured=0.
	g.target=g.boss
	g.fx.burst(g.aim(g.boss),85.)
	g.shake=.55
	g.announced("CORE EXPOSED    /    核心暴露",2.4)

func enter(g,id:int):
	index=id
	waiting=false
	leader=false
	reserve=24.
	bridge.clear()
	g.calls.reset_bridge(g)
	g.phase=[0,3,6,6][id]
	g.sky.open_port(g.phase<3)
	g.phase_done=false
	g.stage_time=0.
	g.phase_clock=0.
	g.wave_count=0
	g.part=0
	g.air.pending=false
	g.air.scene=SCENES[id]
	g.air.age=0.
	g.air.reset_field(g)
	g.air.fleet_setup(g)
	g.sound.song(["sky","gate","ship","core"][id])
	g.calls.pending.clear()
	g.calls.began=0.
	for row in SCRIPT[id]:
		g.calls.pending.append([row[0],row[1].replace("*",g.host.partner())])
	# The opening take plays over the cut itself. Anchor the others to
	# the end of the introduction, exactly as the four-stage script does.
	if id in [1,3]:
		var lead:float=g.calls.pending.pop_front()[0]
		for cue in g.calls.pending:cue[0]=maxf(.14,cue[0]-lead-3.5)
	if id:g.calls.reveal(g,[0,3,6,7][id])
	var axis:=M.bearing(g.front)
	match index:
		0:
			for i in 2:
				var p:=M.local(g.pos,axis,-530. if i else 15.,113. if i else -81.,2340. if i else 1890.)
				var u=g.new_unit("BANDIT",p,5,false,i)
				u.name_="BANDIT %02d"%(i+1)
				u.radius=31.
				u.phase=i*1.28
				M.enter(u,axis,0.,114.,axis,i*2-1,0)
			g.target=g.enemies[0]
		1:
			_gates(g,axis)
			g.target=g.enemies[0]
			g.movie("entry",3.65,g.target.pos,"BREAKTHROUGH    /    突破封锁")
		2:
			g.build_fortress(axis)
			g.boss.offline=true
			g.enemies.erase(g.boss)
			g.target=g.bastion.seals[0]
		3:_expose(g,axis)
	if id<3:
		_leaders(g,axis)
		_support(g,1850. if id==0 else 1320.)
	if id>0:
		g.health=minf(100.,g.health+(8. if id==3 else 14.))
		g.recovery=minf(1.5,g.recovery)
		g.invulnerable=maxf(g.invulnerable,2.1)
	size=g.enemies.filter(func(u):return required(u)).size()
	g.air.total=size
	g.sky.lane.set_scene(g,g.air.scene)

func _clear(g):
	waiting=true
	g.phase_done=true
	g.air.pending=true
	for lamp in g.bastion.watch:
		if lamp.alive and lamp.offline:g.destroy(lamp,true)
	g.projectiles.clear()
	g.launches.clear()
	g.beam_time=0.
	g.magic_queue.clear()
	g.incoming.clear()
	g.inbound.clear()
	g.cues.reset(g)
	g.lock_warning=null
	g.sigil._clear()
	g.lock=0.
	g.target=null
	g.duo.focus(null)
	g.calls.pending.clear()
	g.sound.spoken.clear()
	if index==3:
		g.ended(true,"短程演练完成    /    核心已击破")
		return
	for u in g.enemies:u.retreat=true
	elapsed=0.
	g.delay=maxf(.86,g.sound.duration+.31)
	for suffix in ["a","b"]:
		var key:="drift%d%s"%[index+1,suffix]
		if g.sound.available(key):
			bridge.append([g.delay,key])
			g.delay+=maxf(2.55,g.sound.airtime(key))+.35
	if index==1:g.calls.beacon.arm(g.sound,bridge)
	g.delay+=.31
	g.invulnerable=maxf(g.invulnerable,g.delay+.25)
	g.announced("AREA CLEAR    /    重新编队",minf(4.,g.delay))

func tick(g,dt:float,real:float):
	g.air.age+=dt
	g.sky.lane.progress(g)
	if not waiting:
		if not g.enemies.any(func(u):return u.alive and required(u)):
			_clear(g)
			return
		if index<3 and not leader and g.stage_time>=[8.82,9.42,9.51][index]:
			leader=true
			if g.enemies.any(func(u):return u.kind=="GUARD" and u.alive):
				g.announced(["SENTRY","GUARD","KNIGHT"][index]+"    /    王牌编队",2.4)
		if reserve>=0.:
			reserve=maxf(0.,reserve-dt)
			if reserve==0. and not g.enemies.any(func(u):return u.aux and u.alive):
				_support(g,1980.)
				reserve=-1.
		return
	elapsed+=real
	g.delay-=real
	if elapsed>.25 and Input.is_action_just_pressed("confirm"):
		g.delay=0.
		g.sound.silence()
		g.calls.beacon.reset(g.sound)
		bridge.clear()
	elif index==1:g.calls.beacon.advance(g,elapsed)
	while bridge and bridge[0][0]<=elapsed:g.sound.say(bridge.pop_front()[1])
	if g.delay<=0.:
		g.delay=0.
		# Let the pilot finish docking before installing the next arena.
		if not g.duo.transition(g):enter(g,index+1)
