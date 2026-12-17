extends RefCounted
## Local offsets in metres, applied after the flight controls and tracking rig.
## Follow the lateral motion and let the wake settle after the dash ends.
var x:=0.
var pan:=0.
var y:=0.
var z:=0.
var lens:=0.
var wind:=0.
var wake:=0.
var burst:=0.
var skim:=0.

func advance(g,dt:float,look:float,tracked:bool,aspect:float):
	var flying:bool=g.human and not g.down and not g.cut
	var framed:bool=flying and look<.03 and not tracked and g.detach<=0. and g.return_t<=0.
	var live:bool=framed and g.host.hud_shake
	var dir:float=-1. if g.host.pilot else 1.
	var duel:=0.
	if framed and g.target and g.target.alive and g.mission!=2:
		var delta:Vector3=g.aim(g.target)-g.pos
		duel=(1.-smoothstep(680.,1780.,delta.length()))*smoothstep(.18,.76,delta.normalized().dot(g.front))
	var slip:Dictionary=g.rider.slip
	var blast:=sin(PI*clampf(slip.age/.58,0.,1.)) if live and slip else 0.
	var release:=1.-smoothstep(0.,.29,slip.age-slip.fired) if live and slip and not slip.ready else 0.
	var cover:=1.-smoothstep(0.,.34,g.flash)
	var turn:=clampf((g.velocity.x*cos(g.rider.yaw)+g.velocity.z*sin(g.rider.yaw))/210.,-1.,1.) if live else 0.
	var rush:=smoothstep(118.,318.,g.speed) if live else 0.
	wind=lerpf(wind,rush,1.-exp(-dt*(23. if rush>wind else 10.)))
	wake=lerpf(wake,rush,1.-exp(-5.3*dt))
	var after:=wake-wind
	var side:float=(dir*duel*(.85 if g.host.hud_shake else .41)-.65*turn-.27*slip.get("side",0.)*blast)*cover
	var age:float=5.2-g.double
	var fan:=smoothstep(.03,.69,age)*(1.-smoothstep(1.08,2.12,age))*cover if live and g.double>0. else 0.
	var tall:=(1.-smoothstep(.44,.91,aspect))*smoothstep(0.,.29,age)*smoothstep(.07,.56,g.double) if live else 0.
	var depth:=tall*(.78+.55*fan)+.57*fan-.57*duel*cover+1.04*wind+.43*after-.43*blast+.39*release
	var rise:=.09*fan-.138*duel*cover+.205*wind+.086*release
	var zoom:=1.64*fan+4.9*wind+2.64*after-1.62*blast+1.18*release
	var rate:=10.6 if framed else 18.
	var ease:=1.-exp(-rate*dt)
	x=lerpf(x,side,ease)
	pan=lerpf(pan,-side*.029,ease)
	y=lerpf(y,rise if framed else 0.,ease)
	z=lerpf(z,depth if framed else 0.,ease)
	lens=lerpf(lens,zoom if framed else 0.,1.-exp(-(rate+2.)*dt))
	var pass_power:=0.
	var h:float=g.pos.y-g.sky.water_level
	if not g.human and not g.down and not g.duo.recall and h>0. and h<36. and g.sky.height_at(g.pos.x,g.pos.z)<=g.sky.water_level+.05:
		var speed:=Vector2(g.velocity.x,g.velocity.z).length()
		pass_power=smoothstep(65.,188.,speed)*(1.-smoothstep(2.,36.,h))*(.75+.25*smoothstep(175.,395.,speed))
	skim=lerpf(skim,pass_power,1.-exp(-5.1*dt))
	var impulse:=0.
	if not g.human and not tracked and g.host.hud_shake and g.overdrive>0.:
		impulse=g.duo.burst_power(g)
	burst=lerpf(burst,impulse,1.-exp(-9.2*dt))

func pickup(r:Dictionary,elapsed:float,aspect:float,s:Dictionary,motion:bool):
	var t:float=elapsed-r.turn
	var join:float=r.duration-r.turn
	var opened:=smoothstep(-.403,-.035,t)
	var show:=opened*(1.-smoothstep(-.02,join+.14,t))
	var narrow:=maxf(0.,35./maxf(.33,aspect)-26.)
	var extra:=narrow*opened*opened*(1.-smoothstep(join,join+.51,t))
	if show<=0. and extra<=0.: return
	var margin:=absf(r.bank)*18.
	var depth:float=r.pickup[0].distance_to(r.pickup[3])+36.+margin
	var reach:float=s.dist*pow(depth/s.dist,opened) if t<-.02 else lerpf(s.dist,depth,show)
	var sweep:float=r.lead*4.*opened*(1.-opened) if motion else 0.
	var drop:float=-atan(17./(37.+margin+narrow))+.134
	var shoulder:float=r.side*9.2*(reach/depth if t<-.02 else 1.)
	s.dist=reach+extra
	s.height=lerpf(s.height,7.,show)
	s.x=lerpf(s.x,shoulder,show)
	s.tilt=lerpf(s.tilt,drop,show)-.177*sweep
	s.yaw=lerpf(s.yaw,0.,show)+r.side*.68*sweep
