extends RefCounted
## Optional named contacts. A radio offer is inert until the player answers.
## Each sortie owns one lifetime; a retry constructs a new controller.
const Sheet=preload("res://rival/ledger.gd")
const Shot=preload("res://rival/pass.gd")
const Motion=preload("res://air/motion.gd")
const Paint=preload("res://aircraft.gd")
const PATHS:=["sky/kestrel","sky/vesper","polar/petrel","polar/helios"]
const LIMIT:=64.
enum Stage {WAIT, OFFER, APPROACH, FIGHT, EXIT, WON, DONE}
var stage:=Stage.WAIT
var slot:=-1
var age:=0.
var left:=0.
var held:=-1.
var seen:=false
var acquired:=false
var bonus:=.0
var rewarded:=0
var practice:=false
var actor
var pattern
var reel:=Shot.new()
var victory:=""

func begin(g):
	if g.host.training or g.host.practice or g.host.intel.flight.active:return
	if g.mission==1 and g.host.assault==2:return
	slot=Sheet.CHAPTER.find(g.mission)

func available(g)->bool:
	if practice:return not g.down
	if slot<0 or g.down or g.phase_done:return false
	match slot:
		0:return g.phase==5 and g.air.scene=="knight" and not g.air.pending
		1:return not g.ridge.complete and g.ridge.points<g.quota
		2:return g.ferry and not g.ferry.released and g.foreshadow.sector!=3
		3:return g.solstice and g.solstice.through<0 and not g.solstice.released
	return false

func unlocked(g)->bool:
	match slot:
		0:return g.air.remaining(g) in [1,2] and g.air.total==4
		1:return g.ridge.bases>0
		2:return g.ferry.operations.cracked>=2
		3:return g.solstice.taken==4
	return false

func active()->bool:
	return stage==Stage.FIGHT or stage==Stage.APPROACH

func _pin(g):
	if not actor or not actor.alive or actor.retreat:return
	if slot==2:g.ferry.operations.cancel_route()
	# Temporarily leave gate guidance without changing the pilot's
	# automatic/manual preference. The hunt resumes it once we leave.
	if slot==3 and not practice:g.solstice.cancel_route(g.solstice.manual)
	if g.target!=actor:
		var old=g.target
		g.target=actor
		g.lock=0.
		g.scan=0.
		g.duo.focus(actor)
		g.selection.remember(g,old,false)
	g.selection.pinned=actor

func command(g,dt:float):
	if slot<0 or practice or slot==1 and g.ridge.express.active():return
	var modifier:=Input.is_action_pressed("standard")
	var combo:=modifier and Input.is_action_just_pressed("select_enemy")
	if (combo or Input.is_action_just_pressed("rival_call")) and (active() or stage==Stage.OFFER):
		if combo:
			g.target_blocked=true
			g.view_command=true
			g.view_blocked=true
			g.view_held=0.
			g.track_held=0.
			g.map_open=false
		if stage==Stage.OFFER:
			respond(g)
		else:
			_pin(g)
			held=.0
	if held>=.0:
		if Input.is_action_pressed("rival_call") or modifier and Input.is_action_pressed("select_enemy"):
			held+=dt
			if held>=.86:retire(g,true)
		else:held=-1.

func respond(g):
	if stage!=Stage.OFFER or not available(g):return
	stage=Stage.APPROACH
	age=.0
	held=-1.
	g.sound.play("ok",-7.,1.15)
	# If the invitation is still waiting for the channel, the player has
	# already acknowledged it. Keep the current speaker, drop only our cue.
	g.sound.spoken.erase("rivalFind%d"%slot)
	if not seen and not g.sound.duration and not g.sound.words:g.calls.once(g,"rivalFly")
	left=clampf(maxf(2.45,g.sound.duration+.16),2.45,4.4)

func _point(g)->Vector3:
	var yaw:=Motion.route(g.pos,Motion.bearing(g.front),"climb")
	var p:Vector3
	for x in [0.,.52,-.52,1.04,-1.04,PI]:
		p=Motion.local(g.pos,yaw+x,-230.+slot*108.,clampf(g.front.y*1700.,-400.,380.)+180.,2110.)
		p.y=clampf(p.y,maxf(710.,g.sky.height_at(p.x,p.z)+565.),6470.)
		if g.clear_path(g.pos,p):break
	return p

func _launch(g):
	if stage!=Stage.APPROACH:return
	stage=Stage.FIGHT
	age=0.
	left=LIMIT
	var p:=_point(g)
	actor=g.new_unit("GUARD",p,slot,false,-1)
	actor.name_=Sheet.IDS[slot]
	actor.health=980. if practice else 980.*g.drill.ACE_HULL*g.drill.TIERS[g.host.difficulty]
	actor.hp=actor.health
	actor.armor=335.
	actor.guard=actor.armor
	actor.value=2200
	actor.radius=24.
	actor.important=true
	actor.aux=false
	actor.body.basis=Motion.attitude(Motion.bearing(g.pos-p)+.18)
	actor.vel=-actor.body.basis.z*166.
	Paint.set_livery(actor.body,6+slot)
	pattern=load("res://rival/"+PATHS[slot]+".gd").new()
	pattern.setup(g,actor)
	_pin(g)
	var key:="rivalDuel%d"%slot
	if g.sound.available(key):
		g.sound.spoken.push_front(key)
		g.calls.seen[key]=true
	if g.host.highlights and not practice:reel.start(g,actor,slot,false)

func retire(g,spoken:=false):
	if not active():return
	g.sound.spoken.erase("rivalDuel%d"%slot)
	held=-1.
	stage=Stage.EXIT
	age=0.
	if pattern:pattern.clear(g)
	if actor and actor.alive:
		actor.retreat=true
		actor.offline=true
		if g.target==actor:
			g.target=null
			g.lock=0.
			g.scan=0.
			g.duo.focus(null)
		if g.selection.pinned==actor:g.selection.pinned=null
	if spoken and not g.down and not g.phase_done:
		g.announced("脱离接战    /    "+Sheet.IDS[slot],1.55)
		if not g.sound.words:g.calls.once(g,"rivalLost")

func _leave(g,dt:float):
	if not actor or not actor.alive or not is_instance_valid(actor.body):
		stage=Stage.DONE
		return
	var forward:Vector3=-actor.body.basis.z
	actor.vel=actor.vel.lerp((forward+Vector3.UP*.47).normalized()*329.,1.-exp(-dt*1.72))
	actor.pos+=actor.vel*dt
	g.animate_traffic(actor,dt,.34,true)
	if age>=2.8:
		actor.alive=false
		g.enemies.erase(actor)
		actor.body.queue_free()
		stage=Stage.DONE

func defeat(g,u,own:bool):
	if not actor or u!=actor or stage!=Stage.FIGHT:return
	pattern.clear(g)
	age=0.
	held=-1.
	if not own:
		stage=Stage.DONE
		return
	stage=Stage.WON
	acquired=not practice and g.host.rivals.earn(g.host,slot)
	g.sound.spoken.erase("rivalDuel%d"%slot)
	victory=("机库涂装解锁    /    " if acquired else "游击王牌击破    /    ")+Sheet.NAMES[slot]
	if acquired:g.calls.once(g,"rivalWin"+g.host.partner())
	g.sound.play("ok",-7.,1.35)

func advance(g,dt:float):
	if slot<0 or g.cut or stage==Stage.DONE:return
	if slot==1 and g.ridge.express.active():
		if stage==Stage.OFFER:age=.0
		return
	age+=dt
	if stage==Stage.WON:
		if age>=5.:stage=Stage.DONE
		return
	if stage==Stage.EXIT:
		_leave(g,dt)
		return
	if not available(g):
		if active():retire(g)
		elif stage==Stage.OFFER:stage=Stage.DONE
		return
	if stage==Stage.WAIT:
		if not unlocked(g):return
		stage=Stage.OFFER
		age=0.
		g.sound.play("move",-9.,1.52)
	if stage==Stage.OFFER:
		if not seen and age<12. and not g.sound.words and not g.sound.spoken and g.foreshadow.sector<0:
			seen=g.calls.once(g,"rivalFind%d"%slot)
		return
	if stage==Stage.APPROACH:
		left-=dt
		if left<=0. and g.foreshadow.sector<0 and not g.duo.recall and g.detach<=0. and g.return_t<=0. and not (g.cards.power and g.cards.power.live):
			_launch(g)
		return
	if not actor.alive or actor.retreat or actor not in g.enemies:
		retire(g)
		return
	if not practice:
		left-=dt
		if left<=0.:retire(g,true)

func multiplier()->float:
	if stage!=Stage.FIGHT:return 1.
	if bonus>0.:return 1.65
	# The opening armour never blocks an attack. A successful reversal
	# bypasses it immediately and turns it into a short damage window.
	return .42 if actor.guard>0. and age<7.5 else 1.

func fly(g,u,dt:float):
	if stage!=Stage.FIGHT or u!=actor:return
	bonus=maxf(0.,bonus-dt)
	pattern.advance(g,u,dt)
	_reward(g)

func jam(g):
	if stage!=Stage.FIGHT or not actor or not actor.alive:return
	pattern.jam(g,actor)
	_reward(g)

func _reward(g):
	if pattern.counters>rewarded:
		rewarded=pattern.counters
		bonus=4.5
		if slot<2:
			g.guard_breaks+=1
			g.aegis.touch(g,actor,true,true,true,null,false)


func conceal():
	if stage!=Stage.FIGHT or not pattern:return
	if slot<2:pattern.art.hide()
	elif is_instance_valid(pattern.fx):pattern.fx.hide()

func train(g,i:int):
	practice=true
	slot=i
	stage=Stage.APPROACH
	_launch(g)

func hud(h,g):
	if slot<0 or g.cut or g.down or g.hide_hud or g.pass_cam.active or slot==1 and g.ridge.express.active():return
	if stage in [Stage.WAIT,Stage.EXIT,Stage.DONE]:return
	var tone:Color=Sheet.COLORS[slot]
	var code:String=Sheet.IDS[slot]
	var button:="[ View + Y ]" if g.host.pad else "[ 2 ]"
	var text_:=""
	match stage:
		Stage.OFFER:
			if age>15. and not g.map_open:return
			text_=("再战" if g.host.rivals.owns(slot) else "可选接战")+"    "+button
		Stage.APPROACH:text_="信号接近    %.1f"%maxf(left,.0)
		Stage.FIGHT:
			if not actor or not actor.alive:return
			if not practice:code+="   %02d s"%ceili(maxf(0.,left))
			text_=pattern.hint(g,actor)
			if bonus>0.:text_="反制    ×1.65    %.1f s"%bonus
			if held>.12:text_="按住脱离    %.1f"%maxf(0.,.86-held)
			elif practice and not text_:text_=Shot.TITLES[slot]
			elif not practice and (g.map_open or not text_):text_=button+"    再选    /    长按脱离"
		Stage.WON:text_=victory
	var y:=225. if not g.map_open else 100.
	if g.map_open and slot==1:y=157.
	var x:=36.
	if g.map_open:x=585.
	h.box(x,y,388,35,Color("031322e6"))
	h.box(x,y,3,35,tone)
	h.txt(x+13,y+23,code,15,tone,true)
	h.txt(x+376,y+23,text_,15,Color.WHITE,true,2)
	if stage==Stage.FIGHT:
		if not practice:h.box(x,y+35,388.*clampf(left/LIMIT,0.,1.),2.,tone)
		if multiplier()<1.:
			h.box(x,y+39,161,24,Color("031322d9"))
			h.txt(x+8,y+56,"强化装甲   %.1f s"%(7.5-age),14,tone,true)
