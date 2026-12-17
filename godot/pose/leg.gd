extends RefCounted
## Shin and ankle inertia are independent, preserving movement through
## reversals. The leading knee folds first, then the boot catches up.
const Hinge=preload("res://pose/hinge.gd")
var thigh=Hinge.new()
var shin=Hinge.new()
var spread=Hinge.new()
var ankle=Hinge.new()
var crossing=Hinge.new()
var pendulum=Hinge.new()
var diagonal=Hinge.new()
var side:float
var key:String

func _init(s:float):
	side=s
	key="right" if s>0. else "left"

func apply(u,m,t:float,h:float,reset:bool,flight:float,fold:float,flinch:float,release:float,returning:bool):
	var r:=side>0.
	var x:float=m.flow.x
	var y:float=m.flow.y
	var z:float=m.flow.z
	var bank:float=m.gesture.bank
	var load_:float=m.gesture.load
	var turn:float=m.gesture.turn.x
	var force:=clampf(.9*x-.4*bank+.26*turn,-1.,1.)
	var lead:=force*side
	var inside:=maxf(0.,lead)
	var outside:=maxf(0.,-lead)
	var run:float=m.dash
	var back:=maxf(0.,z)
	var drive:=maxf(0.,-z)
	var hover:=1.-smoothstep(.04,.77,m.speed)
	var flare:=clampf(load_,0,1)
	var sweep:=clampf(-load_,0,1)
	var dive:=maxf(0.,-y)
	var rise:=maxf(0.,y)
	if u.index==1 and flight:
		var wave:=2.66*t+.27*sin(1.35*t)+side*.55
		var tuck:=.146*run+.082*fold+.054*rise+.064*flinch
		var hip:float=thigh.to((1.34 if r else 1.244)+tuck-.057*dive-.045*load_,h,reset,13,10)
		var curl:float=shin.to((.064 if r else .46)-.134*force+.095*release-.124*flare+.124*run,h,reset,9,9)
		var swing:float=spread.to(.064+.32*drive-.18*back+.23*run-.15*load_+.071*turn,h,reset,9 if r else 8.3,8.8)
		var angle:float=ankle.to((.35 if r else .205)+.125*drive+.09*run-.088*flare,h,reset,9,8)
		var pitch:=hip+.028*sin(wave)
		var hang:=clampf(curl+.076*sin(wave-.81)+.035*thigh.v,-.24,.50)
		m.rotate(u,key+"UpperLeg",pitch,-.024*side,-(swing-.11*side+.068*sin(wave-.65)),EULER_ORDER_ZXY)
		m.rotate(u,key+"LowerLeg",-(pitch+hang),0,0)
		m.rotate(u,key+"Foot",angle+.08*sin(wave-1.24),side*.08,-side*.045)
		return
	var lead_knee:=inside*(.24+.13*run)+.22*flare
	var draw:=drive*(.23+.16*run)+.24*sweep+.17*outside+.11*rise
	var step:=lead_knee-draw+.39*back+.1*dive
	var gather:=.23*fold+.27*flinch
	var flex:=.37*drive+.18*back+.48*inside-.072*outside+.14*rise-.14*dive+.23*run+.18*flare+.65*gather
	var hip:=(.108 if r else -.167)+step+.064*lead+gather+(.03 if r else -.112)*drive
	var knee_target:=(.36 if r else .72)+flex+.24*outside*drive+(-.12 if r else .25)*release
	var yaw:=.065+.077*outside+.074*inside+.105*dive+.06*flare
	var pitch:float=thigh.to(hip,h,reset,14 if r else 12,12)
	var bend:float=shin.to(knee_target,h,reset,9.7 if r else 10.5,11.2)
	var fan:float=spread.to(yaw,h,reset,11,10)
	var point:float=ankle.to(.485+.23*drive+.14*rise-.22*flare-.14*back+.12*outside,h,reset,8.8,9)
	var phase:=t*1.78+side*1.41+.36*sin(.94*t+side)
	var length:=.087+hover*.118
	var sway:=length*sin(phase)
	var trail:=length*sin(phase-.94)
	var kick:=clampf(shin.v*.028,-.114,.114)
	var follow:=clampf(thigh.v*.025,-.093,.093)
	var lateral:float=pendulum.to(.128*force-.076*m.bank,h,reset,19,13)
	var glide_in:=smoothstep(.22,.64,drive)
	var braking:=Vector2(x-m.follow.x,y-m.follow.y).length()
	var impulse:=maxf(1.57*braking,.57*maxf(0.,load_))
	var brace:=smoothstep(.68,.98,fold) if m.detaching else maxf(impulse,fold)
	var calm:=1.-smoothstep(.35,.72,maxf(brace,maxf(run,flinch)))
	var target:=0. if returning else calm
	var cross:=flight*clampf(crossing.to(target,h,reset,10 if returning else 8 if calm>.5 else 17,5 if returning or calm>.5 else 7),0.,1.)
	var heel:=0. if r else .145*4*cross*(1.-cross)
	var float_phase:=t*1.89+side*.46
	var trail_speed:=lerpf(drive,maxf(0.,-m.follow.z),.63)
	var slant:float=diagonal.to(glide_in*clampf(Vector2(x,y).length()*1.42,0.,1.),h,reset,17,11)
	var sweep_back:=lerpf(back,maxf(0.,m.follow.z),.65)
	var drift:=(1.-glide_in)*Vector2(x,y).length()
	var stagger:=.049+.033*trail_speed+.039*slant+.036*drift+.024*sweep_back
	var glide:=(.077 if r else -.059)+side*stagger-.214*trail_speed+.048*sin(float_phase) \
		-.086*slant+.067*y*glide_in+.234*sweep_back+.093*y*(1.-glide_in)-.079*drift
	var rest:=hover*cross
	var breath:=1.58*t+.24*sin(.84*t)
	var gather_heel:=0. if r else rest*(.074+.051*sin(breath))
	var folded:=(.184 if r else .435)+.156*trail_speed+.063*sin(float_phase-.65)+gather_heel \
		+side*stagger*1.04+(.024 if r else .113)*slant
	var crossed:=-(.084+.025*trail_speed+.019*drift)+side*.007
	var tuck:float=m.gesture.bank_in*(1. if m.gesture.slip_side==side else -.24)
	m.rotate(u,key+"UpperLeg",flight*(lerpf(pitch+sway+.076*release*side,glide,cross)+.21*tuck),
		-side*lerpf(.07+flight*(.06+.13*inside+.08*trail),.24,cross),
		side*lerpf(.087+flight*(fan+.04*sin(phase-.55)),crossed,cross)+lateral,EULER_ORDER_XYZ)
	m.rotate(u,key+"LowerLeg",-flight*clampf(lerpf(bend-.67*trail-follow,folded,cross)+heel+.34*tuck,.105,2.04),0,-side*.124*cross)
	var soften:=rest*(.223+.065*sin(breath-.82) if r else .031+.044*sin(breath-1.12))
	var hang:=cross*(.101*drift+.113*sweep_back+.13*rise*(1.-glide_in)) if r else 0.
	var toes:=point+(.72-.35*rest)*length*sin(phase-1.48)-kick+.102*cross-.51*heel-soften-hang
	m.rotate(u,key+"Foot",flight*toes,-side*flight*(.086+.084*inside+.063*cos(phase-.83)-.243*cross),-side*flight*(.042+.067*outside))
