extends RefCounted
## Two kinds of short transients on each side of the current camera.
## The nearest active member wins each slot, even when all eight fire.
const RATE:=24000
const MELODIES:=[[74,81],[79,76],[76,83,88]]
var slots:Array[Dictionary]=[]
var bank:Array[AudioStreamWAV]=[]
var battle_id:=-1
var cursor:=-INF
var time:=0.
var seed:=0
var signals:AudioStreamPlayer
var emitted:=0

func _rand()->float:
	seed=(seed+0x6d2b79f5)&0xffffffff
	var t:=((seed^(seed>>15))*(seed|1))&0xffffffff
	t=((t+((t^(t>>7))*(61|t)))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func _pcm(samples:PackedFloat32Array,stereo:bool)->AudioStreamWAV:
	var peak:=.01
	for v in samples:peak=maxf(peak,absf(v))
	var bytes:=PackedByteArray()
	bytes.resize(samples.size()*2)
	for i in samples.size():bytes.encode_s16(2*i,roundi(samples[i]*32760./peak))
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=RATE
	wav.stereo=stereo
	wav.data=bytes
	return wav

func _burst(launch:bool)->AudioStreamWAV:
	seed=11423 if launch else 9503
	var data:=PackedFloat32Array()
	data.resize(11328 if launch else 2640)
	var bass:=0.
	var mid:=0.
	var top:=0.
	var phase:=0.
	for i in data.size():
		var n:=_rand()*2.-1.
		var t:=i/float(RATE)
		bass+=.07*(n-bass)
		mid+=.34*(n-mid)
		top+=.74*(n-top)
		var rush:=mid-bass
		var edge:=top-mid
		var v:float
		if launch:
			var swell:=(1.-exp(-36.*t))*exp(-7.2*t)
			phase+=TAU*(121.+525.*swell+63.*rush)/RATE
			v=swell*(2.03*rush+2.81*bass+.57*sin(phase)+1.17*edge)+exp(-52.*t)*(.41*sin(TAU*126.*t)+1.14*edge)
		else:
			var snap:=exp(-108.*t)
			phase+=TAU*(129.+275.*snap+46.*bass)/RATE
			v=(.65*sin(phase)+1.27*rush)*exp(-38.*t)+1.87*edge*snap+exp(-150.*absf(t-.029))*(1.23*bass+.28*sin(phase*2.4))
		data[i]=tanh(v)*minf(1.,minf(i/39.,(data.size()-1-i)/242.))
	return _pcm(data,false)

func _chord(notes:Array)->AudioStreamWAV:
	var data:=PackedFloat32Array()
	data.resize(2*roundi(RATE*(.54+(notes.size()-1)*.062)))
	var knee:=.006+.534*.053
	for i in notes.size():
		var step:=TAU*440.*pow(2.,(notes[i]-69.)/12.)/RATE
		var pan:=.17 if i%2 else -.17
		for k in int(.54*RATE):
			var t:=float(k)/RATE
			var env:=t/.006 if t<.006 else lerpf(1.,.79,(t-.006)/(knee-.006)) if t<knee else .79*exp(-6.3*(t-knee)/(.54-knee))
			var a:=k*step
			var sample:=env*(sin(a)+.09*sin(2.*a)+.26*sin(3.*a)+.04*sin(4.*a)+.017*sin(5.*a)+.048*sin(6.*a))
			var j:=2*(k+roundi(.062*RATE*i))
			data[j]+=sample*sqrt(.5-.5*pan)
			data[j+1]+=sample*sqrt(.5+.5*pan)
	return _pcm(data,true)

func prepare(sound):
	signals=sound.player()
	signals.volume_db=-20.
	bank.append(_burst(false))
	bank.append(_burst(true))
	for notes in MELODIES:bank.append(_chord(notes))

func confirm(mode:int):
	signals.stream=bank[mode+2]
	signals.play()

func _open(sound):
	for i in 4:
		var bus:=StringName("DuetWing%d_%d"%[sound.get_instance_id(),i])
		AudioServer.add_bus()
		var idx:=AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,bus)
		AudioServer.set_bus_send(idx,&"Master")
		var filter:=AudioEffectLowPassFilter.new()
		filter.resonance=.66
		var panner:=AudioEffectPanner.new()
		AudioServer.add_bus_effect(idx,filter)
		AudioServer.add_bus_effect(idx,panner)
		var player:AudioStreamPlayer=sound.player(bank[i/2])
		player.bus=bus
		player.max_polyphony=2
		slots.append({"bus":bus,"player":player,"filter":filter,"panner":panner,"until":0.,"pan":0.,"start":-1.,"distance":INF})

func stop():
	if is_instance_valid(signals):signals.stop()
	for slot in slots:
		slot.until=0.
		slot.start=-1.
		slot.player.stop()

func dispose():
	stop()
	for slot in slots:
		slot.player.bus=&"Master"
		var index:=AudioServer.get_bus_index(slot.bus)
		if index>0:AudioServer.remove_bus(index)
	slots.clear()

func update(g,real:float):
	var t:float=g.duo.simulation_time
	if battle_id!=g.get_instance_id() or t<cursor:
		stop()
		cursor=-INF
		battle_id=g.get_instance_id()
	var after:=maxf(cursor,t-.094*(.36 if g.duo.slow>0. else 1.))
	cursor=t
	time+=real
	if g.mission==2 or g.cut or g.down or g.sound.paused or g.host.volume==0:
		stop()
		return
	if after>=t:return
	if slots.is_empty():_open(g.sound)
	for slot in slots:slot.distance=INF
	for u in g.friends:
		if u.kind!="FALCON" or not u.alive:continue
		var state=g.orders.wing[u.site]
		if not state:continue
		var delta:Vector3=u.pos-g.cam.position
		var d:=delta.length()
		var side:float=delta.dot(g.cam.basis.x)
		for i in 2:
			var at:float=state.last if i else state.gun_at
			if at<=after or at>t+.00001:continue
			var slot:=slots[i*2+int(side>0.)]
			if time<slot.until or d>=slot.distance:continue
			slot.distance=d
			slot.pan=clampf(.97*side/(d+9.),-1.,1.)
			slot.pitch=1.+.048*sin(u.site*3.79+at*19.)
	var inside:=float(g.host.cockpit and not g.human)
	for i in 4:
		var slot:=slots[i]
		var launch:=i>=2
		if slot.distance<INF:
			var near:=1.-smoothstep(60.,1650. if launch else 1220.,slot.distance)
			var level:float=near/(1.+slot.distance/460.)
			if level<.035:continue
			slot.pan*=1.-.23*inside
			slot.panner.pan=slot.pan
			slot.filter.cutoff_hz=(1150.+near*3600.)*(1.-.53*inside)
			slot.player.pitch_scale=slot.pitch
			slot.player.volume_db=linear_to_db(.91*(.139 if launch else .113)*level*(1.-.5*inside))
			slot.player.play()
			slot.start=time
			slot.until=time+(.211 if launch else .043)
			emitted+=1
		elif launch and time-slot.start<.31:
			slot.panner.pan=lerpf(slot.pan,slot.pan*.19,clampf((time-slot.start)/.27,0.,1.))
