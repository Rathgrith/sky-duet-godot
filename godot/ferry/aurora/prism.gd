extends Node3D
## AURORA 01 / Three independently timed wavefronts, one fixed decision.
## Only the real flight owns a game contact. Nothing here joins the roster.
const Stage=preload("res://ferry/aurora/stage.gd")
const Fold=preload("res://ferry/aurora/fold.gd")
const SOUND=[
	preload("res://ferry/aurora/divide.res"),
	preload("res://ferry/aurora/west.res"),
	preload("res://ferry/aurora/east.res"),
	preload("res://ferry/aurora/coda.res"),
	preload("res://ferry/aurora/shatter.res")]
const LOCK:=.94
const SHOTS:=[1.78,2.43,3.08]
const END:=4.37
var hint:String=""
var live:=false
var stage:=Stage.new()
var voices:Array[AudioStreamPlayer]=[]
var mixer:WeakRef
var age:=0.
var wait:=0.
var serial:=0
var throws:=0
var breaks:=0
var crossings:=0
var dodges:=0
var source
var center:=Vector3.ZERO
var frame:=Basis.IDENTITY
var spread:=0.
var mirrors:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var waves:Array[Fold]=[]
var previous:=Vector3.ZERO
var solo:=false
var touched:=false
var close:=false
var lost:=0.
var last_hp:=0.
var last_guard:=0.
var upper:=true
var fragments:=0.
var calm:=false

func _init():
	name="Aurora"
	add_child(stage)
	for i in SOUND.size():
		var v:=AudioStreamPlayer.new()
		v.stream=SOUND[i]
		v.volume_db=-6. if i in [0,4] else -4.6
		add_child(v)
		voices.append(v)
	hide()

func setup(g):
	clear()
	mixer=weakref(g.sound)
	serial=0
	breaks=0
	dodges=0
	crossings=0

func _process(_dt):
	if not mixer or not visible:return
	var sound=mixer.get_ref()
	if not sound:return
	for v in voices:
		if v.stream_paused!=sound.paused:v.stream_paused=sound.paused

func _exit_tree():
	stage.restore()

func _silence():
	for v in voices:
		v.stop()
		v.stream_paused=false

func _end():
	live=false
	hint=""
	waves.clear()
	stage.restore()
	stage.hide()
	hide()

func clear():
	_end()
	_silence()
	source=null
	age=0.
	wait=0.
	fragments=0.
	throws=0

func _valid(ace)->bool:
	return ace and ace.alive and not ace.retreat and not ace.offline and is_instance_valid(ace.body) and not ace.body.is_queued_for_deletion()

func _can_start(g)->bool:
	if g.detach>0. or g.return_t>0. or g.duo.recall or source.armor_time>.0:return false
	var delta:Vector3=source.pos-g.pos
	var d:=delta.length()
	if d<446. or d>4250.:return false
	# Let the player see the split before it can happen off-camera.
	if wait> -4.5 and delta.dot(g.front)<.12*d:return false
	return g.visible_contact(g.pos,source)

func _begin(g,ships:Array):
	live=true
	serial+=1
	age=0.
	throws=0
	touched=false
	close=false
	solo=g.human
	previous=g.pos
	lost=.0
	last_hp=source.hp
	last_guard=source.guard
	center=source.pos
	calm=not g.host.hud_shake
	var ahead:Vector3=g.pos.direction_to(center)
	var up:=Vector3.UP
	if absf(ahead.y)>.985:
		# Looking nearly vertically, align the mirrors with the convoy.
		var yaw:float=ships[0].yaw if ships else .0
		up=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	frame=Basis.looking_at(ahead,up)
	spread=clampf(center.distance_to(g.pos)*.215,136.,640.)
	stage.prepare(source.body)
	g.flourish.begin(g,2,source)
	voices[0].play()
	show()

func _split(t:float):
	var open:=smoothstep(.0,LOCK,t)
	var shift:=sin(PI*open)
	center=source.pos
	for i in 2:
		var sign_:float=2.*i-1.
		var p:=Vector3(sign_*open,open*.21+shift*(.54 if i else -.21),.51*open+.28*shift)
		mirrors[i]=center+frame*p*spread
		mirrors[i].y=maxf(66.,mirrors[i].y)
	mirrors[2]=center

func _commit(g):
	var path:Vector3=g.velocity.limit_length(400.)
	upper=g.pos.y<6520.
	for i in 3:
		var moment:float=SHOTS[i]+Fold.FLIGHT-LOCK
		var height:float=[.0,-32.,22.][i]*(1. if upper else -1.)
		var gate:Vector3=g.pos+path*moment+Vector3.UP*height
		gate.y=clampf(gate.y,10.,7120.)
		waves.append(Fold.new(SHOTS[i],mirrors[i],gate,i,frame.z))

func _interrupted()->bool:
	# Allied chip damage hardly reaches the mechanical guard. Magic cuts
	# through it and leaves a much larger hull loss for each guard point.
	var hull:float=maxf(.0,last_hp-source.hp)
	var armor:float=maxf(.0,last_guard-source.guard)
	var broken:bool=last_guard>.0 and source.guard<=.0
	if source.last_attack==1 and hull>armor*.34:lost+=hull
	last_hp=source.hp
	last_guard=source.guard
	return broken or lost>=13.

func _break(g):
	g.flourish.counter(g,2,source)
	g.cards.mark(g,source,2)
	breaks+=1
	live=false
	hint=""
	waves.clear()
	stage.restore()
	_silence()
	fragments=.64
	wait=10.
	voices[4].play()
	g.duo.charge(g,5.)
	g.announced("PRISM BREAK    /    折光解除",1.24)
	stage.shatter(self,.0)

func _contact(g,old:float):
	var moved:bool=solo!=g.human or g.duo.recall or g.pos.distance_squared_to(previous)>155.*155.
	if moved or touched or g.detach>.0 or g.return_t>.0:return
	for wave in waves:
		var gap:=wave.check(old,age,previous,g.pos,g.human)
		if gap>2.7:continue
		close=true
		if gap>1.:continue
		wave.spent=true
		if g.invulnerable>.0 or not g.clear_path(wave.emission,g.pos):continue
		touched=true
		crossings+=1
		g.damaged(11.,"FIELD",wave.emission)
		break

func _alert(g):
	if age<LOCK:
		hint="折光分身  /  魔法攻击金环" if g.human else "折光分身  /  击破金环架势"
		return
	for i in 3:
		var remaining:float=SHOTS[i]+Fold.FLIGHT-age
		if remaining<-.04:continue
		var direction:="上升" if upper else "下降"
		if not g.human:direction="拉升" if upper else "俯冲"
		hint="极光 %d/3  /  %s脱离  %.1f"%[i+1,direction,maxf(.0,remaining)]
		return
	hint=""

func advance(g,dt:float,ace,ships:Array):
	if g.cut or g.down or g.phase_done or not _valid(ace):
		if source or live or fragments>0.:clear()
		return
	if source!=ace:
		clear()
		source=ace
		wait=1.3
	if dt<=0.:return
	if fragments>.0:
		fragments=maxf(.0,fragments-dt)
		if fragments>.0:stage.shatter(self,1.-fragments/.64)
		else:_end()
		return
	if not live:
		wait-=dt
		if wait>.0 or not _can_start(g):return
		_begin(g,ships)
	var old:=age
	age+=dt
	if old<LOCK:_split(minf(age,LOCK))
	if age<SHOTS[2] and _interrupted():
		_break(g)
		return
	if old<LOCK and age>=LOCK:_commit(g)
	while throws<3 and age>=SHOTS[throws]:
		voices[throws+1].play()
		throws+=1
	_contact(g,old)
	previous=g.pos
	solo=g.human
	if g.down or g.cut:
		clear()
		return
	if age>=END:
		if not touched:
			dodges+=1
			if close:g.duo.charge(g,4.)
		_end()
		wait=[10.9,9.2,7.8][clampi(g.host.difficulty,0,2)]
		return
	_alert(g)
	stage.render(g,self)
