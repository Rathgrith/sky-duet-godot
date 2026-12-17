extends Node3D

const Contacts=preload("res://contacts/models.gd")
const Motion=preload("res://air/motion.gd")
const Evasion=preload("res://air/evasion.gd")
const Aircraft = preload("res://aircraft.gd")
const FX = preload("res://effects.gd")
const UP = Vector3.UP
const FWD = Vector3.FORWARD
const ALLY = ["FALCON 01","FALCON 02","STORM 01","STORM 02","SWIFT 01","SWIFT 02","DAWN 01","DAWN 02"]
const WING = [Vector3(32,2,-48),Vector3(74,19,-139),Vector3(243,-54,-385),Vector3(587,182,-732)]
const OBJECTIVE = ["拦截不明机群","侦察机护航","截击断后编队","强行突破","运输队突围","云顶遭遇战","击沉空中要塞","决战黑冠"]
const SKY_HEIGHT = 7140.0
const BOSS = "BLACK CROWN 01"

const Bastion=preload("res://citadel/bastion.gd")
var bastion=Bastion.new()
var ferry
var solstice
var record_mode:=""
var initial_wings:=0
var battle_lights=preload("res://vfx/battle_lights.gd").new()
var aegis=preload("res://contacts/aegis.gd").new()
var guard_breaks:=0
var ace_kills:=0
var epilogue:=""
var drill=preload("res://air/training.gd").new()

func training_active()->bool:
	return record_mode=="short"

func identify_sortie()->String:
	if mission==4:return "solstice"
	if mission==3:return "ferry"
	if mission==2:return ""
	if mission==1:
		if host.practice:return "ridge" if host.assault==2 else "siege" if host.assault==0 else "assault"
		return ["total","assault","rush"][host.assault]
	if host.training:return "short"
	if host.practice:return "ship" if host.start_at==6 else "crown"
	return "air"

func grade()->String:
	if not victory:return "D"
	if mission==4:return solstice.grade(self)
	if mission==3:return ferry.grade(self)
	if mission==1:return ridge.grade(self)
	if record_mode=="short":
		return "S" if time<143. and health>63. else "A" if health>41. and time<218. else "B" if health>17. else "C"
	if record_mode in ["ship","crown"]:
		var limit:=58. if record_mode=="ship" else 109.
		return "S" if time<.72*limit and health>65. else "A" if health>42. and time<limit else "B" if health>20. else "C"
	return "S" if time<540. and health>55. else "A" if health>36. and time<720. else "B" if health>14. else "C"

func clear_reward()->int:
	if mission==4:return solstice.reward(self)
	if mission==3:return ferry.reward(self)
	if mission==1:return ridge.reward(self)
	var limit:float={"ship":58.,"crown":109.,"short":230.}.get(record_mode,600.)
	var tempo:=4. if record_mode=="air" else 13.
	return roundi((health*21.+maxf(0.,limit-time)*tempo)*[.8,1.,1.5][host.difficulty]/10.)*10

var ace_fall=preload("res://citadel/art/ace_fall.gd").new()
var fairies=preload("res://shade/flight.gd").new()
var flourish=preload("res://airwaves/flourish.gd").new()
var rival=preload("res://rival/challenge.gd").new()
var cards=preload("res://magic/trophies/relay.gd").new()
var special_attack=preload("res://air/surge/surge.gd").new()
var storm_pattern=preload("res://citadel/pattern/storm.gd").new()

class Unit:
	var deck_id:=-1
	var socket:=-1
	var offline:=false
	var fuse_left:=0.
	var flash:=0.
	var stream:Dictionary={}
	var body:Node3D
	var owner_
	var depot
	var station = Vector3.ZERO
	var sail=[]
	var eye=0.
	var yard=0
	var parking = 0
	var camp:=-1
	var drive:=-1.
	var heading:=0.
	var depart:=INF
	var opened:=-30.
	var dispatch:=0.
	var last_position:=Vector3.ZERO
	var spawns = 0
	var vel = Vector3.ZERO
	var name_ = ""
	var kind = ""
	var hp = 100.0
	var health = 100.0
	var guard = 0.0
	var armor = 0.0
	var armor_time = 0.0
	var light_at:=-INF
	var feedback_at:=-1.
	var aegis_at:=-100.
	var aegis_restore:=-100.
	var delay = 0.0
	var gun = 0.0
	var phase = 0.0
	var radius = 14.0
	var value = 200
	var site = -1
	var slot = 0
	var aux=false
	var beat=0
	var cued=false
	var sea_flight=false
	var raider=false
	var retreat=false
	var drain=false
	var motion:Dictionary={}
	var important = false
	var alive = true
	var air = false
	var friend = false
	var alert = 0.0
	var hit_at = -10.
	var last_attack = -1
	var linked = -1
	var launch = 0.0
	var pos:Vector3:
		get: return body.position if is_instance_valid(body) else last_position
		set(v): body.position=v

var air=preload("res://air/campaign.gd").new()
var echoes=preload("res://air/echo/pair.gd").new()
var cinema_rig=preload("res://cinema/director.gd").new()
var escorted=0
var wing_score=0
var friend_kills=0
var host
var sound
var sky
var cam = Camera3D.new()
var fx = FX.new()
var hero
var pilot
var mission = 0
var human = false
var pos = Vector3.ZERO
var velocity = Vector3.ZERO
var front = FWD
var up = UP
var speed = 0.0
var health = 100.0
var score = 0
var kills = 0
var phase = 0
var time = 0.0
var stage_time = 0.0
var delay = 0.0
var phase_done = false
var friends = []
var enemies = []
var projectiles = []
var launches = []
var target = null
var boss = null
var recon = null
var lock = 0.0
var lock_range = 4700
var order = 0
var orders=preload("res://air/wing_orders.gd").new()
var wing_wreck=preload("res://air/wreck.gd").new()
var wing_losses:Array[Dictionary]=[]
var order_at:=-INF
var wing_alert:=""
var wing_red:=false
var wing_until:=-INF
var incoming = []
var inbound:Dictionary={}
var cues=preload("res://air/cues.gd").new()
var warning = 0.0
var threat = 0.0
var lock_warning
var lock_progress:=0.
var hit_time = 0.0
var verdict=preload("res://hud/verdict.gd").new()
var feedback = ""
var message = ""
var message_time = 0.0
var cut = ""
var cut_left = 0.0
var cut_duration = 0.0
var subject = Vector3.ZERO
var caption = ""
var invulnerable = 0.0
var shake = 0.0
var recovery = 0.0
var down = false
var victory = false
var reason = ""
var spirit = 0.0
var rider = preload("res://duet/pilot.gd").new()
var duo = preload("res://partner.gd").new()
var pulse = 0.0
var sequence = 0
var beam_time = 0.0
var burst_time = 0.0
var beam_dir = Vector3.ZERO
var crest = false
var check_half = false
var wave_count = 0
var ridge=preload("res://ground/sector.gd").new()
var ridge_fall
var scramble = preload("res://ground/scramble.gd").new()
var rescue=preload("res://air/rescue.gd").new()
var squad = preload("res://squad.gd").new()
var calls = preload("res://radio.gd").new()
var fire_sfx = 0.0
var striker = null
var tracking = false
var expert = true
var pilot_auto = true
var camera_reset = true
var detach = 0.0
var return_t = 0.0
var overdrive = 0.0

func new_unit(kind,at:Vector3,index=0,ally=false,site=-1,model=""):
	var u = Unit.new()
	sequence += 1
	u.kind = kind
	u.name_ = kind
	u.slot = sequence
	u.site = site
	u.friend = ally
	u.air = kind in ["BANDIT","JAMMER","RECON","CROWN","GUARD","FALCON","INTERCEPTOR"]
	u.phase = randf()*TAU
	u.delay = randf_range(3.0,10.0)
	if u.air:
		u.radius=27 if kind in ["CROWN","GUARD"] else 32
		u.body=Contacts.make("CROW" if model=="crow" else kind,index,ally,site,phase)
		if not u.body: u.body=Aircraft.make_jet(index,1 if ally else 2)
		u.pos = at
		u.body.basis = Basis.looking_at(front if ally else -front,UP)
		u.vel = -u.body.basis.z*170
		u.name_ = "%s %02d"%[kind,sequence]
		if ally:
			u.hp = 100
		elif kind in ["GUARD","CROWN"]:
			u.hp = 785 if kind=="CROWN" else 1590 if site==0 else 1260
			u.guard = 128 if kind=="CROWN" else 365 if site==0 else 287
			u.important = true
			u.value = 580
			u.name_ = ("BLACK CROWN " if kind=="CROWN" else "SENTRY ")+"%02d"%(site+1)
			if u.name_ == BOSS:
				u.hp = 2860
				u.guard = 420
				u.value = 1600
			if mission==0:drill.tune(self,u,u.hp,u.guard)
		elif kind=="JAMMER": u.hp = 172
		elif kind=="BANDIT": u.hp = 160
		elif kind=="INTERCEPTOR":
			u.launch = 5.0
		if kind=="RECON":
			u.hp = 100
			u.name_ = "RECON"
	else:
		u.body = Node3D.new() if model=="lantern" else preload("res://navy/fleet.gd").make_patrol(model) if model else fx.prop(kind)
		u.pos = at
		match kind:
			"CORE":
				u.name_ = ["WEST TOWER","EAST TOWER","MID TOWER","SUMMIT CORE","EAST TOWER"][site]
				u.hp = 185
				u.value = 920 if site!=3 else 1450
				u.important = true
				u.radius = 54
			"FORTRESS":
				u.radius = 84
				u.hp = 3720
				u.guard = 380
				u.value = 1800
				u.important = true
			"CARRIER","CRUISER":
				u.radius = 60 if kind=="CARRIER" else 28
				u.hp = 330 if kind=="CARRIER" else 155
				u.value = 580 if kind=="CARRIER" else 320
			"RELAY","SEAL":
				u.hp = 90
				u.value = 135
				u.radius = 25
			_:
				u.hp = 100 if kind=="HANGAR" else 49
				u.value = 170 if kind=="HANGAR" else 85
				u.radius = 22 if kind=="HANGAR" else 10
	u.health = u.hp
	u.armor = u.guard
	add_child(u.body)
	if ally: friends.append(u)
	else: enemies.append(u)
	return u

func animate_traffic(u,dt,bank,boost):
	Contacts.animate(u.body,dt,bank,boost,self,u)

func planar(v:Vector3):
	var p = Vector3(v.x,0,v.z)
	return p.normalized() if p.length_squared()>.0001 else FWD

func announced(note,duration=2.1):
	message = note
	message_time = duration

func movie(id,seconds,point,label=""):
	if id!="rival":rival.conceal()
	if mission==0 and air.rivals.live:air.rivals.clear()
	if special_attack.live:special_attack._close(self)
	seconds=cinema_rig.duration(self,id,seconds)
	cut = id
	cut_left = seconds
	cut_duration = seconds
	subject = point
	caption = label

func ended(won,why):
	if down: return
	if mission==0 and air.rivals.live:air.rivals.clear()
	if special_attack.live:special_attack.clear()
	down = true
	victory = won
	if won and mission!=2:sound.score.cue(sound,4)
	reason = why
	if won: bonus+=clear_reward()
	var call:="win" if won else "escortFail" if why in ["侦察机失联","运输队失联"] else "lost"
	epilogue=sound.lines.get(call,["",""])[1]
	if mission==4:
		solstice.finish()
		epilogue=solstice.result() if won else why
		call="sunEnd "+("sunHeat sunDay"+host.partner() if won and solstice.taken==4 and sound.available("sunHeat") else "sunBan"+host.partner()) if won else "sunLost" if solstice.lost>1 else "lost"
	elif mission==3:
		ferry.prism.clear()
		epilogue=ferry.result() if won else why
		call=("nightHome" if ferry.escaped()==3 and calls.seen.has("nightCall") else "convoyCall convoySafe" if ferry.escaped()==3 else "iceTwo") if won else "escortFail" if ferry.survivors()<2 else "lost"
	elif won and mission==1:
		epilogue=("山脊突袭" if host.assault==2 else "群山总攻 · 标准" if host.assault==1 else "群山总攻")+"达标 · 本段 %d 分"%ridge.points
		call="ridgeClimb"
	elif won and record_mode=="ship":
		epilogue="已确认要塞坠落。全队脱离风暴。"
		call="down"
	elif won and record_mode=="air":
		call="win meal curry eat"+host.partner()+" away"
	if call!="ridgeClimb" or not calls.seen.has("ridgeClimb"):
		sound.say(call,true)
	var seconds=4.4
	if won:
		seconds=1.1
		for line in sound.spoken: seconds+=sound.airtime(line)+.35
	movie("final",maxf(4.12,seconds),pos,why)
	shake = 0.0

var part = 0
var phase_clock = 0.0
var escort_left = 0.0
var gate = null
var link = null
var link_clock = 0.0
var quota = 77400
var resupply = []
var patrol = []
var terrain_units = []
var aim_point = null
var bonus = 0
var ruptured = 0.0
var convoy = []
var events_sent = {}
const LAYOUT=preload("res://ground/layout.gd")
var area_rng = RandomNumberGenerator.new()

func spawn_world():
	if mission==2: return
	initial_wings=2 if mission==4 else 4 if mission==3 else ALLY.size()
	for i in initial_wings:
		if host.start_at>0 and not host.practice:
			var saved=host.checkpoint.get("wing",[])
			if i in host.checkpoint.get("lost",[]) or saved.size()==ALLY.size() and saved[i]<=0.:
				sound.remove_wing(i)
				continue
		var ally = new_unit("FALCON",pos+Vector3((-1 if i%2 else 1)*(55+32*i),2,24+i*29),i%4,true,i)
		ally.name_ = ALLY[i]
		if host.start_at>0 and not host.practice:
			var hp_list = host.checkpoint.get("wing",[])
			if hp_list.size()==ALLY.size(): ally.hp=clampf(hp_list[i],1.,100.)
	area_rng.seed = host.ground_seed
	if mission==1:
		quota = host.QUOTA[host.assault]
		deploy_ground()
		ridge.setup(self)
		if host.route: pick_site(host.route[0])
		else: ridge.acquire(self)
		return

func land_at(v):
	v.y = maxf(sky.water_level,sky.height_at(v.x,v.z))
	return v

func station_unit(row):
	var station=land_at(Vector3(row[1],0.,row[2]))
	var u=new_unit(row[6],station,0,false,row[0])
	# All ground contacts, including replacements, use the difficulty
	# multiplier once at spawn. Their objective points stay constant.
	drill.tune(self,u,float(row[3]),0.)
	u.radius=row[4]
	u.value=row[5]
	u.heading=row[7]
	u.body.rotation.y=u.heading
	if row[8]: u.name_="AA GUN" if row[8]=="AA 光弹塔" else row[8]
	u.eye=17. if row[6]=="HANGAR" else 8. if row[9] or row[6] in ["CIWS","TANK","ARTILLERY"] else 34.
	return u

func deploy_ground():
	var towers=[]
	for i in 4:
		var core=new_unit("CORE",sky.bases[i],0,false,i)
		core.value=1600 if i==3 else 1200
		core.radius=58 if i==3 else 42
		drill.tune(self,core,970. if i==3 else 720.,0.)
		core.eye=110.
		towers.append(core)
	for row in LAYOUT.OUTPOSTS:
		var tower=station_unit(row)
		tower.owner_=towers[row[0]]
		tower.eye=1560.-tower.pos.y
		tower.body.scale=Vector3.ONE*1.6
	if host.assault!=2:
		var relay
		for row in LAYOUT.CAMPS:
			var post=station_unit(row)
			post.eye=1560.-post.pos.y
			if post.kind=="RELAY": relay=post
			else: post.owner_=relay
		for row in LAYOUT.DEPOTS:
			var hangar=station_unit(row)
			hangar.yard=row[9]
			hangar.spawns=8 if host.assault==1 else 9999
			for k in 12: add_car(hangar,k,false)
	LAYOUT.new().patrols(self,host.ground_seed,host.assault!=2)
	scramble.build(self)

func add_car(hangar,index,depart):
	var u=station_unit(LAYOUT.VEHICLES[hangar.yard*12+index])
	u.depot=hangar
	u.station=Vector3(u.pos.x,hangar.pos.y,u.pos.z)
	u.pos=u.station
	u.parking=index
	u.eye=8.
	if mission==1 and host.assault==0:
		u.value=ridge.pool.siege_value(hangar,index,u.value,depart)
	if depart:
		u.pos=hangar.pos
		ridge.pressure.register(u)
	u.delay=.54+((hangar.yard*12+index)%7)*.26
	return u

func pick_site(index):
	for u in enemies:
		if u.site==index and u.kind=="CORE":
			selection.pinned=u
			target = u
			lock = 0
			return
	cycle(true)

func air_entry(index):
	air.begin(self,index)

func build_fortress(axis):
	bastion.build(self,axis)
	# The short sortie installs its own scaled core and seals while building.
	if not training_active():
		for u in [boss]+bastion.seals:drill.tune(self,u,u.hp,u.guard)
	for u in bastion.watch:drill.tune(self,u,u.hp,0.)

func surface_tick(dt):
	for ship in patrol:
		if not ship.alive: continue
		if ship.sail: LAYOUT.move_ship(ship,dt)
		else:
			var next = ship.pos-ship.body.basis.z*dt*12
			if sky.height_at(next.x,next.z)>sky.water_level+1: ship.body.rotate_y(PI*.7)
			else: ship.pos=next
		if not ship.sail and fx.counter%5==0 and pos.distance_to(ship.pos)<3100:
			fx.trail(ship.pos+ship.body.basis.z*57,Vector3.ZERO,15,Color(.75,.88,.95,.3),2)
	ridge.tick(self,dt)

func progress(dt,real=-1.):
	stage_time+=dt
	phase_clock+=dt
	if phase!=6: ruptured-=dt
	if mission==2 or down or rival.practice: return
	if mission==4:solstice.tick(self,dt)
	elif mission==3:ferry.tick(self,dt)
	elif mission==1: surface_tick(dt)
	elif record_mode=="short": drill.tick(self,dt,dt if real<0. else real)
	else: air.tick(self,dt,dt if real<0. else real)

func objective(u):
	if u.friend or u==rival.actor: return false
	if mission in [3,4]:return u==boss or u.raider
	if record_mode=="short":return drill.required(u)
	if mission==1: return u.kind in ["CORE","RELAY","HANGAR"] or u==ridge.storm.ace or u==ridge.express.actor or u==ridge.phoenix.actor
	if phase<6: return not u.aux and not u.retreat and (u.air or u.kind=="GATE")
	return u==boss or u==link

func stage_name():
	if host and host.intel.flight.active:return host.intel.Index.FILES[host.intel.role()][4]
	if foreshadow.sector==3:return "确认海面倒影"
	if mission==4:return solstice.task() if solstice else "日蚀追猎"
	if mission==3:return ferry.task() if ferry else "极夜渡航"
	if record_mode=="short":return drill.task()
	if mission==1: return "群山总攻"
	if mission==2: return host.SPACES[host.airspace]
	if phase in [1,4] and part==0: return OBJECTIVE[phase]+"    %02d s"%ceili(escort_left)
	if gate and gate.alive: return "击破浮游结界"
	return OBJECTIVE[phase]

func aim(u):
	if u.deck_id>=0: return u.pos
	if u.eye>0 or mission==1 and (u.camp>=0 or u.owner_ and u.owner_.kind=="CORE"):
		return u.pos+UP*u.eye
	match u.kind:
		"FORTRESS": return u.body.transform*u.station
		"CARRIER": return u.pos+UP*26
		"CRUISER": return u.pos+UP*12
		"CORE": return u.pos+UP*78
		"SEAL","GATE": return u.pos
		"RELAY": return u.pos+UP*34
		_ : return u.pos if u.air else u.pos+UP*6

var foreshadow=preload("res://cinema/approach.gd").new()
var scan = 0.0
var selection:=preload("res://air/selection.gd").new()

func cycle(required=false,group="",direction=1):
	var old=target
	_cycle(required,group,direction)
	if not required and mission==0 and air.vault:air.vault.route.clear()
	if target!=old and target:
		if not required and mission==4 and solstice:solstice.cancel_route(true)
		if not required and mission==3 and ferry:ferry.operations.cancel_route()
		selection.remember(self,old,direction<0)
		sound.play("move",-16.,1.32 if direction>=0 else 1.07)
	elif required or group:
		selection.pinned=target

func _cycle(required=false,group="",direction=1):
	# Only ordinary taps use the fixed port/starboard order of the fortress.
	if not required and not group and (direction!=1 or not (mission==0 and phase==6)):
		var unit=selection.back(self) if direction<0 else selection.sight(self) if direction==0 else selection.choose(self)
		if unit and unit!=target:
			target=unit
			lock=0.
			scan=0.
			duo.focus(unit)
		return
	selection.clear()
	if mission==0 and required and air.vault and air.vault.choose(self):return
	if mission==4 and required and solstice and solstice.priority(self):return
	if mission==3 and required and ferry and ferry.priority(self):
		return
	if mission==1:
		ridge.select(self,required,group)
		return
	if required and link and link.alive:
		target = link if target==boss else boss
		lock = 0
		return
	var list = []
	for u in enemies:
		if not u.alive or u.offline or u.retreat or required and not objective(u): continue
		if group=="sea" and u.kind not in ["CRUISER","CARRIER"]: continue
		if group=="aa" and u.kind not in ["AA","FLAK","CIWS","SAM"]: continue
		var d = aim(u)-pos
		var weight = d.length()*(1.0 if objective(u) else 1.65)+(1-front.dot(d.normalized()))*2700
		if phase==6 and mission==0:
			if bastion.lost: continue
			if u==boss: weight=0
			elif u.kind=="SEAL": weight=(1+u.socket)*.56 if record_mode=="short" else 1 if u.site<0 else 2
			elif u.deck_id>=0: weight=3+u.deck_id
			else: weight+=10
		list.append([weight,u])
	if not list:
		if required: cycle()
		return
	list.sort_custom(func(a,b): return a[0]<b[0])
	var index = 0
	for i in list.size():
		if list[i][1]==target:
			index = (i+1)%list.size()
			break
	target = list[index][1]
	lock = 0.0

func points(u):
	if mission==1 and u.kind=="HANGAR":return u.value+ridge.pool.reserve(u)
	if mission!=0 or u==rival.actor or u.kind=="FAIRY": return u.value
	if record_mode=="short":return drill.reward(self,u)
	if u.aux: return 330
	var value=465 if u.deck_id>=0 else 1740 if u.kind in ["GUARD","CROWN"] else [660,660,660,925,925,925,1580,6100][phase]
	return roundi(value*(1.+.14*mini(calls.combo,9))*[.8,1.,1.5][host.difficulty]/10.)*10

func award(u,own):
	if (u.aux or u.deck_id>=0) and not own:
		wing_score+=80
		friend_kills+=1
		score+=80
		return
	kills+=1
	score+=points(u)
	calls.kill(self)
	if u.aux: calls.expire=8.

func wing_notice(u,lost:bool):
	if not lost and time<wing_until:return
	wing_red=lost
	wing_until=time+(3.2 if lost else 1.45)
	wing_alert=u.name_+"  ·  友机受损"
	if lost:
		var live:=0
		for member in friends:
			if member.alive and member.kind=="FALCON":live+=1
		wing_alert=u.name_+"  ·  友机被击落    /    剩余 %d 架"%live

func issue_order(mode:int)->bool:
	if mission==2:return false
	if not orders.issue(self,mode):
		var any_wings:bool=friends.any(func(u):return u.alive and u.kind=="FALCON")
		announced("没有可指定的目标" if any_wings else "已无可指挥的僚机",1.25)
		return false
	order_at=time
	sound.wing.confirm(mode)
	return true

func destroy(u,chain=false,own=true):
	if not u.alive or u.offline and not chain: return
	if u==fairies.actor:
		fairies.recall(self,true,false,own)
		return
	var challenger:bool=u==rival.actor
	var escort_ace:bool=mission==1 and u==ridge.express.actor
	if mission==0 and air.vault:air.vault.lose(self,u)
	if escort_ace:ridge.express.defeat(self,u)
	if challenger:rival.defeat(self,u,own)
	cards.defeat(self,u,own)
	if mission==3 and ferry and u==boss:ferry.prism.clear()
	if echoes.source==u:echoes.clear()
	u.hp=0.
	u.last_position=u.pos
	if mission==4 and solstice:solstice.loss(self,u)
	if rescue.active and (u==rescue.wing or u==rescue.foe):rescue.end(self)
	u.alive = false
	if u==fairies.carrier:fairies.recall(self,false,true)
	var p = aim(u)
	if not u.friend:battle_lights.kill(self,u,p)
	var feature:bool=u.important and u.kind!="SEAL" and host.highlights and not cut and not chain and not u.friend
	if mission==0 and air.vault and air.vault.solo:feature=false
	if mission==1: feature=feature and (challenger or escort_ace or u==ridge.phoenix.actor or u==ridge.storm.ace or u.kind=="CORE" and u.site==3)
	var aircraft_reel:bool=feature and u.kind in ["GUARD","CROWN"]
	if not aircraft_reel and not chain and u.kind!="FALCON": fx.burst(p,150 if u.kind=="FORTRESS" else 49 if u.important else 23)
	if not chain: sound.play("explosion",-4 if u.important else -9,randf_range(.82,1.1))
	if u.friend:
		friends.erase(u)
		if u.kind=="FALCON":
			var event:Dictionary=wing_wreck.down(self,u)
			event.time=time
			event.slot=u.slot
			event.name_=u.name_
			event.model=u.body.index
			wing_losses.append(event)
			orders.lost(self,u)
			wing_notice(u,true)
			sound.remove_wing(u.site)
			if sound.shout_time>0. and u.site in [0,1] and sound.shout_key and sound.lines[sound.shout_key][0]==["falcon","night"][u.site]:
				sound.shout.stop()
				sound.shout_time=0.
		else:announced(u.name_+"    LOST")
	else:
		enemies.erase(u)
		if u.kind in ["GUARD","CROWN"]:ace_kills+=1
		# Ground auto-selection needs the lost contact's depot or patrol.
		if target==u and mission!=1: target = null
		var before = score
		award(u,own)
		verdict.destroyed(self,u,score-before,chain,own)
		if mission==1:
			ridge.credit(self,u,chain,score-before)
			if u.kind in ["CORE","RELAY"]: ridge_fall.drop(self,u)
		if u.deck_id>=0 or u.kind in ["FORTRESS","SEAL"]: bastion.record(self,u,score-before)
		if feature and challenger:
			rival.reel.start(self,u,rival.slot,true)
		elif feature:
			var duration:=1.43 if mission==1 else 2.45 if u.kind=="FORTRESS" else 2.24 if u==boss else 1.12 if aircraft_reel else 2.1
			movie("kill",duration,p,u.name_+"    /    DESTROYED")
			if aircraft_reel: ace_fall.begin(self,u,score-before)
		if not chain and own and u.kind!="FORTRESS":
			feedback = "DESTROYED   +%d"%(score-before)
			hit_time = 1.25
			duo.charge(self,22. if u.kind in ["GUARD","CROWN"] else 4. if u.aux else 8.)
	if u.kind!="FORTRESS" and not aircraft_reel: u.body.queue_free()

func hurt(u,damage,magic=false,own=true,basic=false,assistance=false,missile:bool=false,where=null):
	if not u or not u.alive or u.offline or damage<=0: return
	if u==fairies.actor:
		fairies.recall(self,true,false,own)
		return
	if own and echoes.linked and echoes.intercept(self,u,magic,missile):return
	if record_mode=="short" and u==boss and drill.index==2:return
	if mission==1 and ridge.complete: return
	if u==rival.actor:damage*=rival.multiplier()
	if u in convoy and recon and recon.alive: u=recon
	if u.friend: own=false
	if mission==4 and solstice:damage*=solstice.ward(self,u,own)
	if mission==3 and ferry:damage*=ferry.ward(self,u,magic,own)
	if damage<=0:return
	if own and magic:
		damage = duo.hit(self,u,damage*(1.23 if self.double>0 else 1.),basic)
	if own and (u==boss or u.kind=="SEAL") and ruptured>0: damage *= 1.25
	if own and u==boss and u.guard<=0 and link and link.alive:
		var cost = minf(damage*.38,maxf(0.,link.hp-1.))
		link.hp -= cost
		damage -= cost
	var had_guard:bool=u.guard>0.
	if u.armor>0:
		var magic_guard = u.kind=="GATE" or u.kind=="SEAL" and u.site>0
		var matching = magic==magic_guard
		var escorted = u.kind=="CROWN" and enemies.any(func(x):return x!=u and x.kind=="CROWN" and x.alive)
		var body_rate = (.64 if escorted else .88) if matching else 1.65
		if not own:
			damage *= .09 if u.guard>0 else .4
		elif u.guard>0:
			var rate = 1.56 if matching else (.33 if escorted else .48)
			var used = minf(damage,u.guard/rate)
			u.guard = maxf(0.,u.guard-used*rate)
			damage = used*(.14 if matching else .32)+(damage-used)*body_rate
			if u.guard<.00001:
				u.guard=0.
				guard_breaks+=1
				u.armor_time = 9.0
				u.alert=0.
				if u.air:Evasion.expose(self,u)
				u.delay=maxf(u.delay,3.5)
				duo.charge(self,9.)
				if mission!=0 or phase>=6:announced("BREAK    /    "+("战机攻击本体" if magic_guard else "切换搭档攻击本体"))
		else: damage *= body_rate
	# Only removable escorts and a specifically assigned deck contact can
	# be finished by the flight. The player's current lock is independent.
	if not own and not u.friend and not u.aux and not (u.deck_id>=0 and not assistance and orders.target==u):
		damage=minf(damage,maxf(0.,u.hp-1.))
	damage = minf(u.hp,damage)
	if damage<=0: return
	if own and mission==1 and u==ridge.express.actor:ridge.express.pattern.hit(self,u,magic)
	if own and u==rival.actor and rival.pattern:rival.pattern.hit(self,u,magic)
	if own and mission==0 and air.rivals.live:air.rivals.strike(self,u,damage,magic,had_guard and u.guard<=0.)
	if own and special_attack.live:
		special_attack.disrupt(self,u,damage,had_guard and u.guard<=0.)
	if own and u==link and u.guard<=0:
		squad.fracture(self,u)
		if not link:Evasion.expose(self,boss,true)
	u.hp -= damage
	if own and mission==1:ridge.tandem.hit(self,u)
	if own:
		battle_lights.hit(self,u,had_guard,magic,missile,where)
		verdict.hit(self,u,damage,magic,had_guard,missile)
	if u.armor>0.:aegis.touch(self,u,had_guard,magic,own,where,missile)
	if rescue.active:rescue.hit(self,u,damage,own,assistance)
	if mission==1 and u.kind in ["CORE","RELAY"]: ridge_fall.strike(self,u)
	if u.kind in ["FORTRESS","SEAL"]:
		var broken:bool=had_guard and u.guard<=0.
		if own: storm_pattern.disrupt(self,u,100000. if broken else damage)
		if own or u.hp<=0.: bastion.hull.strike(self,u,magic,broken)
	if own:
		duo.charge(self,damage*.071)
		if u.last_attack>=0 and u.last_attack!=int(magic) and u.linked!=duo.swaps:
			u.linked = duo.swaps
			duo.charge(self,12.)
			bonus += 190
			duo.link_chimes+=1
		u.last_attack = int(magic)
		feedback = "HIT"
		hit_time = .45
		if fire_sfx<=0:
			sound.play("impact",-13,randf_range(.85,1.2))
			fire_sfx = .1
	if u.hp<=0: destroy(u,false,own)

signal struck(kind:String,source:Vector3,loss:float,human_form:bool)

func damaged(amount,kind:String="FIELD",source:Vector3=Vector3.ZERO,contact=null):
	if invulnerable>0 or down or mission==2 or amount<=0: return
	var old_hp:float=health
	health = maxf(0,health-amount*[.60,1.0,1.28][host.difficulty])
	if hero and hero.wear:hero.wear.hit(self,old_hp-health,contact)
	struck.emit(kind,source,old_hp-health,human)
	invulnerable = 1.21
	duo.reset_streak()
	calls.combo=0
	if health<=0: ended(false,"机体损毁")
	elif human:
		transfer(true)
		announced("EMERGENCY    /    强制归机")
	shake = .47
	sound.play("impact",-3,.68)

func transfer(forced=false):
	duo.change(self,forced)
	verdict.sync(self)
