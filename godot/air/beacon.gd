extends RefCounted
## The glint below the cloud deck heralds the citadel. Both pulses and
## foreground chatter key off the regroup clock, even during slow motion.
const RATE:=24000
const ACCENTS:=[Vector2(-.37,.16),Vector2(.01,.16),Vector2(.39,.65)]
static var clips:Array[AudioStreamWAV]=[]
var schedule:Array[Vector2]=[]
var index:=0
var origin:=Vector3.ZERO
var intensity:=0.

# Stereo pair from audio.js, with the delayed return on the right.
static func _sample(t:float,duration:float,level:float,attack:float,sustain:float)->float:
	if t<=0. or t>=duration+.004:return 0.
	var hold:=lerpf(attack,duration,sustain)
	var gain:=0.
	if t<attack:gain=level*t/attack
	elif t<hold:gain=level*lerpf(1.,.79,(t-attack)/(hold-attack))
	elif t<duration:gain=exp(lerpf(log(.79*level),log(.0001),(t-hold)/(duration-hold)))
	else:gain=.0001*(1.-(t-duration)/.004)
	return gain*sin(TAU*932.*t)

static func _clip(duration:float)->AudioStreamWAV:
	var n:=ceili((maxf(duration,.106+duration*.78)+.004)*RATE)
	var data:=PackedByteArray()
	data.resize(n*4)
	var left:=Vector2.from_angle(.64*PI*.25)*32767.
	var right:=Vector2.from_angle(1.29*PI*.25)*32767.
	for i in n:
		var t:=float(i)/RATE
		var v:=left*_sample(t,duration,.064,.008,.83)+right*_sample(t-.106,duration*.78,.021,.014,.5)
		data.encode_s16(i*4,roundi(v.x))
		data.encode_s16(i*4+2,roundi(v.y))
	var sound:=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=RATE
	sound.stereo=true
	sound.data=data
	return sound

func reset(audio):
	schedule.clear()
	origin=Vector3.ZERO
	index=0
	intensity=0.
	audio.beacon.stop()

func arm(audio,calls:Array):
	reset(audio)
	if clips.is_empty():clips.assign([_clip(.16),_clip(.65)])
	for cue in calls:
		for offset in ACCENTS:schedule.append(Vector2(cue[0]+offset.x,offset.y))

func advance(g,elapsed:float):
	if index<schedule.size() and elapsed>=schedule[index].x:
		if index==0:
			var orientation:Basis=g.rider.attitude if g.human else g.hero.basis
			origin=g.pos+orientation*Vector3(-.226,-.19,-1.)*(3200.+g.speed*4.)
		var sound:AudioStreamPlayer=g.sound.beacon
		sound.stream=clips[int(schedule[index].y>.3)]
		sound.play()
		index+=1
	if not index:return
	var part:=schedule[index-1]
	var age:=elapsed-part.x
	intensity=smoothstep(0.,.05,age)*(1.-smoothstep(part.y-.04,part.y+.06,age))
	if intensity<=0.:return
	var size:=clampf(origin.distance_to(g.pos)*.033,25.,150.)
	g.fx._sprite(1,origin,size*2.85,Color(Color("ff671e").srgb_to_linear(),intensity*.52),0.,4.)
	g.fx._sprite(1,origin,size*1.37,Color(Color("ffdb66").srgb_to_linear(),intensity),3.,6.,.66,.042,2.7)
	g.fx._sprite(1,origin,size*.28,Color(Color.WHITE,intensity),0.,6.,1.,0.,5.)
