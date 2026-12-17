extends RefCounted
## Read-only flight cues shared by the lens, flight sound, instruments and vapour.
## Sample after each physics substep so crossing the threshold is frame independent.
const Lever=preload("res://air/control.gd")
var mach:=0.
var surge:=0.
var bend:=0.
var thrust:=0.
var brake:=0.
var pull:=0.
var roll:=0.
var pulse:=0.
var age:=2.
var cooldown:=0.
var afterburner:=false
var armed:=false
var crossed:=false
var _prior:=-1.
var _stage:=-1
var _speed:=-1.
var _path:=Vector3.ZERO
var _amount:=0.
var drift:=0.

static func sonic(y:float)->float:
	return 340.-.0038*clampf(y,0.,8000.)

func reset():
	_speed=-1.
	_prior=-1.
	_stage=-1
	_path=Vector3.ZERO
	armed=false
	afterburner=false
	crossed=false
	age=2.
	pulse=0.
	surge=0.
	bend=0.
	brake=0.
	thrust=0.
	pull=0.
	roll=0.
	_amount=0.
	drift=0.

func sample(g,dt:float,gas:float,slow:float):
	mach=g.speed/sonic(g.pos.y)
	if _stage!=g.phase:
		reset()
		_stage=g.phase
	var speed:float=maxf(1.,g.speed)
	var cruise:float=g.duo.CRUISE[g.host.plane]
	var turn:float=g.duo.TURN[g.host.plane]
	if dt>0.:
		if _speed>=0.:
			var change:float=(speed-_speed)/dt
			var curve:float=(_path-g.velocity/speed).length()*speed/(dt*cruise)
			surge=lerpf(surge,clampf(change/(1.18*cruise),-1.,1.),1.-exp(-7.2*dt))
			bend=lerpf(bend,smoothstep(.19,1.58,curve),1.-exp(-dt*(9. if curve>.5 else 5.6)))
		_path=g.velocity.normalized()
		_speed=speed
	var tight:=Lever.high_g(gas,slow)
	afterburner=Lever.boost_gate(gas,slow)
	var forward:=0. if tight else 1. if afterburner else clampf(gas-slow,0.,1.)
	var reverse:=0. if tight else clampf(slow-gas,0.,1.)
	thrust=lerpf(thrust,forward,1.-exp(-dt*(13. if forward>thrust else 7.)))
	brake=lerpf(brake,reverse,1.-exp(-13.*dt))
	var pitch:float=g.pitch_rate/(turn*1.24)
	if not g.expert:pitch+=absf(g.bank)*.43
	var twist:float=g.roll_rate/3.32 if g.expert else -g.yaw_rate/turn
	pull=lerpf(pull,clampf(pitch,-1.,1.),1.-exp(-11.*dt))
	roll=lerpf(roll,clampf(twist,-1.,1.),1.-exp(-13.*dt))
	cooldown=maxf(0.,cooldown-dt)
	if mach<.9:armed=true
	if _prior>=0. and armed and _prior<1. and mach>=1.:
		armed=false
		if cooldown<=0.:
			age=0.
			cooldown=2.15
			crossed=true
	_prior=mach
	age=minf(2.,age+dt)
	pulse=smoothstep(0.,.105,age)*(1.-smoothstep(.145,.72,age))

func vapour(dt:float,speed:float,high:float,humidity:float)->float:
	var flow:=smoothstep(75.,294.,speed)
	var turning:=smoothstep(.085,.95,absf(pull))
	var load_:=clampf(high*(.24+.75*turning)+turning*.44+absf(roll)*.21,0.,1.)
	var lift:=clampf(load_*(.88+.25*flow+.22*humidity)+.16*humidity+.26*pulse,0.,1.)
	_amount=lerpf(_amount,lift,1.-exp(-dt*(16. if lift>_amount else 6.4)))
	if _amount>.028:drift+=dt*(5.6+flow*3.8)
	return _amount
