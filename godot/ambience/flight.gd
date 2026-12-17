extends RefCounted
## Aircraft perspective only. Observer passes, radio and the score retain
## separate mixes. All loops use finite, pre-rendered PCM, never a callback.
const BANK=preload("res://ambience/voices.res")
const SPEC=preload("res://ambience/voices.gd")
const PULSE=preload("res://cockpit/glass_weather.gd")
var sensor=PULSE.new()
var passes=preload("res://ambience/pass_sound.gd").new()
var buses:Array[StringName]=[]
var channels:Dictionary={}
var group:StringName
var engine_bus:StringName
var cover:AudioEffectLowPassFilter
var canopy:AudioEffectLowPassFilter
var ear:Vector3
var owner:=-1
var plane:=-1
var chapter:=-1
var time:=0.
var dt:=0.
var last:=-1.
var seat:=0.
var attenuation:=1.
var hot:=false
var cutting:=false
var active:=false
var spinning:=false
var spool:=0.
var next_up:=0.
var next_down:=0.
var flow:=0.
var wake:=0.
var lean:=0.
var phase:=0.
var fog:=false
var next_drop:=0.
var last_wet:=-1.
var mist:=0.
var seen_slip:Dictionary={}
var has_cast:=false
var last_slip:=-1.
var last_cast:=-1.
var pan:=0.
var shots:=[]
var sonic_count:=0
var rises:=0
var cuts:=0
var slips:=0
var echoes:=0
var splash:=0
var rng:=RandomNumberGenerator.new()

func _bus(a,to:StringName)->StringName:
	var id:=StringName("DuetAir%d_%d"%[a.get_instance_id(),buses.size()])
	AudioServer.add_bus()
	var index:=AudioServer.bus_count-1
	AudioServer.set_bus_name(index,id)
	AudioServer.set_bus_send(index,to)
	buses.append(id)
	return id

func _voice(a,key:String,clip,filter_hz:=0.,q:=.7,panorama:=false,dest:=&""):
	var p:AudioStreamPlayer=a.jet if key=="roar" else a.wind if key=="wind" else a.player()
	p.volume_db=-80.
	p.stream=clip
	var out:StringName=dest if dest else group
	var filter:AudioEffectFilter
	var stereo:AudioEffectPanner
	if filter_hz!=0. or panorama:
		out=_bus(a,out)
		var index:=AudioServer.get_bus_index(out)
		if filter_hz!=0.:
			filter=AudioEffectLowPassFilter.new() if filter_hz<0. else AudioEffectBandPassFilter.new()
			filter.cutoff_hz=absf(filter_hz)
			filter.resonance=q
			AudioServer.add_bus_effect(index,filter)
		if panorama:
			stereo=AudioEffectPanner.new()
			AudioServer.add_bus_effect(index,stereo)
	p.bus=out
	channels[key]={"player":p,"filter":filter,"stereo":stereo,"gain":0.,"start":0.}

func _open(a):
	rng.seed=11235
	group=_bus(a,&"Master")
	engine_bus=_bus(a,group)
	cover=AudioEffectLowPassFilter.new()
	cover.cutoff_hz=1200.
	cover.resonance=.63
	AudioServer.add_bus_effect(AudioServer.get_bus_index(engine_bus),cover)
	_voice(a,"roar",BANK.air,-287.,.96)
	_voice(a,"wind",BANK.air,1260.,.89)
	_voice(a,"motor",BANK.motor)
	_voice(a,"turbine",BANK.turbine)
	_voice(a,"left",null,0.,.7,true,engine_bus)
	_voice(a,"right",null,0.,.7,true,engine_bus)
	_voice(a,"rise",null,0.,.7,false,engine_bus)
	_voice(a,"cut",null,0.,.7,false,engine_bus)
	_voice(a,"sonic",BANK.sonic)
	var flow_bus:=_bus(a,group)
	canopy=AudioEffectLowPassFilter.new()
	canopy.cutoff_hz=3500.
	canopy.resonance=.63
	AudioServer.add_bus_effect(AudioServer.get_bus_index(flow_bus),canopy)
	_voice(a,"fuselage",BANK.air,-145.,.62,false,flow_bus)
	_voice(a,"port",BANK.air,1100.,.79,true,flow_bus)
	_voice(a,"starboard",BANK.air,1100.,.79,true,flow_bus)
	_voice(a,"foam",BANK.air,1900.,.64)
	_voice(a,"surf",BANK.air,-420.,.68)
	_voice(a,"mist_l",BANK.air,375.,.77,true)
	_voice(a,"mist_r",BANK.air,375.,.77,true)
	_voice(a,"spray",null,-4240.,.71,true)
	for i in 3:_voice(a,"drop%d"%i,null,0.,.7,false,channels.spray.player.bus)
	for i in 3:_voice(a,"slip%d"%i,null,-3380. if i==2 else 0.,.65,true)

func _stop(key:String):
	var slot:Dictionary=channels[key]
	slot.gain=0.
	if is_instance_valid(slot.player) and slot.player.playing:slot.player.stop()

func stop():
	if not active:return
	for id in channels:_stop(id)
	shots.clear()
	passes.stop()
	last_slip=-1.
	last_cast=-1.
	pan=0.
	active=false
	spinning=false
	fog=false
	flow=0.
	wake=0.
	lean=0.
	phase=0.
	mist=0.
	seat=0.
	last_wet=-1.
	owner=-1

func dispose():
	stop()
	passes.dispose()
	for key in channels:
		var p:AudioStreamPlayer=channels[key].player
		if not is_instance_valid(p):continue
		p.bus=&"Master"
		p.stream=null
		if key not in ["roar","wind"] and p.is_inside_tree():p.queue_free()
	channels.clear()
	for i in range(buses.size()-1,-1,-1):
		var index:=AudioServer.get_bus_index(buses[i])
		if index>0:AudioServer.remove_bus(index)
	buses.clear()
	cover=null
	canopy=null
	seen_slip={}

func _loop(key:String,gain:float,hz:float,rate:=1.,direction:=0.,tau:=.067,start:=0.):
	var slot:Dictionary=channels[key]
	var p:AudioStreamPlayer=slot.player
	slot.gain=lerpf(slot.gain,gain,1.-exp(-dt/tau))
	if slot.gain<.00004 and gain<.00004:
		if p.playing:p.stop()
		return
	var fresh:=not p.playing
	if slot.filter:
		slot.filter.cutoff_hz=lerpf(slot.filter.cutoff_hz,hz,1. if fresh else 1.-exp(-dt/.038))
	if slot.stereo:
		slot.stereo.pan=lerpf(slot.stereo.pan,direction,1. if fresh else 1.-exp(-dt/.045))
	p.pitch_scale=lerpf(p.pitch_scale,rate,1. if fresh else 1.-exp(-dt/.065))
	p.volume_db=linear_to_db(maxf(.00001,slot.gain))
	if fresh:p.play(start)

func _trigger(key:String,clip:AudioStreamWAV,gain:float,pitch:=1.,offset:=0.):
	var p:AudioStreamPlayer=channels[key].player
	if p.stream!=clip:p.stream=clip
	p.volume_db=linear_to_db(maxf(.00001,gain))
	p.pitch_scale=pitch
	p.play(offset)

func _engine(g,thrust:float,brake:float,boost:float,load_:float):
	var v:Array=SPEC.VOCALS[plane]
	if not spinning:
		for side in ["left","right"]:channels[side].player.stream=BANK.jet[plane]
		spool=thrust
		hot=thrust>.56 and brake<.24
		cutting=brake>.29
		next_up=time
		next_down=time
		spinning=true
	var burn:=thrust>(.32 if hot else .63) and brake<.24
	var cut:=brake>(.12 if cutting else .35)
	if burn and not hot and time>=next_up:
		_trigger("rise",BANK.attack[plane],1.-.24*seat)
		next_up=time+.74
		next_down=time+.12
		rises+=1
	elif not burn and (hot or cut and not cutting) and time>=next_down:
		_trigger("cut",BANK.release[plane],1.-.24*seat)
		next_down=time+.62
		cuts+=1
	hot=burn
	cutting=cut
	spool=lerpf(spool,thrust,1.-exp(-2.1*dt/v[5 if thrust>spool else 6]))
	var speed:=clampf(g.speed/g.control.BOOST[plane],0.,1.)
	var power:=.71*spool+.29*boost
	var target:float=(v[1]*1.57+435.+731.*power)*(1.-.62*seat)
	cover.cutoff_hz=lerpf(cover.cutoff_hz,target,1.-exp(-dt/.063))
	var gain:float=(.009+.008*speed+.024*power+.004*load_)*(1.-.43*brake)*(1.-.24*seat)
	for side in [-1.,1.]:
		var drift:float=side*.017+.009*sin(time*(1.47 if side>0 else 1.13))
		var direction:float=-.29*ear.dot(g.front)+side*v[3]*(1.-.61*seat)
		_loop("left" if side<0 else "right",gain,0.,.66+.37*speed+.31*power-.08*brake+drift,direction,.067,0. if side<0 else .67)

func _maneuver(g,bend:float,pull:float,roll:float,load_:float,pulse:float):
	var fast:=smoothstep(74.,386.,g.speed)
	var pressure:=smoothstep(35.,118.,g.speed)*(.66+.34*fast)
	var turn:=clampf(.74*bend+.47*absf(pull)+.56*absf(roll),0.,1.)
	var demand:=pressure*clampf(turn*(1.+.32*load_)+.29*load_,0.,1.)
	flow=lerpf(flow,demand,1.-exp(-dt*(17. if demand>flow else 8.)))
	wake=lerpf(wake,flow,1.-exp(-dt*(4.1 if flow>wake else 3.35)))
	if maxf(flow,wake)<.006:
		for key in ["port","starboard","fuselage"]:_stop(key)
		phase=0.
		lean=0.
		return
	var attack:=clampf((flow-wake)*2.54,0.,1.)
	var spill:=clampf((wake-flow)*3.5,0.,1.)
	var flutter:=clampf(.74*bend+.48*load_+.27*absf(pull),0.,1.)
	phase+=dt*(19.+11.*fast+17.*flutter)
	var beat:=sin(phase)+.54*sin(phase*1.63+.8)
	var span:=clampf(ear.dot(g.hero.basis.x),-1.,1.)
	var rear:=-ear.dot(g.front)
	lean=lerpf(lean,clampf(-.91*roll-.76*sin(g.bank)*bend,-1.,1.),1.-exp(-dt*(10. if turn>.06 else 2.4)))
	var bias:=lean*(1.-.75*spill)
	var width:float=(.63+.23*spill+.12*attack)*(1.-.34*seat)
	var air:float=(.116*flow+.062*attack+.103*spill)*(1.-.43*seat)
	var body:float=(.39*flow+.18*attack+.15*spill)*(1.+.27*seat)
	var center:float=(446.+970.*fast+833.*flow+880.*attack-249.*spill)*(1.-.36*seat)
	canopy.cutoff_hz=lerpf(canopy.cutoff_hz,(3920.+1760.*fast)*(1.-.68*seat),1.-exp(-dt/.062))
	var level:=1.-.26*pulse
	var rate:=.83+.28*fast+.16*flow-.19*spill
	_loop("fuselage",level*body*(.57+.49*flutter)*(1.+flutter*.174*beat),113.+146.*flow+117.*attack,rate,0.,.019,1.56)
	for side in [-1.,1.]:
		var gain:float=air*(1.+side*bias*.55)*(1.+flutter*.093*beat)
		var hz:float=center*(1.+side*(.082+.14*bias))
		var pos:=clampf(side*span*width+rear*(.31+.24*spill),-.97,.97)
		_loop("port" if side<0 else "starboard",gain*level,hz,rate+.074*side,pos,.019,1.56+side*1.23)

func _cloud(g,enabled:bool):
	if not enabled:
		if fog:
			for key in ["mist_l","mist_r","drop0","drop1","drop2"]:_stop(key)
		fog=false
		mist=0.
		return
	var glass=g.get_meta("sky_seat").weather if g.has_meta("sky_seat") else sensor
	glass.advance(g)
	var mass:=smoothstep(.13,.66,glass.density)
	var film:=clampf(glass.wet,0.,1.)
	var speed:=smoothstep(72.,388.,g.speed)
	var water:=.74*mass+.26*film
	if not fog:
		if water<.024:return
		next_drop=time
		fog=true
	if water>.009:last_wet=time
	if time-last_wet>.34:
		_cloud(g,false)
		return
	var right:=clampf(g.velocity.dot(ear)/maxf(1.,g.speed),-1.,1.)
	mist=lerpf(mist,seat,1.-exp(-dt/.083))
	for side in [-1.,1.]:
		var wave:=1.+.12*sin(time*4.07+side)+.085*sin(time*7.82-side)
		_loop("mist_l" if side<0 else "mist_r",mist*water*(.073+.071*speed)*wave,(267.+speed*233.+mass*98.)*(1.+.09*side),1.+side*.047,.67*side-.24*right,.117,1.56+side*1.23)
	channels.spray.stereo.pan=.74*right
	if water>=.024 and time>=next_drop:
		_trigger("drop%d"%(splash%3),BANK.drops[rng.randi_range(0,5)],mist*(.117+.17*speed)*(.81*mass+.19*film),.75+speed*.35+rng.randf()*.33)
		splash+=1
		next_drop=maxf(time,next_drop)+(.018+.075*pow(rng.randf(),1.6))/(.26+.55*mass+.28*speed)

func _slip(g,enabled:bool):
	var slip:Dictionary=g.rider.slip
	var age:float=slip.get("age",-1.)
	if not enabled:
		pan=0.
		if shots:
			shots.clear()
			for key in ["slip0","slip1","slip2"]:_stop(key)
		seen_slip=slip
		has_cast=not slip.get("ready",true)
		return
	if slip:
		var id:int=1+g.host.pilot
		if not is_same(slip,seen_slip) and age<=.10 and time-last_slip>=.19:
			var direction:Vector3=slip.dir if slip.has("dir") else g.duo.dash_dir
			pan=.88*clampf(direction.dot(ear),-1.,1.)
			var near:float=-.61*pan
			if slip.has("point") and slip.has("pos"):
				var delta:Vector3=slip.point-slip.pos
				near=.94*delta.dot(ear)/(delta.length()+.45)
			shots.append([time,0,0,.218,1.,near,0.,.061])
			shots.append([time+.064,1,id,.201,1.,.08*pan,pan,.104])
			shots.append([time+.137,2,id,.051,.91,-.68*pan,-.11*pan,.162])
			last_slip=time
			slips+=1
			has_cast=false
		if not slip.ready and not has_cast and age-slip.fired<.10 and time-last_cast>=.14:
			shots.append([time+.051,2,id,.088,.776,pan*.43,-pan*.92,.162])
			last_cast=time
			echoes+=1
		has_cast=not slip.ready
	seen_slip=slip
	for j in range(shots.size()-1,-1,-1):
		var note=shots[j]
		var t:float=time-note[0]
		if t<0.:continue
		if t>.67:
			shots.remove_at(j)
			continue
		var key:="slip%d"%note[1]
		if note.size()==8:
			for i in j:
				if shots[i][1]==note[1]:shots[i][0]=-100.
			_trigger(key,BANK.slip[note[2]],note[3],note[4],.034 if note[1]==2 else 0.)
			note.push_back(true)
		channels[key].stereo.pan=lerpf(note[5],note[6],clampf(t/note[7],0.,1.))

func update(a,g,step:float,pressure=null):
	if a.paused or a.observer.active or g.cut or g.down or g.host.volume<=0.:
		stop()
		return
	if not channels:_open(a)
	if owner!=g.get_instance_id() or chapter!=g.phase or last>g.time or plane!=g.host.plane:
		stop()
		owner=g.get_instance_id()
		chapter=g.phase
		plane=g.host.plane
		active=true
	last=g.time
	dt=clampf(step,0.,.125)
	time+=dt
	ear=g.cam.basis.x.normalized()
	var speaking:bool=g.host.radio_level>0 and (a.shout_time>0. or a.talk_time>0.)
	var caution:bool=not g.incoming.is_empty() or g.lock_warning!=null
	var level:float=(.69 if speaking else 1.)*(.56 if caution else 1.)
	attenuation=lerpf(attenuation,level,1.-exp(-dt/(.019 if level<attenuation else .155)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(group),linear_to_db(.74*attenuation))
	var regroup:bool=g.mission==0 and (g.phase_done or g.drill.waiting or g.bastion.regroup)
	var transfer:bool=g.detach>0. or g.return_t>0. or not g.duo.recall.is_empty()
	var flying:bool=not g.human and not transfer and not regroup
	var inside:bool=g.host.cockpit and not g.human and not transfer and not g.lock_cam and g.tracker.look<.025
	seat=lerpf(seat,float(inside),1.-exp(-8.*dt))
	var boost:=clampf(g.control.throttle,0.,1.) if not g.human else float(g.boost)
	var speed:=clampf(g.speed/548.,0.,1.)
	var load_:=clampf(g.control.high,0.,1.) if not g.human else 0.
	var thrust:float=pressure.thrust if pressure else boost
	var brake:float=pressure.brake if pressure else 0.
	var bend:float=pressure.bend if pressure else clampf(g.gforce,0.,1.)
	var roll:float=pressure.roll if pressure else clampf(g.roll_rate/3.32,-1.,1.)
	var pull:float=pressure.pull if pressure else clampf(g.pitch_rate*.66,-1.,1.)
	var drag:=maxf(0.,-pressure.surge) if pressure else 0.
	var pulse:float=pressure.pulse if pressure else 0.
	var air:float=(.25*bend+.16*drag)*(1.-.69*load_)+load_*(.86+.095*sin(time*27.)+.045*sin(time*13.))+pulse*.59
	var engine:=0. if g.human else 1.
	if g.duo.recall:engine=.28+.72*smoothstep(0.,g.duo.recall.duration,g.duo.recall.age)
	var shift:=1.-.32*clampf(g.duo.slow/.36,0.,1.)
	_loop("roar",engine*(.21+.16*speed+.128*boost+.117*air)*(1.-.14*seat),(145.+334.*speed+146.*boost+127.*load_)*shift*(1.-.37*seat),1.,0.,.11,.37)
	_loop("wind",(.048+speed*.08+boost*.069+air*.065)*(1.-.54*seat),(452.+speed*932.+air*1167.)*(1.-.3*seat),1.,0.,.067,2.27)
	_loop("motor",engine*(.025+.022*speed+.012*boost+.014*bend+.006*drag)*(1.+.4*seat),0.,(47.+48.*speed+22.*boost-4.*bend)*shift/74.,0.,.11)
	_loop("turbine",engine*(.008+.009*boost)*(1.-.31*seat),0.,(305.+248.*speed+118.*boost)*shift/438.,0.,.11)
	if flying:
		_engine(g,thrust,brake,boost,load_)
		_maneuver(g,bend,pull,roll,load_,pulse)
		if pressure and pressure.crossed:
			_trigger("sonic",BANK.sonic,1.-.58*seat)
			sonic_count+=1
	elif spinning:
		for key in ["left","right","rise","cut","port","starboard","fuselage"]:_stop(key)
		spinning=false
		flow=0.
		wake=0.
		lean=0.
		phase=0.
	var skim:float=g.wake.strength*(1.-.69*seat) if flying and g.wake.last>=0. else 0.
	_loop("foam",skim*(.112+.015*sin(9.*time)+.006*sin(23.*time)),1660.+speed*1220.,1.,0.,.11,.87)
	_loop("surf",skim*.37,360.+316.*speed,1.,0.,.12,1.34)
	_cloud(g,inside and flying and not g.tracking and not g.sky.lane.eye and g.sky.lane.cover<=.001)
	_slip(g,not regroup and not transfer and g.human)
	passes.update(self,a,g,not regroup and not (g.mission==1 and (g.phase_done or "ridge" in g and g.ridge.complete)))
