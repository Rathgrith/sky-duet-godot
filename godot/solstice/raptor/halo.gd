extends Node3D
## CORONA / 日冕. One expanding solar arc with two open passages.
## After the amber traces appear the spell cannot follow the pilot.
const Frame=preload("res://solstice/wings/frame.gd")
const Regalia=preload("res://solstice/raptor/regalia.gd")
const Sun=preload("res://solstice/raptor/sun.gd")
const SOUND=[
	preload("res://solstice/raptor/zenith.res"),
	preload("res://solstice/raptor/arc.res"),
	preload("res://solstice/raptor/sunfall.res"),
	preload("res://solstice/raptor/dispel.res")]
const LOCK:=.81
const FIRE:=2.16
const ARRIVE:=3.33
const END:=4.09
const HALF:=.63
const HEIGHT:=23.
var hint:=""
var live:=false
var breaks:=0
var casts:=0
var contacts:=0
var passages:=0
var stage:=Sun.new()
var suits:Dictionary={}
var mixer:WeakRef
var voices:Array[AudioStreamPlayer]=[]
var source
var age:=0.
var wait:=0.
var shards:=.0
var last_hp:=.0
var last_guard:=.0
var drain:=.0
var spent:=false
var previous:=Vector3.ZERO
var human:=false
var origin:=Vector3.ZERO
var eye:=Vector3.ZERO
var frame:=Basis.IDENTITY
var span:=0.
var distance_out:=0.
var gap:=0.
var opening:=0.
var arcs:Array[Vector2]=[]
var radius:=0.
var escape:=1.

func _init():
	name="Corona"
	add_child(stage)
	stage.hide()
	for i in SOUND.size():
		var voice:=AudioStreamPlayer.new()
		voice.stream=SOUND[i]
		voice.volume_db=[-6.5,-10.,-4.7,-6.][i]
		add_child(voice)
		voices.append(voice)

func setup(g):
	clear()
	mixer=weakref(g.sound)
	breaks=0
	casts=0
	contacts=0
	passages=0

func outfit(u,role:String):
	if not _valid(u):return
	var costume:="SUNBIRD" if role=="RELAY" else role
	if suits.has(u):
		if suits[u].role==costume:return
		suits[u].remove()
		suits.erase(u)
	Frame.equip(u,role)
	if costume in ["SUNBIRD","MANTIS","CORONA"]:suits[u]=Regalia.new(u,costume)

func _valid(u)->bool:
	return u and u.alive and not u.retreat and not u.offline and is_instance_valid(u.body) and not u.body.is_queued_for_deletion()

func _costume(dt:float,motion:float):
	for u in suits.keys():
		if not _valid(u):
			suits[u].remove()
			suits.erase(u)
			continue
		if dt<=.0:continue
		var charge:=smoothstep(.0,FIRE,age) if live and source==u else .0
		suits[u].update(u,dt,charge*(1.-smoothstep(FIRE,FIRE+.75,age)),motion)

func _process(_dt):
	if not mixer:return
	var sound=mixer.get_ref()
	if not sound:return
	for v in voices:
		if v.stream_paused!=sound.paused:v.stream_paused=sound.paused

func _exit_tree():
	clear()

func _silence():
	for v in voices:
		v.stop()
		v.stream_paused=false

func _stop():
	live=false
	hint=""
	age=.0
	shards=.0
	radius=.0
	stage.hide()
	arcs.clear()

func clear():
	_stop()
	_silence()
	source=null
	wait=.0
	for kit in suits.values():kit.remove()
	suits.clear()

func _can_start(g)->bool:
	if g.detach>.0 or g.return_t>.0 or g.duo.recall or source.armor_time>.0:return false
	var delta:Vector3=source.pos-g.pos
	var d:=delta.length()
	if d<534. or d>4650. or (wait> -4.7 and delta.dot(g.front)<d*.17):return false
	return g.visible_contact(g.pos,source)

func _begin(g):
	live=true
	casts+=1
	age=0.
	previous=g.pos
	human=g.human
	drain=.0
	spent=false
	last_hp=source.hp
	last_guard=source.guard
	voices[0].play()

func _aim(g,f:float):
	origin=source.pos
	var destination:Vector3=g.pos+g.velocity.limit_length(380.)*(ARRIVE-LOCK)*f
	destination.y=clampf(destination.y,34.,7090.)
	var delta:=destination-origin
	if delta.length_squared()<280.*280.:delta=origin.direction_to(g.pos)*280.
	if delta.is_zero_approx():delta=Vector3.BACK*280.
	distance_out=delta.length()
	span=clampf(origin.distance_to(g.pos)*.324,137.,1278.)
	var z:=delta.normalized()
	var up:=Vector3.UP if absf(z.y)<.985 else Vector3.FORWARD
	var x:=up.cross(z).normalized()
	frame=Basis(x,z.cross(x),z)
	escape=1. if g.pos.y<6410. else -1.

func _commit():
	# Omit geometry from both safe lanes rather than painting a marker
	# on top of an otherwise continuous wall of flames.
	gap=clampf(88./distance_out,.037,.273)
	opening=gap*.455
	arcs=[Vector2(-HALF,-gap-opening),Vector2(-gap+opening,gap-opening),Vector2(gap+opening,HALF)]
	voices[1].play()

func point(r:float,a:float)->Vector3:
	return origin+(frame.x*sin(a)+frame.z*cos(a))*r

func _interrupted()->bool:
	var loss:float=maxf(.0,last_hp-source.hp)
	var shield:float=maxf(.0,last_guard-source.guard)
	var broken:bool=source.guard<=.0 and last_guard>.0
	# Ignore small allied taps which don't change the enemy guard or set
	# last_attack. A magical strike changes both while the guard is up.
	if source.last_attack==1 and shield>.0 and loss>.34*shield:drain+=loss
	last_hp=source.hp
	last_guard=source.guard
	return broken or drain>=12.

func _break(g):
	breaks+=1
	live=false
	hint=""
	shards=.64
	wait=10.
	_silence()
	voices[3].play()
	g.duo.charge(g,5.)
	g.announced("SUN BREAK    /    日冕消散",1.21)
	stage.shatter(self,.0)

func _contact(g,old:float):
	# Compare the moving circle and the player over the entire frame.
	# A low frame rate cannot skip a fast crossing. Once the arc has
	# passed, a late turn or a transfer can never trigger a second hit.
	if spent or age<FIRE:return
	var a:Vector3=frame.transposed()*(previous-origin)
	var b:Vector3=frame.transposed()*(g.pos-origin)
	var from:=Vector2(a.x,a.z).length()-old
	var to:=Vector2(b.x,b.z).length()-radius
	if to>.0:return
	spent=true
	if from<.0 or human!=g.human or g.duo.recall or g.detach>.0 or g.return_t>.0:return
	if a.distance_squared_to(b)>155.*155.:return
	var q:=a.lerp(b,clampf(from/maxf(.001,from-to),.0,1.))
	var angle:=absf(atan2(q.x,q.z))
	if angle>=HALF or absf(q.y)>HEIGHT*(.74 if human else 1.):return
	if absf(angle-gap)<opening:
		passages+=1
		g.duo.charge(g,5.)
		g.announced("SUN GRAZE    /    穿越日隙",.92)
		return
	if g.invulnerable>.0 or not g.clear_path(origin,g.pos):return
	contacts+=1
	g.damaged(14.,"FIELD",origin)

func _announce(g):
	if age<LOCK:
		hint="日冕蓄力  /  魔法打断" if g.human else "日冕蓄力  /  击破架势"
	elif spent:hint=""
	else:
		var lift:="上升" if g.human else "拉升"
		if escape<.0:lift="下降" if g.human else "俯冲"
		if absf(frame.z.y)>.82:lift="侧移" if g.human else "转向"
		hint="日冕火浪  /  %s或穿过绿缝"%lift

func advance(g,dt:float,ace):
	_costume(maxf(.0,dt),1. if g.host.hud_shake else .47)
	if g.cut or g.down or g.phase_done or not _valid(ace):
		if source or live or shards>.0:
			_stop()
			_silence()
			source=null
		return
	if ace!=source:
		_stop()
		_silence()
		source=ace
		wait=1.72
	if dt<=.0:return
	if shards>.0:
		shards=maxf(.0,shards-dt)
		if shards>.0:stage.shatter(self,1.-shards/.64)
		else:_stop()
		return
	if not live:
		wait-=dt
		if wait>.0 or not _can_start(g):return
		_begin(g)
	var old:=age
	age+=dt
	eye=g.cam.position
	if old<LOCK:_aim(g,smoothstep(.0,LOCK,age))
	if not spent and _interrupted():
		_break(g)
		return
	if old<LOCK and age>=LOCK:_commit()
	if old<FIRE and age>=FIRE:voices[2].play()
	var past:=radius
	radius=maxf(.0,(age-FIRE)/(ARRIVE-FIRE))*distance_out
	_contact(g,past)
	previous=g.pos
	human=g.human
	if g.cut or g.down:
		_stop()
		_silence()
		return
	if age>=END:
		_stop()
		wait=[10.6,8.7,7.5][clampi(g.host.difficulty,0,2)]
		return
	_announce(g)
	stage.render(g,self)
