extends RefCounted
## A sortie borrows an existing airframe. Only the exposed partner is
## targetable, and neither retreat nor interception adds a mission kill.
const Avatar=preload("res://shade/avatar.gd")
const Pattern=preload("res://shade/pattern.gd")
const CALLS:=["WISP","SPARK"]
const RADIO:=["fairyScarlet","fairyStar"]
const BONUS:=320
const OUT:=1.08
const HOME:=1.36
var pattern:=Pattern.new()
var actor
var carrier
var repulsed:=0
var launched:=0
var variant:=-1
var returning:=false
var age:=.0
var _check:=.0
var _next:=.0
var _flown:={}
var _axis:=Vector3.RIGHT
var _rise:=Vector3.ZERO
var _start:=Vector3.ZERO
var _exit:=Vector3.ZERO
var _side:=1.

func active()->bool:
	return actor!=null

func _live(g,u)->bool:
	return u and u.alive and not u.offline and not u.retreat and u in g.enemies and is_instance_valid(u.body) and not u.body.is_queued_for_deletion()

func _eligible(g,u)->bool:
	if not u.air or u.friend or u.important or u.launch>0. or u.guard>0. or u.slot in _flown or not _live(g,u):return false
	match g.mission:
		0:return u.kind=="BANDIT" and (u.name_.begins_with("BANDIT ") or u.name_=="CROW" or u.name_.begins_with("RAIDER "))
		1:return u.kind=="INTERCEPTOR"
		3:return u.name_.begins_with("KITE ") and u!=g.ferry.screen.kite
		4:return u.name_.begins_with("MANTIS ") and u in g.solstice.wing
	return false

func _offer(g):
	if launched>=2 or g.time<_check or g.time<_next or g.mission==2:return
	_check=g.time+.29
	if g.host.practice or g.host.intel.flight.active or g.training_active() or g.rival.practice or g.rival.active():return
	if g.phase_done or g.sigil.active or g.foreshadow.sector>=0 or g.rescue.active or g.special_attack.live or g.boss or g.duo.recall:return
	# Keep first contact and the convoy's opening mirror intact. The
	# second convoy pass belongs to CRANE 02 and her escort.
	if g.mission==0:
		if g.air.pending or g.air.age<1.7 or g.air.scene not in ["shelf","recon","pass","convoy"]:return
		if g.air.scene=="recon" and g.wave_count<2:return
		if g.air.scene=="convoy" and g.wave_count<3:return
	var cue:String=RADIO[(launched+int(g.mission in [1,4]))%2]
	if not g.calls.seen.has(cue) and (g.sound.spoken or g.sound.duration>0. or g.sound.shout_time>.1):return
	if g.mission==1 and (g.ridge.complete or g.ridge.lark.active or g.ridge.storm.guiding or g.ridge.phoenix.casting()):return
	if g.mission==3 and (g.ferry.operations.hunter.alive() or g.ferry.operations.rescued==2):return
	var best
	var cost:=INF
	for u in g.enemies:
		if not _eligible(g,u):continue
		var delta:Vector3=u.pos-g.pos
		var d:=delta.length()
		if d<740. or d>3750. or delta.dot(g.front)<d*.12 or not g.visible_contact(g.pos,u):continue
		# Prefer the other wing. A player can keep a lock through deployment.
		var rank:=absf(d-2350.)+(800. if u==g.target else .0)
		if rank<cost:
			best=u
			cost=rank
	if best:deploy(g,best,(launched+int(g.mission in [1,4]))%2)

func _dock()->Vector3:
	return carrier.pos+carrier.body.basis*Vector3(12.*_side,3.,3.)

func deploy(g,source,id:int)->bool:
	if active() or id not in [0,1] or not _live(g,source) or not source.air or source.friend or source.launch>0.:return false
	carrier=source
	variant=id
	launched+=1
	_flown[source.slot]=true
	_next=g.time+57.
	if g.cues.source==source:g.cues.source=null
	actor=g.Unit.new()
	actor.kind="FAIRY"
	actor.name_="%s %02d"%[CALLS[id],launched]
	actor.slot=-100-launched
	actor.aux=true
	actor.air=true
	actor.hp=1.
	actor.health=1.
	actor.radius=24.
	actor.value=BONUS
	var avatar:=Avatar.new()
	actor.body=avatar
	g.add_child(avatar)
	avatar.build(id)
	_axis=g.planar(g.front).cross(Vector3.UP)
	_side=-1. if _axis.dot(source.pos-g.pos)>.0 else 1.
	_start=_dock()
	_rise=_start+_axis*_side*255.+Vector3.UP*135.+source.vel*.84
	actor.pos=_start
	actor.vel=source.vel
	avatar.basis=source.body.basis
	avatar.pose(.0,.0,.0,.06)
	g.enemies.append(actor)
	age=.0
	returning=false
	g.sound.play("magic",-11.,1.32 if id else 1.13)
	_warn(g)
	return true

func _warn(g):
	if not g.calls.spell_preview and not g.calls.seen.has(RADIO[variant]) and not g.sound.spoken and g.sound.talk_time<=.1 and g.sound.shout_time<=.1:
		g.calls.once(g,RADIO[variant])

func _release(g,unit,home:bool):
	unit.last_position=unit.pos
	unit.alive=false
	g.enemies.erase(unit)
	if g.selection.pinned==unit:g.selection.pinned=null
	if g.target!=unit:return
	if home and _live(g,carrier) and g.visible_contact(g.pos,carrier) and g.selection.in_range(g,carrier):
		g.target=carrier
		g.selection.clear()
		g.selection.pinned=carrier
		g.lock=.0
		g.scan=.0
		g.duo.focus(carrier)
	else:g.selection.assist(g)

func recall(g,struck:bool,lost:=false,own:=true):
	if not active() or returning:return
	returning=true
	age=.0
	pattern.clear()
	g.sound.spoken.erase(RADIO[variant])
	_exit=actor.pos
	_start=_exit+Vector3.UP*290.+_axis*_side*90.
	if struck:
		actor.hp=.0
		g.sound.play("magic",-9.,1.52)
		g.fx.orb(actor.pos,35.,Color("bcefff"))
		if own:
			repulsed+=1
			g.bonus+=BONUS
			g.duo.charge(g,12.)
			g.feedback="HIT"
			g.hit_time=.56
			g.announced("施法打断    +%d    /    同步 +12"%BONUS,1.45)
			if not g.sound.spoken and g.sound.talk_time<.2:g.calls.once(g,"fairyReturn")
		if _live(g,carrier):
			carrier.delay=maxf(carrier.delay,3.)
			g.Evasion.expose(g,carrier)
	_release(g,actor,not lost)

func clear(g):
	if not active():return
	if not returning:recall(g,false,true)
	if is_instance_valid(actor.body):actor.body.queue_free()
	actor=null
	carrier=null
	returning=false
	variant=-1

func conceal():
	if not active():return
	if is_instance_valid(actor.body):actor.body.hide()
	pattern.conceal()

func advance(g,dt:float):
	if g.down or g.cut or dt<=.0:return
	if not active():
		_offer(g)
		return
	if not is_instance_valid(actor.body) or actor.body.is_queued_for_deletion():
		clear(g)
		return
	if not returning and (not _live(g,carrier) or not _live(g,actor) or g.phase_done or g.rival.active()):
		recall(g,false,true)
	age+=dt
	var before:Vector3=actor.pos
	var avatar:Node3D=actor.body
	avatar.visible=true
	var bank:float=_side
	var open:=1.
	if returning:
		var q:=clampf(age/HOME,.0,1.)
		var end:=_dock() if _live(g,carrier) else _start
		actor.pos=_exit.lerp(end,smoothstep(.0,1.,q))+Vector3.UP*105.*sin(q*PI)
		open=1.-smoothstep(.43,1.,q)
		bank=-_side
		if q>=1.:
			clear(g)
			return
	elif age<OUT:
		var q:=age/OUT
		actor.pos=_start.lerp(_rise,q)+Vector3.UP*48.*sin(q*PI)
		open=smoothstep(-.06,.43,q)
		_warn(g)
	else:
		var t:=age-OUT
		var flank:float=_side*cos(t*.98)
		var towards:Vector3=actor.pos.direction_to(g.pos)
		var drift:Vector3=_axis*flank*116.+Vector3.UP*56.*cos(t*1.72)+towards*clampf((before.distance_to(g.pos)-780.)*.18,-98.,148.)
		actor.pos=before+drift*dt
		bank=flank*.78
	var p:Vector3=actor.pos
	p.y=clampf(p.y,g.sky.height_at(p.x,p.z)+46.,7050.)
	actor.pos=p
	actor.vel=(p-before)/dt
	var face:Vector3=actor.vel.normalized() if returning else actor.pos.direction_to(g.pos)
	if face.length_squared()>.1 and absf(face.y)<.995:
		avatar.basis=avatar.basis.slerp(Basis.looking_at(face,Vector3.UP),1.-exp(-8.*dt)).orthonormalized()
	if not returning and age>=OUT:
		pattern.advance(g,actor,variant,dt)
		if pattern.done:recall(g,false)
	avatar.pose(dt,bank,pattern.power,open)

func warning(h,g):
	if not active() or returning or g.map_open or g.sigil.active or g.foreshadow.sector>=0:return
	var cue:String="命中一次打断施法" if age<OUT else pattern.hint
	if not cue:return
	var col:=Color("ff967e") if variant==0 else Color("ffda81")
	var line:String=CALLS[variant]+"    "+cue
	if pattern.left>.0:line+="    %.1f s"%pattern.left
	var width:float=h.heavy.get_string_size(line,0,-1,18).x+42.
	h.box(800.-width*.5,306.,width,34.,Color("081725de"))
	h.center(330,line,18,col,true)
	if pattern.left>.0:h.box(800.-width*.5,338.,width*pattern.left/Pattern.FIRE[variant],2.,col)
