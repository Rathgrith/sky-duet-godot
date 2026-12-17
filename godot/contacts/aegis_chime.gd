extends RefCounted
## One selected event per frame. The existing flight bus owns ducking,
## pause, shot cutoffs and cleanup, including the low-pass filter.
const BANK=preload("res://contacts/aegis_bank.res")
var point:=Vector3.ZERO
var priority:=0
var kind:=0
var last:=-1.
var previous:=0
var fired:=0
var softer:=false

func clear():
	priority=0
	last=-1.

func request(g,u,reformed:bool,magic:bool):
	var rank:=2 if reformed else 3 if u==g.target else 1
	if rank<=priority:return
	priority=rank
	kind=int(magic)+(2 if reformed else 0)
	point=g.aim(u)
	softer=u.kind in ["SEAL","FORTRESS"] and not reformed

func play(g):
	if not priority:return
	var rank:=priority
	priority=0
	if g.time>=last and g.time-last<.146 and rank<=previous:return
	var audio=g.sound
	if not audio or not "motor" in audio or audio.paused or g.host.volume<=0:return
	var motor=audio.motor
	if not motor.active or not motor.buses:return
	if not motor.channels.has("aegis"):motor._voice(audio,"aegis",null,-3100.,.68)
	var delta:Vector3=point-g.cam.position
	var side:=clampi(roundi(4.*delta.dot(g.cam.basis.x)/(delta.length()+30.)),-4,4)
	motor._trigger("aegis",BANK.clips[kind*9+side+4],.84*(.62 if rank==1 else 1.)*(.7 if softer else 1.))
	last=g.time
	previous=rank
	fired+=1
