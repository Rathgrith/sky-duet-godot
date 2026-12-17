extends RefCounted
## The request is local to one sortie. The bridge and its moving collider
## always use the same clock, including the exit after a successful escort.
const M=preload("res://air/motion.gd")
const IDS:=["SHRIKE","MAGPIE"]
const PILOTS:=["shrike","magpie"]
const START:=Vector3(-2330.,1206.,-2740.)
const MEET:=START+Vector3(0.,994.,0.)
const BOARD:=219./92.
const CROSS:=51.
const SWITCH:=22.
enum Phase { READY, ROUTE, ENTRY, PASS, DONE }
var state:=Phase.READY
var solo:=false
var route:Dictionary={}
var seen:=false
var offered:=.0
var shift:=.0
var elapsed:=.0
var integrity:=3
var bank:=0
var kills:=0
var counters:=0
var dispatch:=0
var strikes:=0
var actor
var pattern
var coach
var mark:=0
var next:=-1.
var fading:=[]
var notice:=.0
var result:=""
var complete:=false
var penalty:=.0
var held:=-1.
var chord:=false

func active()->bool:
	return state==Phase.ENTRY or state==Phase.PASS

func permitted(g)->bool:
	return g.mission==1 and not g.host.intel.flight.active and not g.host.practice and g.host.assault!=2 and not g.down and not g.ridge.complete and g.ridge.points<g.quota

func _relay(g,key:String):
	if g.down or g.ridge.complete or not g.sound.available(key) or g.calls.seen.has(key):return
	g.calls.seen[key]=true
	g.sound.spoken.push_front(key)

func _pin(g):
	if not actor or not actor.alive:return
	var old=g.target
	g.ridge.focus(g,actor)
	g.selection.pinned=actor
	if old!=actor:g.selection.remember(g,old,false)

func command(g,dt:float)->bool:
	if chord and not Input.is_action_pressed("sp"):chord=false
	var pad:=Input.is_action_pressed("standard") and Input.is_action_just_pressed("sp")
	var tap:=pad or Input.is_action_just_pressed("assist_wing")
	if not permitted(g) or state==Phase.DONE or g.rescue.active or g.rival.active():return false
	if tap:
		chord=pad
		if pad:
			g.view_command=true
			g.view_blocked=true
			g.view_held=.0
			g.map_open=false
		if state==Phase.READY:
			state=Phase.ROUTE
			route={"pos":MEET}
			seen=true
			g.sound.spoken.erase("railCall")
			_relay(g,"railGuide")
			g.announced("白鹭号    /    飞往西桥口",2.)
		elif state==Phase.ROUTE:
			route.clear()
			state=Phase.READY
			g.sound.spoken.erase("railGuide")
			g.announced("取消引导    /    继续原任务",1.4)
		elif state==Phase.PASS:
			_pin(g)
			held=.0
		g.sound.play("ok",-10.,1.17)
	if held>=.0:
		if Input.is_action_pressed("assist_wing") or chord and Input.is_action_pressed("standard"):
			held+=dt
			if held>=.86:_finish(g,false,true)
		else:held=-1.
	return tap

func _clock(g):
	g.sky._landmarks.sync_train(g.ridge.age+shift)

func _enter(g):
	route.clear()
	state=Phase.ENTRY
	coach=load("res://express/rail/heron.gd").new()
	coach.setup(g)
	g.sound.spoken.erase("railGuide")
	if not solo and g.host.highlights:
		g.movie("heron",3.6,START,"WHITE HERON")
		_relay(g,"railStart")
		coach.shot(g,.0)
	else:depart(g)

func depart(g):
	if state!=Phase.ENTRY:return
	state=Phase.PASS
	shift=BOARD-g.ridge.age
	_clock(g)
	coach.advance(g,.0,integrity,false)
	_spawn(g,mark)

func exercise(g,which:int):
	solo=true
	mark=which
	_enter(g)

func _spawn(g,index:int):
	mark=index
	strikes=0
	dispatch=0
	next=-1.
	var center:Vector3=g.sky._landmarks._train.position
	var point:=center+(Vector3(780.,720.,-750.) if not index else Vector3(-600.,720.,860.))
	point.y=maxf(point.y,g.sky.height_at(point.x,point.z)+450.)
	actor=g.new_unit("GUARD",point,4+index,false,-1)
	actor.name_=IDS[index]
	actor.guard=175. if not index else 180.
	actor.armor=actor.guard
	actor.hp=590. if not index else 700.
	actor.health=actor.hp
	actor.value=1300 if not index else 1500
	actor.radius=25.
	# Both interceptors own their spell pattern, including in solo practice.
	actor.body.set_meta("sigil_kind","")
	actor.cued=true
	actor.body.position=point
	var yaw:=M.bearing(Vector3(-1.,0.,.32) if not index else Vector3(1.,0.,-.31))
	M.enter(actor,yaw,-.08,194.,yaw,1,0)
	actor.body.basis=M.attitude(yaw,-.08)
	pattern=load("res://express/"+PILOTS[index]+"/flight.gd").new()
	pattern.setup(g,actor)
	_pin(g)
	_relay(g,"railChain" if index else "railDart")
	g.sound.play("move",-6.,.84 if index else 1.17)

func fly(g,u,dt:float):
	if state!=Phase.PASS or u!=actor:return
	pattern.advance(g,u,dt,g.sky._landmarks._train.position)
	_observe(g)

func jam(g):
	if not actor or state!=Phase.PASS:return
	pattern.jam(g,actor)
	_observe(g)

func _observe(g):
	if pattern.counters>dispatch:
		counters+=pattern.counters-dispatch
		dispatch=pattern.counters
		_relay(g,"railSever" if mark else "railCatch"+g.host.partner())
	if pattern.strikes>strikes:
		integrity=maxi(0,integrity-(pattern.strikes-strikes))
		strikes=pattern.strikes
		penalty=.66
		g.sound.play("impact",-4.,.74)
		if integrity==1:_relay(g,"railLast")
	if pattern.casting and not g.sound.words and not g.sound.spoken:
		_relay(g,"railThread" if mark else "railFeather")

func _leave(g):
	if not actor:return
	pattern.clear(g)
	actor.offline=true
	actor.retreat=true
	fading.append([actor,2.8])
	if g.target==actor:g.ridge.focus(g,null)
	if g.selection.pinned==actor:g.selection.pinned=null
	actor=null

func _fade(g,dt:float):
	for i in range(fading.size()-1,-1,-1):
		var u=fading[i][0]
		fading[i][1]-=dt
		if not u.alive or fading[i][1]<=0.:
			u.alive=false
			g.enemies.erase(u)
			if is_instance_valid(u.body):u.body.queue_free()
			fading.remove_at(i)
		else:
			u.vel=u.vel.lerp((-u.body.basis.z+Vector3.UP*.69).normalized()*336.,1.-exp(-dt*2.5))
			u.pos+=u.vel*dt
			g.animate_traffic(u,dt,.31,true)

func defeat(g,u):
	if u!=actor or not actor:return
	pattern.clear(g)
	kills+=1
	actor=null
	if mark==0 and not solo:next=elapsed+3.2

func _close_lines(g):
	for key in ["railGuide","railStart","railCall","railChain","railDart","railThread","railFeather","railLast"]:
		g.sound.spoken.erase(key)

func _finish(g,win:bool,aborted:=false):
	if state!=Phase.PASS:return
	held=-1.
	state=Phase.DONE
	complete=win
	notice=4.6
	_leave(g)
	_close_lines(g)
	if solo:return
	if win:
		bank=1200+integrity*700+mini(2,counters)*500
		g.score+=bank
		g.ridge.points+=bank
		g.health=minf(100.,g.health+15.)
		g.special=.0
		g.familiar_sp.refill()
		result="护送成功   +%d   /   补给完成"%bank
		_relay(g,"railSafe")
		if integrity==3 and g.sound.available("railBye"+g.host.partner()):g.sound.say("railBye"+g.host.partner())
		g.sound.play("ok",-5.,1.27)
	else:
		result="移交护送   /   返回原任务" if aborted else "列车迫停   /   继续原任务"
		_relay(g,"railGone" if aborted else "railStop")
		g.sound.play("move",-7.,.79)
	if not g.target:g.ridge.acquire(g)

func secure(g):
	_close_lines(g)
	if actor:_leave(g)
	if coach:coach.clear(g)
	coach=null
	route.clear()
	state=Phase.DONE

func advance(g,dt:float):
	if fading:_fade(g,dt)
	penalty=maxf(.0,penalty-dt)
	if state==Phase.DONE:
		if not integrity and notice>0.:shift-=dt
		notice=maxf(.0,notice-dt)
		if coach:
			if notice<=0.:
				coach.clear(g)
				coach=null
			else:coach.advance(g,dt,integrity,false)
		return
	if g.ridge.complete or g.down or g.phase_done or not solo and not permitted(g):return
	if state==Phase.READY:
		if not seen and g.ridge.age>12. and not g.rival.active() and not g.ridge.storm.guiding and not g.sound.spoken and not g.sound.words and g.foreshadow.sector<0:
			seen=true
			offered=10.
			_relay(g,"railCall")
		offered=maxf(.0,offered-dt)
		return
	if state==Phase.ROUTE:
		if g.rival.active():
			route.clear()
			state=Phase.READY
			return
		if g.pos.distance_to(MEET)<2160. and g.foreshadow.sector<0 and not g.ridge.storm.guiding and not g.ridge.pulse and not g.sigil.active and not g.cut and not g.duo.recall and g.detach<=0. and g.return_t<=0.:
			_enter(g)
		return
	if state!=Phase.PASS:return
	elapsed+=dt
	# The thief speaks from beyond the bridge before it becomes targetable.
	if not solo and not mark and (next>=0. or elapsed>=SWITCH-3.2):
		_relay(g,"railChain")
	if integrity<=0:_finish(g,false)
	elif solo:
		if not actor:_finish(g,true)
		elif elapsed>=CROSS:_finish(g,false)
	elif not actor and mark==1 or elapsed>=CROSS:_finish(g,true)
	elif not mark and (next>=0. and elapsed>=next or elapsed>=SWITCH):
		_leave(g)
		_spawn(g,1)
	if coach:coach.advance(g,dt,integrity,pattern!=null and actor!=null and pattern.casting)
