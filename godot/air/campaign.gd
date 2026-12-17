extends RefCounted
## Each pose is [right, altitude, forward, heading offset, initial pitch].
const M=preload("res://air/motion.gd")
const Heraldry=preload("res://air/heraldry/flight.gd")
const Ships=preload("res://navy/flotilla.gd")
const PORT=Vector3(1770,0,-2690)
const YAW=PI+.075
const SECTIONS=[["sweep","split","shelf","climb"],["recon"],["pursuit","sentry"],["pass","gate","guard"],["convoy","gate"],["knight"],["core"],["duel"]]
const MUSIC=["sky","escort","sky","gate","escort","gate","ship","core"]
const SLOTS={
	"split":[[-1420,405,2520,.98,-.18],[1610,-470,3190,-1.04,.16]],
	"shelf":[[-1730,-646,3370,.24,.22],[1030,-543,2780,-.61,.16]],
	"climb":[[440,844,3190,-.73,-.26]],
	"pass":[[1470,679,2960,-1.18,-.18],[-1120,-473,3170,.94,.11]],
	"sentry":[[195,35,2830,.11,.04],[-1870,290,3450,.81,-.12],[1970,-280,3680,-.89,.15]],
	"guard":[[-146,1090,3370,.57,-.43],[928,105,2720,-1.04,.05],[-631,-892,3160,.86,.37]],
	"knight":[[-1860,790,3910,.76,-.14],[1630,980,3560,-.79,-.23],[-1920,-618,1570,.3,.29],[2080,-385,1040,-.45,.18]]
}
var vault
var rivals=preload("res://air/tempo/rivals.gd").new()
var escort=preload("res://air/escort.gd").new()
var fleet:Node3D
var pending:=false
var serial:=0
var scene:=""
var total:=0
const TASKS={"sweep":"截击高速符机","shelf":"截击高速符机","split":"击落敌方干扰机","pass":"击落敌方干扰机","climb":"击破游隼长机","pursuit":"截击脱离中的干扰机","sentry":"击破前哨编队","recon":"护送侦察机穿越云海","convoy":"护送运输队穿越云海","guard":"击破禁卫编队","knight":"击破近卫编队","core":"摧毁要塞核心","duel":"击落敌方长机"}

func task(g):
	if g.record_mode=="short":return g.drill.task()
	if scene=="gate": return "击穿入口结界" if g.phase==3 else "打通运输队的出口"
	return TASKS.get(scene,g.stage_name())

func remaining(g):
	if g.record_mode=="short":return g.enemies.filter(func(u):return u.alive and g.drill.required(u)).size()
	if g.phase>=6: return int(g.boss!=null and g.boss.alive)
	var count:=0
	for u in g.enemies:
		if u.alive and g.objective(u): count+=1
	return count

var age:=0.

func fleet_setup(g):
	if g.phase>=3 or g.host.practice or g.training_active():
		if fleet:
			fleet.queue_free()
			fleet=null
			g.sky.deck=null
		return
	if fleet: return
	fleet=Ships.new()
	g.add_child(fleet)
	fleet.position=PORT
	fleet.rotation.y=-YAW
	fleet.setup(false,g.host.night)
	g.sky.deck=fleet

func launch(g):
	if not fleet:return
	serial+=1
	g.wave_count+=1
	for i in 2:
		g.scramble.launch_from_sea(g,fleet.position,YAW,i,i*2-1,false,g.wave_count)

func cover(g,yaw):
	serial+=1
	for i in 2:
		var side:=i*2-1
		var p:=M.local(g.pos,yaw,side*(165+randf_range(-38.,38.)),sin(serial)*186+side*76,2080+i*169)
		var u=g.new_unit("BANDIT",p,0,false,i,"crow")
		u.name_="CROW"
		u.aux=true
		u.radius=21.
		u.hp=144.
		u.health=u.hp
		M.enter(u,yaw+PI+side*.22,0.,167.,yaw,side,serial)

func pack(g):
	var yaw:=M.route(g.pos,M.bearing(g.front)+(.38 if scene=="pursuit" else 0.),scene)
	var rows:Array=SLOTS.get(scene,[])
	var count:=rows.size() if rows else 1 if scene=="pursuit" else 3
	var elite:=scene in ["climb","sentry","guard","knight"]
	var kind:="GUARD" if elite else "JAMMER" if scene in ["split","pass","pursuit"] else "CROWN" if scene=="duel" else "BANDIT"
	for i in count:
		var side:=1 if i%2 else -1
		var distance:=5750. if scene=="pursuit" else 2440.
		var row:Array=rows[i] if rows else [(i-(count-1)*.5)*425,side*(42+i*55),distance+(i%3)*337,side*.19,0.]
		if scene=="duel": row=[0 if not i else 448*(-1 if i==1 else 1),-42 if not i else 146,2780 if not i else 2550,-.19,0.]
		var p:=M.local(g.pos,yaw,row[0],row[1],row[2])
		p.y=clampf(p.y,1810,6760)
		var index:=5 if g.phase<3 or scene=="knight" and i<2 else 4
		var u=g.new_unit(kind,p,index,false,i)
		u.phase=1.18*i
		if kind in ["JAMMER","BANDIT"]: u.name_="%s %02d"%[kind,i+1]
		M.enter(u,yaw+row[3],row[4],126.,yaw+row[3] if rows else yaw,side,serial,scene=="pursuit")
		match scene:
			"climb":
				u.name_="PEREGRINE"
				g.drill.tune(g,u,1150.,365.)
			"guard": u.name_="GUARD %02d"%(i+1)
			"knight": u.name_="KNIGHT %02d"%(i+1)
			"duel":
				if i: u.radius=26.
			"pursuit": u.name_="JAMMER"
			"split","pass":
				if i: u.body.set_meta("sigil_kind","fan" if scene=="split" else "mirror")
		# Apply only after the squadron's final tiered stats (Peregrine overrides GUARD).
		if (elite or kind=="CROWN") and g.record_mode=="air" and not g.host.intel.flight.active:
			u.health*=g.drill.ACE_HULL
			u.hp=u.health
		if not i: g.target=u
	if scene=="split": launch(g)
	if scene=="pass": cover(g,yaw)

func reset_field(g):
	g.fairies.clear(g)
	if vault:
		vault.clear(g)
		vault=null
	rivals.clear()
	g.cues.reset(g)
	var carry:bool=g.phase==0 and g.part in [2,3]
	for u in g.enemies.duplicate():
		if carry and u.sea_flight and u.alive:
			u.retreat=false
			continue
		u.alive=false
		u.body.queue_free()
		g.enemies.erase(u)
	g.beam_time=0.
	g.threat=0.
	g.lock_warning=null
	g.lock=0.
	g.target=null
	g.link=null
	g.gate=null
	g.incoming.clear()
	g.projectiles.clear()
	g.launches.clear()
	g.duo.focus(null)
	g.duo.mark=null
	g.duo.window=0.
	g.duo.ready=false
	g.sigil._clear()

func deploy(g):
	pending=false
	age=0.
	scene=SECTIONS[g.phase][g.part]
	reset_field(g)
	var axis:=M.route(g.pos,M.bearing(g.front),scene)
	match scene:
		"recon","convoy": escort.start(g)
		"gate":
			var p:=M.local(g.pos,axis,-841,-115,3250)
			var wall=g.new_unit("GATE",p)
			g.gate=wall
			wall.station=p
			g.drill.tune(g,wall,985.,0.)
			wall.radius=52.
			wall.value=550
			wall.important=true
			wall.name_="GATE IN" if g.phase==3 else "GATE OUT"
			wall.body.basis=M.attitude(axis)
			g.target=wall
			vault=preload("res://vault/duel.gd").new()
			vault.open(g,wall,int(g.phase==4),g.host.intel.flight.active)
		"core": g.build_fortress(axis)
		_: pack(g)
	# Preserve the web roster order: new objectives first, then the same
	# surviving carrier pair. Neither a camera cut nor a beat resets liftoff.
	if g.phase==0 and g.part in [2,3]:
		for u in g.enemies.duplicate():
			if u.sea_flight:
				g.enemies.erase(u)
				g.enemies.append(u)
	match scene:
		"climb":
			g.calls.start(g,"probe")
			g.movie("entry",3.8,g.target.pos,"PEREGRINE    /    游隼    ·    风印沿航迹引爆，加速脱离")
		"pursuit": g.movie("entry",3.4,g.target.pos,"JAMMER    /    拦截干扰机")
		"sentry":
			g.calls.start(g,"rear")
			g.movie("entry",3.7,g.target.pos,"SENTRY    /    绿瞳凝视    ·    松开主攻 1.5 秒使其闭眼")
		"pass": g.movie("entry",3.7,g.target.pos,"BREAKTHROUGH    /    突破封锁")
		"guard":
			g.calls.start(g,"inner")
			g.movie("entry",3.8,g.target.pos,"GUARD    /    禁卫编队")
		"knight": g.movie("entry",4.,g.target.pos,"ROYAL GUARD    /    双骑合剪    ·    击破一机架势即可打断")
		"duel":
			g.foreshadow.reveal(g,0)
			g.boss=g.target
			g.crest=true
			g.movie("entry",6.3,g.boss.pos,"BLACK CROWN    /    王牌中队")
	if scene in ["climb","knight","sentry"]:rivals.prepare(g)
	if scene in ["climb","knight","sentry","guard"]:Heraldry.update(g,true)
	total=remaining(g)
	g.sky.lane.set_scene(g,scene)

func begin(g,index:int):
	if g.bastion.hull:
		g.bastion.release(g)
		g.bastion=g.Bastion.new()
	g.phase=index
	g.sky.open_port(index<3)
	g.ruptured=0.
	g.part=0
	g.stage_time=0.
	g.phase_clock=0.
	g.phase_done=false
	g.wave_count=0
	g.recon=null
	g.convoy.clear()
	g.boss=null
	if index:
		g.invulnerable=maxf(g.invulnerable,2.1)
		g.calls.expire=maxf(g.calls.expire,4.)
		g.host.save_point(index)
		g.calls.scene(g,index)
		g.sound.song(MUSIC[index])
	fleet_setup(g)
	deploy(g)

func next(g):
	if scene in ["recon","convoy"]: escort.leave(g)
	if g.phase_done:
		if g.host.practice or g.phase==7:
			g.ended(true,"黑冠一号已击落，空域安全" if g.phase==7 else "训练完成    /    返航")
			return
		g.health=minf(100,g.health+12)
		begin(g,g.phase+1)
	else:
		g.part+=1
		deploy(g)

func tick(g,dt:float,real:float):
	age+=dt
	g.sky.lane.progress(g)
	if vault:
		vault.advance(g,dt)
		if g.cut or g.down or vault.solo:return
	escort.fly_out(g,dt)
	if g.stage_time>3 and g.phase==0 and not g.events_sent.has(0):
		g.events_sent[0]=true
		g.host.save_point(0)
	if not pending:
		if scene in ["climb","knight","sentry"]:rivals.advance(g,dt)
		if scene in ["climb","knight","sentry","guard"]:Heraldry.update(g)
		if scene in ["recon","convoy"]:
			if g.recon.alive: escort.step(g,dt)
			if not g.recon.alive or g.recon.hp<=0.:
				g.ended(false,"侦察机失联" if g.phase==1 else "运输队失联")
				return
			if g.escort_left>0.: return
			escort.clear_lane(g)
		elif g.phase>=6:
			if g.boss.alive: return
		elif remaining(g)>0 or g.phase==5 and g.rival.active(): return
		pending=true
		g.phase_done=g.part+1==SECTIONS[g.phase].size()
		g.delay=.65 if g.phase>=6 else 1.42 if g.phase_done else .95
		for u in g.enemies:
			if (u.aux or u.raider) and not (u.sea_flight and g.phase==0 and g.part in [1,2]):
				u.retreat=true
				u.drain=false
				if u==g.target: g.target=null
		if g.phase>=6:
			g.invulnerable=maxf(g.invulnerable,3.)
			g.projectiles.clear()
			g.launches.clear()
			g.beam_time=0.
			g.sigil._clear()
		if g.phase_done and g.phase<6 and not g.host.practice:
			g.calls.clear(g)
			g.announced("AREA CLEAR    /    重新编队",minf(g.delay,4.))
	if g.bastion.regroup:
		g.bastion.egress(g,real)
	g.calls.advance_bridge(g,real)
	g.delay-=real
	if g.delay>.000001: return
	if g.phase==6 and not g.host.practice and not g.bastion.regroup:
		g.bastion.regroup=true
		g.calls.clear(g)
		return
	if g.phase_done and g.phase in [2,5,6] and not g.host.practice and g.duo.transition(g):
		g.delay=0.
		return
	next(g)
