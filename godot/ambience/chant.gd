extends RefCounted
## The spell and link are separate clocks: charms turn in real game time,
## beam and duet follow the remaining simulation timers, including slow-mo.
const NOTES=preload("res://ambience/chant_bank.res")
const CLOCK=preload("res://magic/cadence.gd")
const RATE:=.64
var buses:Array[StringName]=[]
var keys:Array[AudioStreamPlayer]=[]
var layers:Array[AudioStreamPlayer]=[]
var panners:Array[AudioEffectPanner]=[]
var air:AudioEffectBandPassFilter
var cursor:=0
var owner:=-1
var stamp:=-10.
var spell_start:=-10.
var previous:=-1.
var dream:=-1
var team:=-1
var mirror:=false
var active:=false
var beam:=false
var run:=0.
var pending:=""
var direction:=0.
var next_hit:=0.
var rings:=0
var stars:=0
var attacks:=0
var impacts:=0

func _bus(a,to:StringName)->StringName:
	var name_=StringName("DuetSpell%d_%d"%[a.get_instance_id(),buses.size()])
	AudioServer.add_bus()
	var slot:=AudioServer.bus_count-1
	AudioServer.set_bus_name(slot,name_)
	AudioServer.set_bus_send(slot,to)
	buses.append(name_)
	return name_

func _open(a):
	var parent:StringName=a.motor.group if a.motor.buses else &"Master"
	var out:=_bus(a,parent)
	var bus:=AudioServer.get_bus_index(out)
	var shade:=AudioEffectLowPassFilter.new()
	shade.cutoff_hz=3050.
	shade.resonance=.64
	AudioServer.add_bus_effect(bus,shade)
	AudioServer.set_bus_volume_db(bus,linear_to_db(.84))
	# Two overlapping melodic phrases peak at eleven voices.
	for i in 12:
		var key:AudioStreamPlayer=a.player()
		key.bus=out
		keys.append(key)
	# Three sustained lines, two opposing launch accents, one hit return.
	for i in 6:
		var layer:AudioStreamPlayer=a.player(NOTES.layers[i] if i<3 else null)
		layer.bus=_bus(a,out)
		bus=AudioServer.get_bus_index(layer.bus)
		if i==2:
			air=AudioEffectBandPassFilter.new()
			air.resonance=.86
			air.cutoff_hz=770.
			AudioServer.add_bus_effect(bus,air)
		var pan:=AudioEffectPanner.new()
		AudioServer.add_bus_effect(bus,pan)
		panners.append(pan)
		layers.append(layer)

func stop():
	pending=""
	if not active:return
	for p in keys:
		if is_instance_valid(p):p.stop()
	for p in layers:
		if is_instance_valid(p):p.stop()
	beam=false
	active=false
	team=-1
	dream=-1
	next_hit=0.

func dispose():
	stop()
	for p in keys+layers:
		if is_instance_valid(p):
			p.bus=&"Master"
			p.stream=null
			if p.is_inside_tree():p.queue_free()
	keys.clear()
	layers.clear()
	air=null
	panners.clear()
	for i in range(buses.size()-1,-1,-1):
		var bus:=AudioServer.get_bus_index(buses[i])
		if bus>0:AudioServer.remove_bus(bus)
	buses.clear()
	owner=-1
	previous=-1.
	cursor=0

func _note(clip:AudioStreamWAV):
	var p:=keys[cursor]
	cursor=(cursor+1)%keys.size()
	p.stream=clip
	p.play()

func _accent(i:int,clip:AudioStreamWAV,pan:float):
	panners[i].pan=pan
	layers[i].stream=clip
	layers[i].play()

func bearing(g,point:Vector3)->float:
	var v:Vector3=point-g.cam.position
	return v.dot(g.cam.basis.x)/(v.length()+12.)

func hit(g,kind:String,point:Vector3):
	if not g.human or pending or g.time<next_hit or kind not in ["beam","dream","nova"]:return
	pending=kind
	next_hit=g.time+.139
	direction=.69*bearing(g,point)

func _line(i:int,hz:float,gain:float,pan:float,step:float,base:float,freq_tau:float,level_tau:float,pan_tau:float):
	var p:=layers[i]
	var f:=1.-exp(-step/freq_tau)
	if i==2:air.cutoff_hz=lerpf(air.cutoff_hz,hz,f)
	else:p.pitch_scale=lerpf(p.pitch_scale,hz/base,f)
	p.volume_db=linear_to_db(maxf(.00001,lerpf(db_to_linear(p.volume_db),gain,1.-exp(-step/level_tau))))
	panners[i].pan=lerpf(panners[i].pan,pan,1.-exp(-step/pan_tau))

func _sustain(left:float,pan:float,attack:bool,step:float):
	if not beam or run>4.3:
		run=0.
		beam=true
		air.cutoff_hz=770.
		for i in 3:
			layers[i].volume_db=-80.
			layers[i].pitch_scale=.78 if i==2 else 1.
			panners[i].pan=0.
			layers[i].play()
		if attack:
			attacks+=1
			_note(NOTES.cues.low)
			_accent(3,NOTES.cues.near,pan)
			_accent(4,NOTES.cues.far,-pan)
	run+=step
	var age:=maxf(0.,2.41-left)
	var spin:=sin(age*TAU*6.8)
	var swirl:=sin(age*TAU*1.47)
	var power:=smoothstep(0.,.29,left)*(.96+.06*spin)
	var glide:=1.+.35*exp(-age*11.)-.29*(1.-power)
	_line(0,73.42*glide,.082*power,pan*.35,step,73.,.023,.038,.043)
	_line(1,(148.+2.4*spin)*glide,(.049+.009*swirl)*power,pan+.27*swirl,step,148.,.016,.026,.037)
	_line(2,(868.+175.*spin+116.*swirl)*glide,(.212+.035*spin)*power,pan-.27*swirl,step,0.,.018,.017,.029)

func update(a,g,step:float):
	if not "incantation" in g:
		stop()
		return
	if owner!=g.get_instance_id() or previous>g.time:
		stop()
		owner=g.get_instance_id()
		spell_start=-10.
		stamp=-10.
	previous=g.time
	# Consume even inaudible events once. A resumed effect can continue but
	# must not play its launch again, even on the same simulation frame.
	var fresh:=0
	if g.incantation_time!=stamp:
		stamp=g.incantation_time
		if g.incantation==1:spell_start=stamp if not g.host.pilot else -10.
		elif not g.incantation:spell_start=-10.
		if absf(g.time-stamp)<.125:fresh=g.incantation
	if not g.human or a.paused or a.observer.active or g.cut or g.down or g.host.volume<=0. or (g.mission==0 and (g.phase_done or g.drill.waiting or g.bastion.regroup)) or (g.mission==1 and g.ridge.complete):
		stop()
		return
	var turn:float=(g.time-spell_start)*RATE
	var circle:bool=not g.host.pilot and turn>=0. and turn<1.
	if not active:
		if not circle and g.flash<=0. and g.double<=0.:
			pending=""
			return
		if not keys:_open(a)
		active=true
	if circle:
		var i:=mini(9,floori(turn*10.))
		if i!=dream and (dream>=0 or fresh==1):
			_note(NOTES.dream[i])
			rings+=1
		dream=i
	elif dream>=0:
		_note(NOTES.cues.home)
		dream=-1
	if g.flash>0.:
		_sustain(g.flash,.57*bearing(g,g.beam_tip),fresh==1,step)
	elif beam:
		for i in 3:layers[i].stop()
		beam=false
		_note(NOTES.cues.release)
	if g.double>0.:
		var i:=CLOCK.note(CLOCK.DURATION-g.double)
		if team<0:mirror=bearing(g,g.hero.position)>0.
		if i!=team and (team>=0 or fresh==2):
			var index:=i if i<7 else 7+(i-7)%4
			_note(NOTES.mirror[index] if mirror else NOTES.lead[index])
			stars+=1
		team=i
	elif team>=0:
		_note(NOTES.cues.outro)
		team=-1
	if pending:
		_accent(5,NOTES.cues.beam if pending=="beam" else NOTES.cues.hit,direction)
		impacts+=1
		pending=""
