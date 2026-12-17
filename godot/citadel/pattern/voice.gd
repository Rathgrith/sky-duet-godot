extends Node
## Finite sounds were rendered from the flight's original oscillators.
## The sustained trio and the stereo direction follow the live encounter.
const WARNING=preload("res://citadel/pattern/warning.res")
const LEFT=preload("res://citadel/pattern/left.res")
const RIGHT=preload("res://citadel/pattern/right.res")
const BREAK=preload("res://citadel/pattern/break.res")
const DODGE=preload("res://citadel/pattern/dodge.res")
const CRACK=preload("res://citadel/pattern/crack.res")
const NOTES=[147.,220.,294.]
const FORKS=[[.06,-1.,.214],[.22,1.,.138],[.47,-.58,.118],[.83,.68,.106],
	[1.06,-1.,.145],[1.29,.87,.181],[1.42,-.36,.134],[1.56,1.,.103]]
var mixer
var cue:AudioStreamPlayer
var tones:Array[AudioStreamPlayer]=[]
var forks:Array[AudioStreamPlayer]=[]
var next:=0
var fired:=false
var held:=false

func _channel(clip:AudioStream)->AudioStreamPlayer:
	var channel:=AudioStreamPlayer.new()
	channel.stream=clip
	add_child(channel)
	return channel

func _split(side:int,note:int)->AudioStreamWAV:
	var clip:=AudioStreamWAV.new()
	clip.mix_rate=24000
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.stereo=true
	var samples:=PackedByteArray()
	if note<0:
		var original:PackedByteArray=CRACK.data
		samples.resize(original.size()*2)
		for i in range(0,original.size(),2):
			samples.encode_s16(2*i+2*side,original.decode_s16(i))
	else:
		clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		clip.loop_end=120
		samples.resize(480)
		for i in 120:
			var wave:=sin(TAU*i/120.)
			if note!=1: wave=asin(wave)*2./PI
			samples.encode_s16(4*i+2*side,roundi(wave*28179.))
	clip.data=samples
	return clip

func _init():
	set_process(false)
	cue=_channel(WARNING)
	for j in 3:
		for side in 2:
			tones.append(_channel(_split(side,j)))
	for side in 2:
		var crack:=_channel(_split(side,-1))
		crack.max_polyphony=4
		forks.append(crack)

func _process(_dt):
	if not is_instance_valid(mixer): return
	var pause:bool=mixer.paused
	if held==pause: return
	held=pause
	for player in get_children():
		player.stream_paused=held

func stop():
	for player in get_children():
		player.stop()
		player.stream_paused=false
	held=false
	set_process(false)

func _play(g,clip:AudioStream):
	mixer=g.sound
	cue.stream=clip
	cue.play()
	set_process(true)

func award(g,broken:bool):
	_play(g,BREAK if broken else DODGE)

func start(g,p:Dictionary):
	stop()
	_play(g,WARNING)
	if p.kind!="arc": return
	next=0
	fired=false
	for v in tones:
		v.volume_db=-80.
		v.play()
	advance(g,p)

func _gain(volume:float,pan:float,side:int)->float:
	var angle:=(1.+clampf(pan,-.94,.94))*PI*.25
	return linear_to_db(maxf(.0001,volume*(cos(angle) if side==0 else sin(angle))))

func advance(g,p:Dictionary):
	if p.kind!="arc": return
	var elapsed:float=p.age-p.windup
	var right:Vector3=g.cam.basis.x
	var delta:Vector3=p.center-g.cam.position
	var pan:=.58*delta.dot(right)/(delta.length()+24.)
	var side:float=p.side.dot(right)
	var hand:float=p.hand*side
	var u:=clampf(p.age/p.windup,0.,1.)
	var rise:=u*u
	var near:=1.-smoothstep(65.,1270.,(p.center-g.pos).dot(p.normal))
	var swell:=smoothstep(.03,.44,u)*(.32+.68*rise)*(1.-.47*smoothstep(.95,1.,u))
	var level:=.038*swell if elapsed<0. else .019+.018*near
	if g.host.cockpit and not g.human: level*=.73
	for j in 3:
		var vibrato:=sin(36.*p.age+9.*rise+j*2.13)
		var f:=.61+1.21*rise if elapsed<0. else .76+.32*near+.56*exp(-elapsed*9.)
		for ch in 2:
			var v:=tones[j*2+ch]
			v.pitch_scale=NOTES[j]*(f+.013*vibrato)/200.
			v.volume_db=_gain(level*(1.+.19*vibrato),pan+(j-1)*side*(.34+.41*near),ch)
	if elapsed<0.: return
	if not fired and elapsed<.24:
		fired=true
		_play(g,LEFT if hand<0. else RIGHT)
	while fired and next<FORKS.size() and elapsed>=FORKS[next][0]:
		var item:Array=FORKS[next]
		next+=1
		if elapsed-item[0]>=.119: continue
		for ch in 2:
			forks[ch].pitch_scale=1.03+.21*item[1]
			forks[ch].volume_db=_gain(item[2],pan+hand*item[1]*.78,ch)
			forks[ch].play()
