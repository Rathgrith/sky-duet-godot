extends Node3D
## ECLIPSE RUN. Four fragments, each exclusively owned by one carrier,
## a drifting pickup, the player, or a completed escape.
const Frame=preload("res://solstice/wings/frame.gd")
const M=preload("res://air/motion.gd")
const TRACKS=[
	Vector3(-6840.,2330.,-6830.),Vector3(7190.,3230.,5890.),
	Vector3(-7300.,1820.,5330.),Vector3(6420.,4390.,-7420.)]
const ORIGINS=[
	Vector3(-1850.,2340.,1840.),Vector3(-6700.,1660.,-6200.),
	Vector3(-5250.,1980.,-5460.),Vector3(5500.,4550.,5390.)]
const GOLD:=Color("ffdd78")
const AQUA:=Color("64ffea")
const RED:=Color("ff543a")
const LIMITS:=[1160.,960.,830.]
const RETRY:=[.0,720.,565.,485.,315.,195.]
var refraction=preload("res://solstice/raptor/refraction.gd").new()
var patrol=preload("res://solstice/mirage/patrol.gd").new()
var leg:=0
var deadline:=.0
var gates:Array=[]
var drops:Array=[]
var runs:Dictionary={}
var wing:Dictionary={}
var field
var halo
var leader
var launched:=0
var taken:=0
var lost:=0
var thefts:=0
var released:=false
var finished:=false
var finish_delay:=0.
var sunset:=0.
var elapsed:=0.
var left:=0.
var wait:=-1.
var hint:=""
var linger:=0.
var route:Dictionary={}
var stage:=0
var prelude:=false
var through:=-1
var contact:=Vector3.ZERO
var free_cast:=false
var shield_flash:=0.
var manual:=false
var sequence:=0
var burst:=false
var pairing:=false
var broken_tows:=0
var last_pulse:=false
var best_run:=INF
var previous_player:=Vector3.ZERO

func setup(g):
	field=load("res://solstice/relic/field.gd").new()
	halo=load("res://solstice/raptor/halo.gd").new()
	for i in 4:gates.append({"id":i,"pos":TRACKS[i],"active":false,"heat":.0})
	add_child(field)
	add_child(halo)
	deadline=LIMITS[g.host.difficulty]
	left=deadline
	field.setup(g)
	halo.setup(g)
	field.advance(g,.0,gates,drops)

func enter(g):
	g.phase=0
	g.air.scene="solstice"
	previous_player=g.pos
	g.sound.say("sunHunt sunOrder sunPay"+g.host.partner()+" sunPay",true)
	launch(g,0,ORIGINS[0])
	g.selection.assist(g)
	tell(g,"截住金翼日鸟    /    回收至少三枚碎片",5.2)

func finish():
	refraction.clear(self)
	patrol.clear()
	halo.clear()
	field.clear()

func tell(g,text:String,span:=3.4):
	hint=text
	linger=span
	g.sound.play("radio",-21.)

func task()->String:
	if finished:return "追猎完成"
	if patrol.kind:return patrol.task()
	if released:return "击落日冕"
	if through>=0:return "确认未知机"
	if route.has("left"):return "回收太阳碎片"
	if prelude:return "穿越日轮门"
	if wait>=0.:return "搜索日鸟编队"
	return "阻止日鸟逃离"

func completed()->bool:
	return finished or (released and leader!=null and not leader.alive and lost<2 and taken>=3)

func advice()->String:
	if refraction.live:return "穿青镜反射聚光，或上升、下降避开交线。任务目标键可切换到青镜。"
	if patrol.kind:return patrol.advice()
	if released:return "避开日冕的火浪。用魔法或击破架势可打断攻击。"
	if through>=0:return "保持高度，确认未知机的来向。"
	if route.has("left"):return "飞入金色碎片 600 米内回收。角色可隔 1300 米吸取。"
	if prelude:
		var text:="飞进任意一座日轮门。高空补充特武，低空修复机体。"
		return text+("第四枚可让日冕破防。" if not lost and taken<4 else "")
	if lost:return "不能再漏掉一枚。按任务目标键切到日鸟，优先截击。"
	return "击落日鸟后回收碎片，或用角色靠近到 900 米内直接夺取。"

func result()->String:
	return "太阳碎片回收 %d / 4 枚，直接夺取 %d 枚。"%[taken,thefts]

func reward(g)->int:
	return roundi((taken*1150.+thefts*460.+maxf(.0,755.-elapsed)*10.+g.health*9.)*[.8,1.,1.5][g.host.difficulty]/10.)*10

func grade(g)->String:
	if taken==4 and elapsed<535. and g.health>=55.:return "S"
	if taken==4 or elapsed<650. and g.health>=40.:return "A"
	return "B" if g.health>=30. else "C"

func _spawn(g,role:String,start:Vector3,goal:Vector3,id:int,side:int):
	sequence+=1
	var bird:=role=="SUNBIRD"
	var ace:=role=="CORONA"
	var u=g.new_unit("GUARD" if ace else "BANDIT",start,5 if ace else 4 if bird else 2,false,id)
	u.name_=role+" %02d"%(1 if ace else id+1 if bird else sequence)
	u.raider=bird
	u.aux=not bird and not ace
	u.radius=27. if ace else 31.
	u.hp=172. if bird else 157.
	if ace:
		var hulls:=[920.,1360.,1670.] if g.host.intel.flight.active else [1180.,1820.,2220.]
		u.hp=hulls[g.host.difficulty]
	u.guard=([325.,460.,575.][g.host.difficulty]-thefts*60.) if ace else 0.
	u.health=u.hp
	u.armor=u.guard
	u.delay=3.3 if ace else 3.5+float(sequence%3)
	u.value=3750 if ace else 910 if bird else 570
	var heading:=start.direction_to(goal)
	var axis:=M.bearing(heading)
	M.enter(u,axis,asin(heading.y),161.,axis,side,sequence,bird)
	halo.outfit(u,role)
	return u

func launch(g,id:int,p:Vector3):
	var gate=gates[id]
	gate.active=true
	launched+=1
	g.wave_count=launched
	var side:=-1 if id in [0,2] else 1
	var bird=_spawn(g,"SUNBIRD",p,gate.pos,id,side)
	var r={"id":id,"start":p,"gate":gate,"duration":.0,"steal":.0,"eta":INF,
		"stall":.0,"relay":null,"towing":false,"burn":.0,"seen":false}
	runs[bird]=r
	var escorts:=1 if id!=1 else 2
	for j in escorts:
		var sign_:int=side if j==0 else -side
		var at:=p+Vector3(sign_*782.,478.+j*335.,258.+j*630.)
		var other=_spawn(g,"MANTIS",at,p if j==0 else g.pos,id,sign_)
		wing[other]=bird
		if j==0:r.relay=other

func speak(g,keys:String):
	for key in keys.split(" "):
		if g.sound.available(key):g.sound.say(key)

func leg_start(g,id:int,resuming:=false):
	leg=id
	wait=-1.
	g.stage_time=0.
	g.target=null
	g.selection.pinned=null
	g.duo.focus(null)
	cancel_route()
	# The previous pair leaves when its courier is gone. Keep only live
	# targets on the field and don't let calls from the old fight queue up.
	for u in wing.keys():
		if u.alive:_retire(g,u)
	wing.clear()
	g.projectiles.clear()
	g.incoming.clear()
	g.launches.clear()
	g.cues.reset(g)
	g.sigil._clear()
	g.invulnerable=maxf(g.invulnerable,1.9)
	if id==2 or id==5:
		stage=0 if id==2 else 1
		_next(g)
	else:
		g.phase=stage
		patrol.start(g,self,id)
	if not resuming and g.host.has_method("save_leg"):
		g.host.save_leg(id)

func snapshot(g)->Dictionary:
	return {"leg":leg,"position":g.pos,"heading":M.bearing(g.front),"elapsed":elapsed,"left":left,
		"taken":taken,"lost":lost,"thefts":thefts,"broken_tows":broken_tows,"sunset":sunset,
		"returning":patrol.relay.returning.duplicate(true),"captured":patrol.relay.captured,"transits":patrol.relay.transits,
		"broken":patrol.broken,"synced":patrol.synced,"caches":patrol.caches,"jumps":patrol.jumps,"locks":patrol.locks}

func restore(g,d:Dictionary):
	# The new scene already owns the default sortie. Remove that flight
	# without awarding kills or turning its cargo into an extra fragment.
	for u in g.enemies.duplicate():_retire(g,u)
	g.sound.silence()
	for gate in gates:
		gate.active=false
		gate.heat=.0
	runs.clear()
	wing.clear()
	drops.clear()
	patrol.clear()
	g.target=null
	leg=clampi(d.leg,1,5)
	launched=1 if leg<=2 else 2
	stage=launched-1
	g.phase=stage
	g.wave_count=launched
	for name_ in ["taken","lost","thefts","broken_tows","sunset","elapsed"]:
		set(name_,d[name_])
	for name_ in ["broken","synced","caches","jumps","locks"]:
		patrol.set(name_,d[name_])
	patrol.relay.returning=d.get("returning",[]).duplicate(true)
	patrol.relay.transits=d.get("transits",0)
	patrol.relay.captured=d.get("captured",false)
	left=maxf(d.left,RETRY[leg])
	deadline=elapsed+left
	g.pos=d.position
	g.pos.y=clampf(g.pos.y,g.sky.height_at(g.pos.x,g.pos.z)+520.,6400.)
	g.hero.position=g.pos
	g.hero.basis=M.attitude(d.heading,.03)
	g.front=-g.hero.basis.z
	g.up=g.hero.basis.y
	g.velocity=g.front*g.speed
	g.control.reset(g)
	g.camera_reset=true
	previous_player=g.pos
	leg_start(g,leg,true)
	g.sky.eclipse(sunset)

func _next(g):
	wait=-1.
	stage+=1
	g.phase=stage
	g.stage_time=0.
	if stage==1:
		var pos:Vector3=ORIGINS[1]
		if g.pos.distance_to(pos)<3200.:pos+=Vector3(-2800.,250.,-2040.)
		launch(g,1,pos)
		g.sound.song("gate")
		tell(g,"低空日鸟正在借力加速    /    击落牵引僚机或靠近干扰",5.)
		g.sound.say("sunFirst sunRing" if not lost else "sunRing")
	else:
		pairing=true
		launch(g,2,ORIGINS[2])
		launch(g,3,ORIGINS[3])
		g.sound.song("ship")
		g.calls.once(g,"sunPair")
		patrol.relay.escort(g,self)
		tell(g,"两架日鸟分别飞向西南和东北    /    选择追击方向",5.)
		if g.host.highlights:
			g.movie("sunbird",3.62,Vector3.ZERO,"SUNBIRD")
	if not g.target or g.target.retreat:g.selection.assist(g)

func _position(g)->Vector3:
	var axis:=M.route(g.pos,M.bearing(g.front),"corona")
	var p:Vector3=g.pos+M.direction(axis,.13)*3590.
	p.y=clampf(p.y,2150.,5270.)
	return p

func _ace(g):
	if released:return
	released=true
	g.phase=3
	g.stage_time=0.
	var p:Vector3=contact if through>=0 else _position(g)
	leader=_spawn(g,"CORONA",p,g.pos,0,1)
	g.boss=leader
	if taken==4:
		leader.guard=.0
		leader.armor_time=11.
		g.ruptured=11.
		g.guard_breaks+=1
	g.sound.song("core")
	g.sound.say("sunAce"+(" sunFull"+g.host.partner() if taken==4 else ""),true)
	if not runs and not drops:
		g.selection.assist(g,leader)
	if g.host.highlights:g.movie("corona",4.04,p,"CORONA  01")
	tell(g,"日冕进场    /    还可以抢回最后一枚碎片" if taken<4 and not lost else "日冕进场    /    击破机械架势后切换搭档",5.)
	g.foreshadow.reveal(g,4)

func cancel_route(by_hand:=false):
	route={}
	manual=by_hand

func open_gates()->bool:
	return prelude and through<0 and not released and not finished

func nearest_gates(g)->Array:
	var list:=gates.duplicate()
	list.sort_custom(func(a,b):return a.pos.distance_squared_to(g.pos)<b.pos.distance_squared_to(g.pos))
	return list

func gate_label(gate:Dictionary)->String:
	return ("高空门  0%d   补充 SP" if gate.id%2 else "低空门  0%d   修复 30")%(gate.id+1)

func _enter_ring(g,gate:Dictionary):
	through=gate.id
	if route.has("heat"):cancel_route()
	if through%2:
		free_cast=true
		g.special=0.
		g.familiar_sp.refill()
	else:
		g.health=minf(100.,g.health+30.)
		g.recharge=0.
		g.duo.charge(g,35.)
	field.pickup(g,gate.pos)
	contact=_position(g)
	g.foreshadow.begin(g,4,contact)
	tell(g,"高空门    /    特武已就绪，首次使用后立刻再装填" if free_cast else "低空门    /    修复 30%，干扰就绪，同步 +35",4.2)

func ward(g,u,own:bool)->float:
	if u in patrol.actors:return patrol.ward(g,self,u)
	if not runs.has(u) or not runs[u].towing:return 1.
	if own and g.pos.distance_squared_to(u.pos)<=1850.*1850.:return 1.
	if own and shield_flash<=0.:
		shield_flash=.65
		g.calls.once(g,"sunGuard")
		for i in 12:
			var a:=Vector2.from_angle(i*TAU/12.)
			var b:=Vector2.from_angle((i+1)*TAU/12.)
			g.fx.streak(u.pos+u.body.basis*Vector3(a.x,a.y,.0)*63.,u.pos+u.body.basis*Vector3(b.x,b.y,.0)*63.,5.,GOLD)
		tell(g,"金线保护    /    接近至 1850 m 或击落牵引僚机",1.7)
	return .12

func priority(g)->bool:
	if refraction.live and not route.has("reverse") and not route.has("left"):
		route={"reverse":true,"pos":refraction.core}
		return true
	if route.has("reverse"):
		cancel_route()
		g.target=leader
		g.duo.focus(leader)
		return true
	if patrol.kind:
		if patrol.relay.route(g,self,patrol):return true
		patrol.guide(g,self,true)
		return true
	var items:=[]
	for u in runs:
		if u.alive and not u.retreat:items.append(u)
	if released and leader.alive:items.append(leader)
	for drop in drops:items.append(drop)
	if open_gates():items.append_array(nearest_gates(g))
	if not items:return false
	var i:=items.find(route if route else g.target)
	var target=items[(i+1)%items.size()]
	cancel_route()
	if target is Dictionary:
		route=target
		tell(g,"导航    /    "+(gate_label(target) if target.has("heat") else "回收金色碎片"),1.4)
	else:
		g.target=target
		g.lock=0.
		g.scan=0.
		g.duo.focus(target)
		if open_gates() and target in runs:g.calls.once(g,"sunDouble")
	return true

func _retire(g,u):
	# A stolen treasure and a lost courier are different from a kill.
	# Neither grants a kill, a death camera nor a chain bonus.
	u.last_position=u.pos
	u.retreat=true
	u.raider=false
	u.alive=false
	g.enemies.erase(u)
	if g.target==u:g.target=null
	for item in g.projectiles:
		if item.who==u:item.who=null
	u.body.queue_free()

func _stop(u):
	var run=runs[u]
	run.gate.active=false
	run.gate.heat=.0
	runs.erase(u)
	return run

func loss(g,u):
	if u in patrol.actors:
		patrol.loss(g,self,u)
		return
	if u==leader:
		refraction.clear(self)
		halo.clear()
		return
	if wing.has(u):
		var boss=wing[u]
		if runs.has(boss) and runs[boss].towing and runs[boss].relay==u:
			broken_tows+=1
			var prism:bool=runs[boss].has("prism")
			runs[boss].stall=9. if prism else 5.2
			runs[boss].towing=false
			if prism:
				g.fx.streak(u.pos,boss.pos,17.,AQUA)
				g.fx.orb(boss.pos,124.,AQUA)
				g.recharge=.0
				g.duo.charge(g,16.)
			g.calls.once(g,"sunWeak")
			tell(g,"光链反噬    /    日鸟失速 9 秒    干扰已恢复" if prism else "牵引中断    /    日鸟失速",2.)
		wing.erase(u)
		return
	if not runs.has(u) or finished:return
	var run=_stop(u)
	var drop={"id":run.id,"pos":u.pos,"left":[65.,53.,45.][g.host.difficulty],"origin":u.pos,"v":u.vel*.57}
	drops.append(drop)
	if not route and (g.target==u or not runs):
		manual=false
		route=drop
		g.calls.once(g,"sunDrop")
	tell(g,"碎片脱落    /    靠近 600 m 回收，角色可隔 1300 m 吸取",4.)

func _collect(g,p:Vector3,grab:bool):
	field.pickup(g,p)
	taken+=1
	if grab:
		thefts+=1
		if g.calls.once(g,"sunGot"+g.host.partner()):g.calls.once(g,"sunSlip")
	g.bonus+=1460 if grab else 1000
	g.duo.charge(g,28. if grab else 19.)
	g.special=maxf(.0,g.special-4.)
	if g.host.sp_mode==1:g.familiar_sp.refill(2.)
	g.health=minf(100.,g.health+6.)
	if taken==4:
		if not released:g.calls.once(g,"sunPerfect")
		if released and leader.alive:
			var was_guarded:bool=leader.guard>0.
			leader.guard=.0
			leader.armor_time=11.
			leader.alert=.0
			g.ruptured=11.
			if was_guarded:g.guard_breaks+=1
			g.aegis.touch(g,leader,was_guarded,true,true,leader.pos,true)
		tell(g,"四枚全部回收    /    日冕破防" if released else "四枚全部回收    /    日冕入场即破防",3.6)
	else:
		tell(g,("直接夺取" if grab else "回收成功")+"    %d / 4    +%d"%[taken,1460 if grab else 1000],2.45)
	if taken==3:
		prelude=true
		wait=-1.
		manual=false
		g.sound.spoken.clear()
		g.sound.say(("sunNarrow " if lost else "")+"sunGate sunHigh")
		tell(g,"日轮门已开启    /    高空补充特武    低空修复机体",5.6)

func _miss(g,p:Vector3):
	field.escape(g,p)
	lost+=1
	# The fourth bird can escape before or after Corona enters. Its
	# fragment is optional once the gate has been unlocked.
	if taken>=3:
		g.sound.spoken.erase("sunRun")
		g.sound.spoken.erase("sunDouble")
		if open_gates():g.calls.once(g,"sunNarrow")
		# The gate is already behind us during Corona's approach.
		tell(g,"三枚已回收    /    "+("穿过任意日轮门" if open_gates() else task()),3.6)
	elif lost==1:
		g.calls.once(g,"sunLose")
		tell(g,"碎片丢失    /    再丢失一枚即失败",4.3)

func _sail(g,dt:float):
	best_run=INF
	for u in runs.keys():
		var r=runs[u]
		var p:Vector3=u.pos
		var gate:Vector3=r.gate.pos
		var reach:float=p.distance_to(gate)
		r.gate.heat=clampf(1.-reach/maxf(1.,r.start.distance_to(gate)),.0,1.)
		r.eta=maxf(.0,reach-335.)/maxf(100.,u.vel.length())
		var d:float=g.pos.distance_to(p)
		if g.pulse>.0 and d<=1480. and not last_pulse:
			r.stall=6.
			if r.towing:broken_tows+=1
			r.towing=false
			tell(g,"干扰成功    /    日鸟减速 6 秒",2.)
		if not r.seen and 335.<reach and reach<2130. and taken<3:
			r.seen=true
			g.calls.once(g,"sunRun")
			tell(g,"日鸟接近日轮门    /    立即截击",2.)
		if g.human and not g.duo.recall and d<=900. and g.clear_path(g.pos,p):
			r.steal+=dt
			for j in 5:
				var t:=fposmod(j*.2+elapsed*1.25,1.)
				g.fx.streak(p.lerp(g.pos,t),p.lerp(g.pos,minf(1.,t+.096)),2.5,AQUA)
			if r.steal>=.72:
				_stop(u)
				_retire(g,u)
				_collect(g,p,true)
				continue
		else:r.steal=maxf(.0,r.steal-2.*dt)
		if reach<=335.:
			_stop(u)
			_retire(g,u)
			_miss(g,p)
			continue
		if d<1820. and not g.human and not thefts:g.calls.once(g,"sunHint"+g.host.partner())
		best_run=minf(best_run,r.eta)
	last_pulse=g.pulse>0.
	for pickup in drops.duplicate():
		pickup.left-=dt
		pickup.pos+=pickup.v*dt
		pickup.v*=exp(-dt*.73)
		var p:Vector3=pickup.pos
		var nearest:Vector3=Geometry3D.get_closest_point_to_segment(p,previous_player,g.pos) if previous_player.distance_squared_to(g.pos)<500.*500. else g.pos
		var dist:float=p.distance_to(nearest)
		if dist<=(1300. if g.human else 600.) and g.clear_path(g.pos,p):
			_collect(g,p,false)
		elif pickup.left<=0.:_miss(g,p)
		else:continue
		drops.erase(pickup)
		if route==pickup:cancel_route()
	if not route and not manual and not released:
		if drops and not runs:route=drops[0]
		elif open_gates() and not g.rival.active() and (not runs or not g.target in runs):
			route=nearest_gates(g)[0]
	if open_gates() and left>0.:
		for gate in gates:
			if g.pos.distance_squared_to(gate.pos)<=365.*365.:
				_enter_ring(g,gate)
				break
	previous_player=g.pos

func tick(g,dt:float):
	if finished:
		finish_delay-=dt
		sunset=move_toward(sunset,0.,dt*.32)
		g.sky.eclipse(sunset)
		field.advance(g,dt,gates,drops)
		if finish_delay<=0.:g.ended(true,"日蚀追猎    /    追猎成功")
		return
	elapsed+=dt
	left=maxf(.0,deadline-elapsed)
	g.air.age=elapsed
	linger-=dt
	shield_flash-=dt
	if free_cast and g.special>0.:
		free_cast=false
		if g.host.sp_mode==1:g.familiar_sp.refill(1.)
		else:g.special=0.
		tell(g,"日轮充能    /    特武已再次就绪",2.)
	_sail(g,dt)
	if through>=0 and not released and not g.foreshadow.begin(g,4,contact):_ace(g)
	if lost>1:
		g.ended(false,"两枚太阳碎片已丢失")
		return
	if completed():
		finished=true
		g.phase_done=true
		for u in g.enemies:u.retreat=true
		g.target=null
		g.projectiles.clear()
		g.incoming.clear()
		cancel_route()
		finish_delay=3.6
		tell(g,"日冕已坠毁    /    带着碎片返航",3.4)
		return
	if left<=0.:
		g.ended(false,"日蚀结束前未完成追猎")
		return
	if not released:
		var active:bool=patrol.advance(g,self,dt)
		if not prelude and not active and not runs and not drops and launched<4:
			leg_start(g,1 if launched==1 else 3)
	if prelude:sunset=move_toward(sunset,1. if released else .79,dt*.22)
	else:sunset=move_toward(sunset,.115*leg,dt*.06)
	g.sky.eclipse(sunset)
	refraction.advance(g,self,dt)
	if refraction.live:halo.wait=maxf(.7,halo.wait)
	halo.advance(g,dt,leader)
	if halo.live and not burst:
		burst=true
		g.calls.once(g,"sunWheel")
	elif halo.live and burst and halo.age<.05 and elapsed>0. and not g.sound.words and not g.sound.spoken:g.calls.once(g,"sunBurst")
	field.advance(g,dt,gates,drops)

func radar(chart):
	if refraction.live:
		for line in refraction.lines:
			chart.h.draw_line(chart._project(line[0]),chart._project(line[1]),RED,2.)
		chart.h.draw_arc(chart._project(refraction.core),7.,0.,TAU,24,AQUA,2.,true)
	for fold in patrol.relay.folds:chart.h.draw_arc(chart._project(fold.pos),7.,0.,TAU,24,AQUA,2.,true)
	if patrol.relay.vane:chart.h.draw_circle(chart._project(patrol.relay.vane.pos),4.,GOLD)
	for site in patrol.sites:
		if site.clear or not chart._wide and site!=patrol.chosen:continue
		var q:Vector2=chart._project(site.pos)
		chart.h.draw_arc(q,10. if site==patrol.chosen else 7.,.35,5.93,28,AQUA if site.open else GOLD,2.,true)
		if chart._wide and patrol.kind==4 and site.alarm>=0. and not site.jumped:
			chart.h.draw_dashed_line(q,chart._project(patrol.EXITS[site.id]),AQUA,1.4,7.)
	for item in patrol.rescue:
		var q:Vector2=chart._project(item.pos)
		chart.h.draw_line(q-Vector2.UP*4.,q+Vector2.UP*4.,AQUA,2.)
		chart.h.draw_line(q-Vector2.RIGHT*4.,q+Vector2.RIGHT*4.,AQUA,2.)
	for gate in gates:
		var q:Vector2=chart._project(gate.pos)
		if open_gates():
			chart.h.draw_arc(q,10. if gate==route else 6.,0.,TAU,24,AQUA if gate.id%2 else GOLD,2.5,true)
		elif gate.active or chart._wide:
			chart.h.draw_arc(q,8. if gate.active else 4.,0.,TAU,24,RED if gate.active else Color(GOLD,.45),2.,true)
	for u in runs:
		var r=runs[u]
		if chart._wide:
			chart.h.draw_dashed_line(chart._project(u.pos),chart._project(r.gate.pos),Color(GOLD,.63),1.5,5.)
	for d in drops:
		var q:Vector2=chart._project(d.pos)
		chart.h.draw_colored_polygon([q+Vector2.UP*8.,q+Vector2.RIGHT*5.,q+Vector2.DOWN*8.,q+Vector2.LEFT*5.],GOLD)

func _drive(g,u,goal:Vector3,dt:float,speed:float,turn:float):
	var f:Dictionary=u.motion
	if u.alert>0.:
		goal=u.pos+M.direction(f.escape,f.rise)*1650.
		turn=2.32 if u.important else 1.67
		speed+=22.
	elif f.opening>.16 and not u.raider:
		goal=u.pos+M.direction(f.level,.05)*950.
		turn=.95
	if Vector2(u.pos.x,u.pos.z).length()>14600.:
		goal=Vector3(0.,2600.,0.)
	g.steer_plane(u,goal,dt,speed,turn)
	f.yaw=M.bearing(u.vel)
	f.pitch=asin(clampf(u.vel.normalized().y,-1.,1.))
	f.bank=u.body.basis.get_euler().z

func _run(g,u,r:Dictionary,dt:float):
	r.duration+=dt
	r.stall=maxf(.0,r.stall-dt)
	var destination:Vector3=r.gate.pos
	var d:=destination.distance_to(u.pos)
	var ahead:Vector3=u.pos.direction_to(destination)
	var side:Vector3=ahead.cross(Vector3.UP).normalized()
	var dodge:=sin(r.duration*.24+u.phase)
	var goal:Vector3=destination+side*minf(940.,d*.125)*dodge
	goal.y+=minf(400.,d*.07)*sin(r.duration*.38)
	if r.id==1 and d>2000.:
		# The second courier dives into the red-rock trough, then climbs
		# back to the eastern high gate. Leave room for its trailing wing.
		var entry:Vector3=r.start
		var progress:=clampf(1.-d/entry.distance_to(destination),.0,1.)
		var dip:=smoothstep(.0,.115,progress)*(1.-smoothstep(.51,.79,progress))
		if dip>0.:
			goal=u.pos+(goal-u.pos).limit_length(1750.)
			var probe:Vector3=u.pos+ahead*920.
			var floor_:float=maxf(g.sky.height_at(u.pos.x,u.pos.z),g.sky.height_at(probe.x,probe.z))
			goal.y=lerpf(goal.y,maxf(floor_+385.,965.+125.*dodge),dip)
	if d<1700.:
		goal=destination
		u.alert=0.
	var mate=r.relay
	var tow:bool=mate and mate.alive and not mate.retreat and r.stall<=0. and mate.pos.distance_squared_to(u.pos)<1480.*1480. and mate.alert<=0.
	r.towing=tow
	var speed:float=[131.,154.,176.][g.host.difficulty]
	if r.id>=2:speed*=.92
	if r.stall>0.:
		u.alert=.0
		speed=92.
		r.burn=.0
	elif tow:
		var cycle:float=fposmod(maxf(.0,r.duration-3.),14.)
		r.burn=smoothstep(2.,3.7,cycle)*(1.-smoothstep(7.5,8.7,cycle))
		speed+=82.*r.burn
		if r.towing:
			if r.has("prism"):
				g.fx.streak(mate.pos,u.pos,4.2,AQUA)
			var a:Vector3=mate.pos+Vector3.UP*4.
			var b:Vector3=u.pos+Vector3.UP*4.
			g.fx.streak(a,b,1.66,Color(GOLD,.66))
			for i in 5:
				var t:=fposmod(i*.2+elapsed*.95,1.)
				g.fx.streak(a.lerp(b,t),a.lerp(b,minf(1.,t+.071)),4.,GOLD)
			if r.burn>.05:
				for sign_ in [-1.,1.]:
					var trail:Vector3=u.pos+u.body.basis*Vector3(sign_*15.,2.,16.)
					g.fx.streak(trail,trail+u.body.basis.z*minf(140.,122.*r.burn),5.,Color(GOLD,.68))
	else:r.burn=.0
	Frame.animate(u,elapsed,r.burn)
	_drive(g,u,goal,dt,speed,.99)

func fly(g,u,dt:float):
	if dt<=0. or not u.motion:return
	if u.retreat:
		_drive(g,u,u.pos+Vector3(300.,820.,-1530.),dt,241.,.68)
		return
	if u in patrol.actors:
		patrol.fly(g,self,u,dt)
		return
	if runs.has(u):
		_run(g,u,runs[u],dt)
		return
	var ace:bool=u==leader
	var master=wing.get(u)
	var side:float=u.motion.side
	var d:float=u.pos.distance_to(g.pos)
	var angle:float=u.phase+elapsed*(.34 if ace else .235)
	var goal:Vector3
	var speed:=195.
	var turn:=1.12
	if master and runs.has(master) and runs[master].relay==u and runs[master].stall<=0.:
		# The tow has to be flown. A fighter forced to evade loses contact.
		var socket:Vector3=master.pos+master.body.basis*Vector3(side*590.,165.+cos(angle)*96.,-350.)
		var along:float=(socket-u.pos).dot(master.vel.normalized())
		goal=socket+master.vel*1.9
		speed=clampf(master.vel.length()+along*.55,116.,298.)
		turn=1.52
	else:
		var wingtip:=Vector3(sin(angle)*1510.*side,cos(1.4*angle)*640.,cos(angle)*1190.)
		goal=g.pos+g.velocity*.71+wingtip*(1.24 if d<720. or ace and sin(angle)>.28 else .49)
		goal.y=clampf(goal.y,1340.,5600.)
		if ace:
			speed=231. if d>1550. else 177.
			turn=1.49
			if refraction.live:
				speed=286.
				goal=g.pos+wingtip*.82
			if halo.live:
				goal=u.pos+u.vel*2.2+Vector3.UP*80.
				turn=.6
		elif d>4150.:speed=269.
	_drive(g,u,goal,dt,speed,turn)
	if not ace:
		var charge:float=runs[master].burn if master in runs and runs[master].relay==u else .0
		Frame.animate(u,elapsed,charge)
	if not ace or not halo.live:g.cues.turn(g,u,dt)

func cinema(g,dt:float):
	halo.advance(g,dt,null)
	var t:=clampf(1.-g.cut_left/g.cut_duration,.0,1.)
	var ease:=smoothstep(.0,1.,t)
	if g.cut=="sunbird" or g.cut=="corona":
		var ace:bool=g.cut=="corona"
		var u=leader if ace else runs.keys()[0 if t<.51 else 1]
		var frame:Basis=u.body.basis
		var size:=1. if ace else 3.3
		var arc:float=lerpf(1.26,-.61,ease) if ace else lerpf(.68,-.14,t*2.) if t<.51 else lerpf(-2.63,-1.59,(t-.51)*2.)
		var eye:=Vector3(sin(arc),.26+.115*sin(t*PI),-cos(arc))*size*lerpf(53.,35.,ease)
		g.cam.position=u.pos+frame*eye
		g.cam.look_at(u.pos+frame*Vector3(4.2*size,1.*size,.0))
		g.cam.fov=lerpf(42.,53.,ease)
		for sign_ in [-1.,1.]:
			var p:Vector3=u.pos+frame*Vector3(sign_*2.15*size,.0,5.*size)
			g.fx.streak(p,p+frame.z*261.,.74*size,Color("ff8c34"))
		if ace:
			var sunward:=Vector3(.25,.163,-1.).normalized().rotated(Vector3.UP,lerpf(-.51,-.18,ease))
			g.cam.position=u.pos-sunward*lerpf(56.,39.,ease)+Vector3.UP*lerpf(6.,-4.,ease)
			g.cam.look_at(u.pos+Vector3(-6.,1.,-1.))
			sunset=lerpf(.79,1.,ease)
			g.sky.eclipse(sunset)
	else:
		var body:Node3D=g.pilot if g.human else g.hero
		var scale_:float=.18 if g.human else 1.
		var anchor:Vector3=body.global_position
		g.cam.position=anchor+body.global_basis*Vector3(22.-t*37.,4.+t*3.,-29.-t*16.)*scale_
		g.cam.look_at(anchor)
		g.cam.fov=45.
