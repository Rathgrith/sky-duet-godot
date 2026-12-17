extends RefCounted
## An observer hears the engine, intake and the trailing wash on different
## bearings. Buses are private to a live sortie and retire on scene exit.
var layers:=[]
var active:=false
var wake:=0.
var bearing:=0.
var rate:=1.
var age:=-1.
var plane:=-1
var envelope:=0.
var pan:=0.

func _open(a,id:int,source:String,offset:float,freq:float,resonance:float,band:=false):
	var name_:=StringName("DuetPass%d_%d"%[a.get_instance_id(),id])
	AudioServer.add_bus()
	var idx:=AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,name_)
	AudioServer.set_bus_send(idx,&"Master")
	var filter:AudioEffectFilter=AudioEffectBandPassFilter.new() if band else AudioEffectLowPassFilter.new()
	filter.cutoff_hz=freq
	filter.resonance=resonance
	var panner:=AudioEffectPanner.new()
	AudioServer.add_bus_effect(idx,filter)
	AudioServer.add_bus_effect(idx,panner)
	var voice:AudioStreamPlayer=a.player(a.sounds[source])
	voice.bus=name_
	voice.volume_db=-80.
	layers.append({"bus":name_,"node":voice,"filter":filter,"pan":panner,"start":offset,"gain":0.})

func _aim(i:int,hz:float,gain:float,direction:float,dt:float,step:float):
	var item:Dictionary=layers[i]
	item.filter.cutoff_hz=lerpf(item.filter.cutoff_hz,hz,1.-exp(-dt/.029))
	item.pan.pan=lerpf(item.pan.pan,clampf(direction,-1.,1.),1.-exp(-dt/(.055 if i>2 else .021)))
	item.gain=lerpf(item.gain,gain,1.-exp(-dt/step))
	item.node.volume_db=linear_to_db(maxf(.0001,.88*envelope*item.gain))

func _start(a,g,view):
	if layers.is_empty():
		_open(a,0,"jet",0.,1150.,.74)
		_open(a,1,"wind",.42,1470.,1.16,true)
		_open(a,2,"wind",2.66,780.,1.9,true)
		_open(a,3,"wind",1.1,314.,.75)
		_open(a,4,"wind",2.14,314.,.75)
	active=true
	wake=0.
	bearing=view.pan
	plane=g.host.plane
	envelope=0.
	for item in layers:
		item.node.volume_db=-80.
		item.gain=0.
		item.node.play(item.start)

func update(a,g,view,dt:float):
	if not view.active:
		if active:stop()
		return
	if not active or age>view.age or plane!=g.host.plane:_start(a,g,view)
	age=view.age
	pan=view.pan
	var boost:=clampf(g.control.throttle,0.,1.)
	var speed:=smoothstep(48.,385.,g.speed)
	var power:=.62+.24*speed+.23*boost
	var near:=1./pow(1.+maxf(0.,view.distance-23.)/135.,1.32)
	var close:=1.-smoothstep(19.,202.,view.distance)
	var rear:=smoothstep(-106.,124.,view.radial)
	var shift:=1./(1.+.48*tanh(view.radial/237.))
	var strength:=near*power
	rate=(.83+.24*speed+.18*boost)*shift
	envelope=lerpf(envelope,1.,1.-exp(-dt/.038))
	layers[0].node.pitch_scale=lerpf(layers[0].node.pitch_scale,rate,1.-exp(-dt/.027))
	_aim(0,(460.+1820.*near+517.*boost)*shift,.174*strength*(.76+.35*rear),.91*pan,dt,.033)
	var brush:=1.+.15*sin(age*49.)+.08*sin(age*81.)
	_aim(1,(580.+2020.*close+380.*near)*shift,strength*(.081+.221*close)*brush,.91*pan,dt,.019)
	_aim(2,(522.+187.*speed+128.*boost)*shift,.29*strength*(1.-.78*rear),.91*pan,dt,.033)
	var target:=strength*(.12+.93*rear)*(.51+.49*speed)
	wake=lerpf(wake,target,1.-exp(-dt*(10. if target>wake else 2.9)))
	bearing=lerpf(bearing,pan,1.-exp(-dt*6.5))
	for i in 2:
		var side:=i*2-1
		var beat:=1.+.14*sin(33.*age+side)+.11*sin(59.*age-side)
		_aim(i+3,(154.+314.*wake+126.*boost)*(1.+.09*side)*beat,(.85+.15*boost)*wake*beat,.57*bearing+side*(.16+.24*close),dt,.036)
	a.jet.volume_db=lerpf(a.jet.volume_db,-64.,1.-exp(-dt*27.))
	a.wind.volume_db=lerpf(a.wind.volume_db,-64.,1.-exp(-dt*27.))

func pause(paused:bool):
	if active:
		for item in layers:item.node.stream_paused=paused

func stop():
	for item in layers:
		if is_instance_valid(item.node):item.node.stop()
	active=false
	age=-1.

func dispose():
	stop()
	for item in layers:
		var idx:=AudioServer.get_bus_index(item.bus)
		if idx>0:AudioServer.remove_bus(idx)
		if is_instance_valid(item.node) and item.node.is_inside_tree():item.node.queue_free()
	layers.clear()
