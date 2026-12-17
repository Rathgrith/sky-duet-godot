extends "res://hud/ink.gd"
## Flight, trials and finale use one pair of scrolling scales.
var _flight:=0
var _speed:=0.
var _sample_at:=0.
var _accel:=0.

func tape(g,side:float) -> void:
	var dt:float=g.time-_sample_at
	if _flight!=g.get_instance_id() or dt<0. or dt>.26:
		_flight=g.get_instance_id()
		_accel=0.
	elif dt>.001: _accel=lerpf(_accel,(g.speed-_speed)*3.6/dt,1.-exp(-8.*dt))
	_speed=g.speed
	_sample_at=g.time
	var altitude:=side>0.
	var amount:float=g.pos.y if altitude else g.speed*3.6
	var x:=1452. if altitude else 148.
	var ink:=MINT if altitude or g.control.throttle<.4 else AMBER
	var rate:float=g.velocity.y if altitude else _accel
	var trend:=clampf(-rate*.68,-87.,87.)
	place(Vector2(x,436.5),0.,SCALE)
	# Keep the strip on the inner edge and leave the world visible through the rest.
	for k in range(-9,10):
		var opacity:=.44*(1.-smoothstep(.45,1.,absf(k)/9.5))
		h.box(-9. if altitude else -2.,9.65*k-4.83,11.,9.66,Color(Color("031329"),opacity))
	for i in range(-6,7):
		var tick:=floori(amount*.02)+i
		var y:float=(amount*.02-tick)*17.
		if tick<0 or absf(y)<15.: continue
		var color:=Color(MINT,.91*(1.-smoothstep(60.,90.,absf(y)))*smoothstep(15.,22.,absf(y)))
		var major:=tick%2==0
		h.bar(Vector2(0,y),Vector2(-side*(10. if major else 5.),y),color,1.52 if major else 1.06)
		if major: word(-side*21.,y,str(tick*50),13,color,2 if altitude else 0)
	if absf(trend)>5.:
		var tint:=AMBER if trend>0. else ICE
		var dir:=signf(trend)
		line([Vector2(-side*13.,0.),Vector2(-side*13.,trend)],tint,2.3,true)
		path([Vector2(-side*13.,trend+dir*3.),Vector2(-side*9.,trend-dir*5.),Vector2(-side*17.,trend-dir*5.)],tint,INK)
	path([Vector2(-side*7,0),Vector2(side*4,-15),Vector2(side*82,-15),Vector2(side*82,15),Vector2(side*4,15)],Color("031821d9"),ink,1.35)
	h.bar(Vector2(side*80,-13),Vector2(side*80,13),ink,2.)
	word(side*41,0,str(roundi(amount)),24,ink,1)
	word(side*43,-28,"ALT        m" if altitude else "SPD   km/h",15,ink,1)
	if not g.duo.recall:
		if altitude and g.expert and not g.lock_cam:_attitude(g,rate)
		elif not altitude:_engine(g)
	place()

func _attitude(g,rate:float):
	var pitch:=roundi(rad_to_deg(asin(clampf(g.front.y,-1.,1.))))
	var angle:=roundi(absf(rad_to_deg(g.bank)))
	# Godot's roll sign is reversed relative to the recorded flight basis.
	var side:="" if angle==0 or angle==180 else "R" if g.bank>0. else "L"
	h.box(0,22,84,63,Color("04182ba6"))
	word(42,33,"PITCH  "+("+" if pitch>0 else "")+str(pitch)+"°",14,MINT,1)
	word(42,53,"ROLL  "+side+str(angle)+"°",13,AMBER if angle>90 else MINT,1)
	var level:=absf(rate)<.3
	var tint:=DIM if level else AMBER if rate<0 else ICE
	var dy:=0. if level else -4. if rate>0. else 4.
	var label:="0" if level else "%.1f"%absf(rate) if absf(rate)<9.95 else str(roundi(absf(rate)))
	line([Vector2(9,73.-dy*.5),Vector2(14,73.+dy*.5),Vector2(19,73.-dy*.5)],tint,2.,true)
	word(49,73,label+" m/s",13,tint,1)

func _engine(g):
	var sonic:float=g.airload.sonic(g.pos.y)
	var mach:float=g.speed/sonic
	var y:float=(g.speed-sonic)*1.224
	var fast:=mach>=1.
	if absf(y)<85.:path([Vector2(-1,y),Vector2(6,y-5),Vector2(6,y+5)],ICE if fast else AMBER,INK)
	h.box(-82,20,80,27,Color("073340e8") if fast else Color("04182bb8"))
	word(-71,31,"M",13,ICE if fast else DIM,1)
	word(-33,31,"0.99" if not fast and mach>.99 else "%.2f"%mach,17,ICE if fast else PAPER,1)
	h.box(-79,42,74,2,Color("b6d3e552"))
	h.box(-79,42,74*clampf(mach/1.4,.0,1.),2,ICE if fast else PAPER)
	h.box(-27,40,2,6,AMBER)
	if g.speed<119. and g.expert:word(-42,62,"低速 · 加力",14,Color("ffb373"),1)
	elif g.control.high>.2:word(-42,62,"HIGH G",15,AMBER,1)
	elif g.airload.afterburner:word(-42,62,"加力",15,ICE,1)
	elif g.airload.brake>.16:word(-42,62,"减速",15,CYAN,1)
