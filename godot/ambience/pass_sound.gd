extends RefCounted
## The flight mixer owns all players and buses, including these. A pass is
## heard once per serial even if the HUD holds it through a camera change.
const BANK=preload("res://ambience/pass_bank.res")
const CLIMB=[0,2,5,7,9]
const TURN=[7,5,7,9]
const BRUSH=["pass_air0","pass_air1"]
const RING=["pass_note0","pass_note1","pass_note2"]
const SIGNALS=["relay0","relay1","relay2","relay3","relay4","relay5"]
const BURST=["pass_wind","pass_clear","pass_start","pass_end"]
var out:StringName
var muffler:AudioEffectLowPassFilter
var owner:=-1
var last:=-1.
var running:=false
var units:=1
var release:=0.
var clears:=0
var clear_after:=0.
var sound_after:=0.
var brushed:=0
var swept:=0
var started:=0
var ended:=0
var turn:=0
var next_brush:=0.
var next_ready:=0.
var near:=0.
var clip_key:=""
var pitch:=1.
var pending:=[]
var cursor:=0
var counts:={}
var seen:=-1
var spirit:=0
var sync:=false
var links:=0
var pairs:=0
var ready:=false
var bank_at:=-1.
var swaps:=0
var contact:=false
var dashing:=false
var muted:=true
var seat:=-1.

func _open(m,a):
	for key in BRUSH+RING:m._voice(a,key,null,0.,.7,true)
	for key in SIGNALS:m._voice(a,key,null)
	out=m._bus(a,m.group)
	muffler=AudioEffectLowPassFilter.new()
	muffler.cutoff_hz=4800.
	muffler.resonance=.67
	AudioServer.add_bus_effect(AudioServer.get_bus_index(out),muffler)
	m._voice(a,"pass_wind",m.BANK.air,345.,.83,false,out)
	for key in ["pass_clear","pass_start","pass_end"]:m._voice(a,key,null,0.,.7,false,out)

func stop():
	pending.clear()
	muted=true
	seat=-1.
	release=0.
	next_brush=0.

func dispose():
	stop()
	muffler=null
	owner=-1
	last=-1.
	out=&""

func _silence(m):
	if muffler and not muted:
		for key in BRUSH+RING+SIGNALS+BURST:m._stop(key)
	stop()

func _cue(m,key:String):
	m._trigger(SIGNALS[cursor],BANK.cues[key],1.)
	cursor=(cursor+1)%SIGNALS.size()
	counts[key]=counts.get(key,0)+1

func _graze(m,g,e:Dictionary):
	if m.time<next_brush:return
	next_brush=m.time+.124
	var j:=maxi(0,int(e.streak)-1)
	var note:int=CLIMB[j] if j<5 else TURN[(j-5)%4]
	pitch=pow(2.,note/12.)
	near=clampf(e.side,-1.,1.)
	if e.has("point"):
		var v:Vector3=e.point-g.pos
		near=clampf(v.dot(m.ear)/(.36+v.length()),-1.,1.)
	clip_key=("glass" if e.pilot else "bell") if e.human else "jet"
	var brush:String=BRUSH[brushed%BRUSH.size()]
	var bell:String=RING[brushed%RING.size()]
	brushed+=1
	# A late render frame must not delay the note by a whole frame. Seek
	# through its silent lead according to pitch for a 39 ms interval.
	m._trigger(brush,BANK.graze.brush,(.117 if e.human else .145)*(1.-.45*m.seat),.93+.043*(j%4))
	m._trigger(bell,BANK.graze[clip_key],.08 if e.human else .066,pitch,BANK.LEAD-BANK.OFFSET*pitch)
	pending.append([m.time,brush,.91*near,.52*near])
	pending.append([m.time+BANK.OFFSET,bell,.53*near,.075*near])

func _voices(m):
	for i in range(pending.size()-1,-1,-1):
		var note=pending[i]
		var t:float=m.time-note[0]
		m.channels[note[1]].stereo.pan=lerpf(note[2],note[3],clampf(t/.076,0.,1.))
		if t>=.076:pending.remove_at(i)

func _relay(m,g,bank:float):
	var d=g.duo
	var pilot:int=g.host.pilot
	if d.ready and not ready and m.time>=next_ready:
		_cue(m,"ready")
		next_ready=m.time+1.7
	if d.links>links:_cue(m,"link")
	if d.link_chimes>pairs:_cue(m,"pair")
	if d.sync>=100. and not sync:_cue(m,"sync")
	var now:=clampi(floori(g.spirit),0,3)
	if now>spirit:_cue(m,"spirit%d"%now)
	if bank>=0. and bank!=bank_at and g.overdrive<=0.:_cue(m,"bank")
	if d.swaps>swaps:_cue(m,"detach%d"%pilot if g.human else "recall")
	if d.contact and not contact:_cue(m,"contact%d"%(2 if d.last_forced else pilot))
	if g.human and g.dash_time>0. and not dashing:
		var yaw:float=g.rider.yaw
		var pan:float=d.dash_dir.dot(Vector3(cos(yaw),0.,sin(yaw)))
		_cue(m,"dash%d_%d"%[pilot,clampi(roundi(pan*4.),-4,4)])

func _cockpit(m):
	var inside:float=m.seat
	seat=inside if seat<0. else lerpf(seat,inside,1.-exp(-m.dt/.024))
	muffler.cutoff_hz=4800.-2440.*seat
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(out),linear_to_db(1.-.33*seat))

func _rush(m,g):
	var d=g.duo
	var pilot:int=g.host.pilot
	var left:float=g.overdrive
	if left<=0. and not running and release<=0.:return
	_cockpit(m)
	if left>0.:
		units=clampi(d.banked,1,3)
		if not running:
			started+=1
			turn=0
			clears=0
			clear_after=0.
			sound_after=0.
			m._trigger("pass_start",BANK.cues["ignite%d_%d"%[pilot,units]],1.)
		if d.cleared>clears and d.simulation_time>=clear_after:
			# The simulation reports an erasure chord every 180ms at most.
			# Its shorter audio gate is independent of the slow-motion clock.
			clear_after=d.simulation_time+.18
			if m.time>=sound_after:
				var index:=6 if turn==0 and d.reloaded else turn%6
				m._trigger("pass_clear",BANK.cues["clear%d_%d"%[pilot,index]],.78+.105*units)
				sound_after=m.time+.115
				swept+=1
				turn+=1
		release=0.
		var u:=clampf(1.-left/(.70+.4*units),0.,1.)
		var level:float=(.128+.027*units)*smoothstep(0.,.14,u)*smoothstep(0.,.22,left)
		m._loop("pass_wind",level,(318.+pilot*86.+units*46.)*(1.+.82*u),1.,0.,.021)
	else:
		if running:
			m._trigger("pass_end",BANK.cues["end%d"%pilot],.78+.105*units)
			ended+=1
			release=.066
		release=maxf(0.,release-m.dt)
		if release>0.:m._loop("pass_wind",0.,m.channels.pass_wind.filter.cutoff_hz,1.,0.,.012)
		else:m._stop("pass_wind")

func update(m,a,g,enabled:bool):
	var d=g.duo
	if not "pass_events" in d or not "link_chimes" in d:
		if not muted:_silence(m)
		return
	var bank:float=d.bank_result.get("at",-1.)
	var latest:Dictionary=d.pass_events.back() if d.pass_events else {}
	var serial:int=latest.get("serial",-1)
	if g.get_instance_id()!=owner or last>g.time:
		_silence(m)
		owner=g.get_instance_id()
		next_ready=0.
		# A graph opened after the pause menu may still see a recent
		# graze. Only an award from the current simulation tick is new.
		seen=-1 if latest and latest.at==d.simulation_time else serial
		running=g.overdrive>0.
		clears=d.cleared
		turn=0
		clear_after=0.
		sound_after=0.
	if not enabled:
		if not muted:_silence(m)
	else:
		if not muffler:_open(m,a)
		# A restored checkpoint sets cumulative counts. Do not replay its
		# launch, pickup, link or bank history when first attaching the mix.
		if not muted:_relay(m,g,bank)
		else:
			running=g.overdrive>0.
			clears=d.cleared
		if serial!=seen and latest and latest.phase==g.phase and d.simulation_time-latest.at>=0. and d.simulation_time-latest.at<=.1:
			_graze(m,g,latest)
		_voices(m)
		_rush(m,g)
		muted=false
	last=g.time
	seen=serial
	spirit=floori(g.spirit)
	sync=d.sync>=100.
	links=d.links
	pairs=d.link_chimes
	ready=d.ready
	bank_at=bank
	swaps=d.swaps
	contact=d.contact
	dashing=g.dash_time>0.
	running=g.overdrive>0.
	clears=d.cleared
