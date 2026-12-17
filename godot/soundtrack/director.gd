extends RefCounted
## The playback head is the clock. Camera slow motion, pausing, loading
## checkpoints and replay scrubbing never advance a second gameplay clock.
const SUITES=["cloud","fault","","frost","sun"]
const BPM=[168.,144.,0.,120.,160.]
# Scene IDs are also resource suffixes. 4 is always the non-looping coda.
const CODA:=4
const CRISIS:=5
const SPRINT:=6
var suite:=-1
var part:=-1
var pending:=-1
var bar:=0.
var edge:=-1.
var cut_at:=0.
var incoming:AudioStreamOggVorbis
var retiring:AudioStreamPlayer
var release:=0.
var gain:=-60.
var finish_after:=-1.
var last_offset:=0.
var switches:=0

func position(deck:AudioStreamPlayer)->float:
	return deck.get_playback_position()+AudioServer.get_time_since_last_mix()

func _load_cue(p:int)->AudioStreamOggVorbis:
	var path:="res://soundtrack/%s_%d.res"%[SUITES[suite],p]
	return load(path) if ResourceLoader.exists(path) else null

func _retire():
	if is_instance_valid(retiring):
		retiring.stop()
		retiring.queue_free()
	retiring=null

func start(a,mission:int)->bool:
	if mission==2:return false
	suite=mission
	part=-1
	pending=-1
	finish_after=-1.
	switches=0
	bar=240./BPM[suite]
	incoming=_load_cue(0)
	if not incoming:
		suite=-1
		return false
	pending=0
	_transition(a,0.)
	return true

func stop():
	_retire()
	suite=-1
	part=-1
	pending=-1
	incoming=null
	finish_after=-1.

func pause(a,value:bool):
	if suite<0:return
	if is_instance_valid(retiring):retiring.stream_paused=value
	a.music.stream_paused=value

func _transition(a,late:float):
	_retire()
	retiring=a.music
	release=.235 if pending!=CODA else .53
	part=pending
	pending=-1
	switches+=1
	last_offset=late
	a.music=a.player(incoming)
	gain=-23. if switches==1 else -15.
	a.music.volume_db=-80. if not a.host.bgm else gain
	a.music.play(late)
	incoming=null
	if part==CODA:finish_after=8.*bar-.09

func cue(a,id:int):
	if suite<0 or part==CODA or id==pending or pending==CODA:return
	if id<0 or id>SPRINT or id>=CRISIS and suite not in [3,4]:return
	if id==part:
		pending=-1
		incoming=null
		return
	var piece:=_load_cue(id)
	if not piece:return
	incoming=piece
	pending=id
	edge=position(a.music)
	# Start the crisis ostinato on a downbeat. Sprint pickups land on
	# beats 1 or 3. The ace reveal and coda can interrupt on any beat,
	# including when either of the longer loops is about to wrap.
	var unit:=bar
	if id==SPRINT:unit=bar*.5
	elif id==3 or id==CODA:unit=bar*.25
	cut_at=ceil((edge+.005)/unit)*unit

func route(a,key:String):
	match suite:
		0:cue(a,{"sky":0,"escort":1,"gate":0,"ship":2,"core":3}.get(key,0))
		1:cue(a,2 if key=="escort" else 0)
		3,4:cue(a,{"gate":1,"ship":2,"core":3}.get(key,0))

func advance(a,dt:float,duck:bool):
	if suite<0 or a.paused:return
	var now:=position(a.music)
	if pending>=0:
		# A loop is an exact bar boundary. Allow a mixer-block discrepancy
		# between queries, but never mistake a stale frame for a full loop.
		if now+.08<edge:now+=a.music.stream.get_length()
		if now>=cut_at-.002 or not a.music.playing:
			_transition(a,clampf(now-cut_at,.0,.085))
			now=0.
	var level:float=maxf(-75.,linear_to_db(a.host.bgm/8.))
	var goal:float=(-15.3 if duck else -8.6)+level
	gain=move_toward(gain,goal,dt*(53. if gain>goal else 26.))
	a.music.volume_db=gain if a.host.bgm else -80.
	if is_instance_valid(retiring):
		release-=dt
		retiring.volume_db=move_toward(retiring.volume_db,-80.,dt*129.) if a.host.bgm else -80.
		if release<=0.:_retire()
	if part==CODA and finish_after>0. and (now>=finish_after or not a.music.playing):
		a.song("home")
