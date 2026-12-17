extends RefCounted
# Timings relative to each deployment in the original jp-script.js. The
# channel is shared by story beats, situation reports and squad orders.
const CUES = {
	"start":[[.15,"call"],[4.,"orbit"],[7.3,"warn"],[10.,"engage"],[14.,"echo*"],[21.,"clearOne"],[25.,"clearTwo"]],
	"probe":[[.12,"probe"],[5.8,"testUs"],[10.,"test*"]],
	"escort":[[.12,"firstEscort"],[5.,"drain"],[9.,"wings"],[14.,"airTell"],[18.5,"airWhat"],[24.,"airHuge"]],
	"jam":[[.12,"jamEscape"],[4.,"hail"],[7.6,"silence"],[11.,"answer"]],
	"rear":[[.12,"rearThree"],[6.,"airListen"],[10.5,"airCode"],[15.1,"airFlip*"],[38.,"cover"],[42.5,"eyes*"]],
	"gate":[[.12,"gate"],[4.4,"break*"]],
	"first":[[.12,"gateOrder"]],
	"inner":[[.12,"innerThree"],[8.,"black"],[13.,"airDead"]],
	"short":[[.12,"ridgeOrder"],[4.38,"ridgeSight"],[15.2,"ridge*"]],
	"ridge":[[.12,"ridgeSight"],[10.94,"ridge*"]],
	"convoy":[[.12,"through"],[4.8,"lead"],[7.8,"airKids"],[13.2,"airCount"],[16.2,"airSmile*"],[21.1,"airAnswer"]],
	"last":[[.12,"lastGate"]],
	"knights":[[.12,"cloudFour"],[5.,"relayPairs"],[25.,"convoyCall"],[28.8,"convoySafe"],[33.,"safe*"]],
	"fort":[[.12,"coreOrder"],[4.,"sideSeals"],[10.,"shrine"],[15.,"charge*"],[20.,"awake"],[29.,"airTap"],[40.,"starboard"]],
	"crown":[[.12,"found"],[3.8,"solo"],[7.8,"duel*"],[12.,"duelOrder"],[18.,"airBoss"],[23.,"airDebt*"]]
}
const PHASES = ["start","escort","jam","gate","convoy","knights","fort","crown"]
const COUNTS={"rearThree":3,"innerThree":3,"cloudFour":4,"relayPairs":4}
var spell_preview:=false
var pending = []
var seen = {}
var began = 0.
var chain = false
var cracked = false
var combo = 0
var expire = 0.
var peak = 0
var order = -1
var bridge_lines:=[]
var bridge_elapsed:=0.
var regrouping:=false
var beacon:=preload("res://air/beacon.gd").new()

func start(g,name_):
	began=g.stage_time
	pending.clear()
	for row in CUES[name_]:
		pending.append([row[0],row[1].replace("*",g.host.partner())])

func reveal_line(g)->String:
	if g.sound.available("shadow"):return "shadow"
	if g.sound.available("shrine"):return "shrine"
	return "fortress" if g.training_active() else "coreOrder"

func reveal(g,index:int):
	var key:="two" if index==7 else reveal_line(g) if index==6 else "relay"
	# The reveal promotes an available take. Repeating it again in
	# combat makes it sound as if a lost wingman has come back online.
	if index==6 and key!="shadow":
		pending=pending.filter(func(row):return row[1]!=key)
	g.sound.say(key,true)

func scene(g,index):
	reset_bridge(g)
	start(g,PHASES[index])
	if index in [3,6,7]:reveal(g,index)

func reset_bridge(g):
	bridge_lines.clear()
	bridge_elapsed=0.
	regrouping=false
	beacon.reset(g.sound)

func clear(g):
	pending.clear()
	reset_bridge(g)
	var bridge=["","","drift1a drift1b","","","drift2a heavy","down aceLaunch"][g.phase]
	if not bridge:return
	regrouping=true
	var wait=maxf(.86,g.sound.duration+.31)
	for key in bridge.split(" "):
		if not g.sound.available(key):continue
		bridge_lines.append([wait,key])
		wait+=maxf(2.55,g.sound.airtime(key))+.35
	g.delay=maxf(g.delay,wait+.31)
	if g.phase==5:beacon.arm(g.sound,bridge_lines)

func advance_bridge(g,real:float):
	if not regrouping:return
	bridge_elapsed+=real
	if bridge_elapsed>.18 and Input.is_action_just_pressed("confirm"):
		reset_bridge(g)
		g.sound.silence()
		g.delay=0.
		return
	if g.phase==5:beacon.advance(g,bridge_elapsed)
	if g.phase==6 and g.delay<=4.8 and g.bastion.escape:
		g.foreshadow.track_departure(g)
	while bridge_lines and bridge_elapsed>=bridge_lines[0][0]:
		g.sound.say(bridge_lines.pop_front()[1])

func kill(g):
	if g.mission==2: return
	combo+=1
	peak=maxi(peak,combo)
	expire=10.6

func once(g,key,space=INF):
	if spell_preview or not key or seen.has(key) or not g.sound.available(key): return false
	# The last optional fragment can resolve while Corona is approaching.
	# Keep the HUD result, but leave the channel clear for the pilot's reply.
	if g.foreshadow.sector==4 and key.begins_with("sun"):return false
	if g.sound.airtime(key)+.11>space: return false
	seen[key]=true
	g.sound.say(key)
	return true

func tick(g,dt):
	if spell_preview or g.mission==2 or g.cut or g.down:return
	if g.mission==1 and g.ridge.complete:
		# The extraction order belongs over the last live valley pass.
		# Keep the current take intact and leave room before the credits.
		if g.sound.duration<=0. and not g.sound.spoken and not g.sound.words:
			once(g,"ridgeClimb")
		return
	if g.phase_done or g.foreshadow.sector>=0:return
	if g.mission==3 and g.ferry and g.ferry.operations.hunter.alive():return
	if g.mission==0 and g.air.pending and (g.phase!=0 or g.part>=3):
		pending.clear()
		return
	expire=maxf(0.,expire-dt)
	if expire<=0: combo=0
	var audio=g.sound
	if audio.duration>0 or audio.words or audio.spoken: return
	# Reserve the pause between acknowledgement and the approaching
	# pilot's answer. Objective calls and warnings use their own channels.
	if g.mission==0 and g.air.vault:return
	if g.rival.stage==g.rival.Stage.APPROACH or g.mission==1 and g.ridge.express.active():return
	var ground=g.mission==1
	var suffix=g.host.partner()
	var elapsed=g.stage_time-began
	if cracked and g.ruptured>audio.airtime("breach") and once(g,"breach"): return
	if ground and g.wave_count>0 and not seen.has("pitLaunch") and g.enemies.any(func(u):return u.alive and not u.retreat and u.kind=="INTERCEPTOR") and once(g,"pitLaunch"): return
	var guards=-1
	if g.phase in [2,3,5]:
		guards=0
		for u in g.enemies:
			if u.kind=="GUARD" and u.alive and u!=g.rival.actor: guards+=1
	while pending:
		var key=pending[0][1]
		# Restoring a checkpoint can skip the cinematic introduction.
		if key=="found" and (g.host.waves.entries.is_empty() or g.host.waves.entries.back().key!="two"):key="two"
		if key=="finish" and 0 in audio.lost and 1 in audio.lost:key="coreOrder"
		if not audio.available(key) or (key=="sideSeals" and cracked) or (COUNTS.has(key) and guards<COUNTS[key]):
			pending.pop_front()
			continue
		if pending[0][0]>elapsed: break
		pending.pop_front()
		audio.say(key)
		return
	var space=INF if not pending else pending[0][0]-elapsed
	if space<2.56: return
	if g.phase==7 and not pending:
		var s=g.squad
		if s.wings>0 and s.phase>=0 and s.turn!=order:
			var key="crownLink" if s.phase==1 else "crownSwap" if s.phase==2 else "crownCover" if s.wings==2 and not seen.has("crownCover") else "crownSpread"
			if once(g,key,s.until+.11):
				order=s.turn
				return
	if g.recon and g.recon.alive and g.recon.hp<g.recon.health*.45 and once(g,"escortAlarm",space): return
	if g.health<=29 and once(g,"critical",space): return
	if g.phase==5 and guards>0 and guards<=2 and once(g,"splitGuard",space): return
	if g.phase==7 and g.squad.wings==0 and once(g,"crownLost",space): return
	var u=g.target
	if ground:
		if g.ridge.points>=g.quota*.85 and once(g,"pitLast",space):return
		if chain and audio.available("pitBroke") and once(g,"pitNear",space):
			audio.say("pitBroke")
			return
		if elapsed>7. and g.pos.y-g.sky.height_at(g.pos.x,g.pos.z)<260.:
			if chain and once(g,"pitLow",space):
				audio.say("pitReply"+suffix)
				return
			if g.health<=70. and once(g,"pitClose",space):return
		if g.check_half and once(g,"altarOpen",space): return
		if elapsed>=12. and u and u.alive and not u.offline:
			var core=u if u.kind=="CORE" else u.owner_
			if core and core.kind=="CORE" and core.alive and not core.offline and g.pos.distance_squared_to(g.aim(core))<4280.*4280.:
				if core.site>0 and once(g,g.host.SURVEY_CALLS[core.site],space): return
		if chain and not seen.has("pitNear") and once(g,"ridgeChain"+suffix,space): return
		if elapsed>=12. and not seen.has("ridgeFire"+suffix) and g.enemies.any(func(v):return v.owner_ and v.owner_.kind=="CORE" and v.alive and not v.offline) and once(g,"ridgeFire"+suffix,space): return
	if g.phase==6 and g.beam_time>2.3 and once(g,"lanes",space): return
	if u and u.alive and u.armor>0:
		if u.armor_time>6 and once(g,"stagger",space): return
		if u.guard>0 and once(g,"magicGuard" if u.kind=="GATE" or u.kind=="SEAL" and u.site>0 else "metalGuard",space): return
	if g.incoming.size()>=2 and once(g,"incoming",space): return
	if g.phase==7 and u==g.boss and u and u.alive and u.hp<u.health*.45 and once(g,"beaten",space): return
	if g.duo.swaps>0 and g.human and once(g,"swap"+suffix,space): return
	if g.duo.swaps>1 and g.pilot.docked and once(g,"back",space): return
	if not ground and combo>7: once(g,"streak",space)
