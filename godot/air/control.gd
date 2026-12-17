extends RefCounted
## Motion in native game units. Integrate the area under the stick filter, so
## tapping and releasing between two rendered frames produces the same arc.
const M=preload("res://air/motion.gd")
const BOOST=[378.,350.,436.,365.]
const ROLL=[.8,1.,1.22]
var response:=Vector2.ZERO
var rates:=Vector3.ZERO
var drive:=0.
var high:=0.
var throttle:=0.
var heading:=0.
var pitch:=0.
var bank:=0.
var manual:=0.
var expert:=true
var right:=Vector3.RIGHT

func reset(g):
	rates=Vector3.ZERO
	response=Vector2.ZERO
	drive=0.
	high=0.
	manual=0.
	g.turn_share=0.
	g.trim=0.
	g.drift=Vector3.ZERO
	expert=g.expert
	heading=M.bearing(g.front)

func integrate(i:int,target:float,gain:float,dt:float)->float:
	var old:=rates[i]
	rates[i]=lerpf(old,target,1.-exp(-gain*dt))
	return target*dt+(old-rates[i])/gain

func step(i:int,target:float,gain:float,release:float,reverse:float,dt:float)->float:
	var old:=rates[i]
	if old*target<0:
		var stop:=log(1.-old/target)/reverse
		if stop>=dt: return integrate(i,target,reverse,dt)
		var angle:=integrate(i,target,reverse,stop)
		rates[i]=0.
		return angle+integrate(i,target,gain,dt-stop)
	return integrate(i,target,release if absf(target)<absf(old) else gain,dt)

func roll_step(target:float,gain:float,dt:float)->float:
	var old:=rates.z
	var angle:=0.
	if target==0. or old*target>=0. and absf(target)<absf(old):
		angle=integrate(2,target,84.,dt)
		drive=rates.z
		return angle
	if old*target<0.:
		var stop:=log(1.-old/target)/67.
		angle=integrate(2,target,67.,minf(stop,dt))
		if dt<=stop:
			drive=rates.z
			return angle
		drive=0.
		rates.z=0.
		dt-=stop
	var prev:=target if absf(drive)>absf(target) else drive
	var decay:=exp(-gain*dt)
	var command:=(prev-target)*decay
	var speed:=target+(rates.z-target)*decay+gain*dt*command
	drive=target+command
	angle+=target*dt+(prev-drive+rates.z-speed)/gain
	rates.z=speed
	return angle

func read(g,pose:Basis):
	var rot:=pose.orthonormalized()
	g.hero.basis=rot
	g.front=-rot.z
	g.up=rot.y
	if Vector2(rot.z.x,rot.z.z).length()>1e-7: heading=M.bearing(g.front)
	pitch=atan2(-rot.z.y,Vector2(rot.z.x,rot.z.z).length())
	right=Vector3(cos(heading),0,sin(heading))
	bank=atan2(-rot.y.dot(right),rot.x.dot(right))
	g.bank=-bank

func settle(g,dt:float,stick:Vector3,level:bool,support:float):
	if level:
		g.turn_share=0.
		g.trim=0.
		return
	var steer:=smoothstep(.01,.22,maxf(absf(stick.x),absf(stick.y)))
	var roll:=maxf(smoothstep(.01,.22,absf(stick.z)),smoothstep(.08,.72,absf(rates.z)))
	var quiet:=(1.-steer)*(1.-roll)
	g.trim=lerpf(g.trim,quiet,1.-exp(-dt*(1.75 if quiet>g.trim else 8.)))
	var tilt:=-sin(bank)
	var horizontal:=smoothstep(.08,.48,cos(pitch))
	var target:=quiet*smoothstep(.025,.23,absf(tilt))*horizontal
	var prev:float=g.turn_share
	var rate:=1.75 if target>prev else lerpf(4.,24.,steer)
	g.turn_share=lerpf(prev,target,1.-exp(-dt*rate))
	var duration:float=target*dt+(prev-g.turn_share)/rate
	var arc:float=duration*horizontal*tilt*20.*support/maxf(g.speed,1.)
	if absf(arc)>1e-12: read(g,g.hero.basis.rotated(Vector3.UP,-arc))

func lift(g,dt:float,level:bool,support:float):
	var normal:Vector3=Vector3.UP-g.front*g.front.y
	var force:Vector3=g.up*normal.length()*support-normal
	force-=right*force.dot(right)*g.turn_share
	var trim:=pow(maxf(0,g.up.y),4)*(1.-smoothstep(.1,1.8,absf(rates.z)))
	var settled:float=g.trim*(1.-smoothstep(0.,.72,g.up.y))*(.14+.12*maxf(0,-g.up.y))
	var damping:=.36+settled+(6.0 if level else 2.7*trim)*support*support
	var blend:=1.-exp(-damping*dt)
	g.drift=g.drift*(1.-blend)+force*(20.*blend/damping)
	g.drift-=right*g.drift.dot(right)*(1.-exp(-2.5*g.turn_share*dt))
	g.drift=(g.drift-g.front*g.drift.dot(g.front)).limit_length(g.speed*.48)

func stick_axis(v:float)->float:
	return v*(.78+.22*v*v)

func loaded(ratio:float)->float:
	var energy:=smoothstep(.45,.88,ratio)
	return (.85+.15*energy)*(1.+high*(.32+.22*energy))

func precision(g,dt:float,axes:Vector3,level:bool,ratio:float,turn:float,fast:float):
	var q:Basis=g.hero.basis
	response=Vector2.ZERO
	if level:
		rates=Vector3.ZERO
		drive=0.
		read(g,q)
		var blend:=1.-exp(-4.2*dt)
		q=q*Basis(Vector3.FORWARD,clampf(bank*blend,-4.*dt,4.*dt))
		q=q.rotated(right,clampf(-pitch*blend,-2.*dt,2.*dt))
	else:
		var agility:=smoothstep(1,1.66,turn)
		var authority:=turn*(1.-.34*fast)*loaded(ratio)
		var gain:=6.1+1.55*agility+3.85*high
		var roll:=axes.z*(.52+.48*axes.z*axes.z)
		var cap:float=(2.+.85*turn)*(1.-.15*fast)*ROLL[g.host.roll_preset]
		var angle:=Vector3(
			step(0,stick_axis(axes.x)*authority,gain,15.4+5.2*high,gain+1.24,dt),
			step(1,-stick_axis(axes.y)*authority*.34,gain+1.62,17.9,gain+2.64,dt),
			roll_step(-roll*cap,(33.+4.3*agility)*(1.-.18*fast-.09*high),dt))
		response=Vector2(-rates.z/cap,rates.x/authority).limit_length()
		if angle.length()>1e-12: q=q*Basis(angle.normalized(),angle.length())
	read(g,q)
	var projected:float=g.front.y+.18*(g.up.y*rates.x-g.hero.basis.x.y*rates.y)
	var closing:=maxf(g.velocity.y,projected*g.speed)
	var near:=(1.-smoothstep(0.,90.+.9*g.speed,7140.-g.pos.y))*smoothstep(0.,.25*g.speed,closing)
	if near>0. and pitch>-.22:
		var correction:=minf(4.2*near*dt,(.22+pitch)*(1.-exp(-16.*near*dt)))
		read(g,g.hero.basis.rotated(right,-correction))
	var support:=smoothstep(.45,.8,ratio)
	settle(g,dt,axes,level,support)
	lift(g,dt,level,support)

# The assisted sightline points at gun mounts just above the hill. Follow
# the steepest upcoming terrain tangent when the velocity vector (including
# sink in a slow bank) would take the aircraft below it. Only command a
# pitch rate. Motion.advance and the ordinary swept collision still decide
# whether the jet has enough room to recover.
func _ridge_pitch(g,yaw_rate:float)->float:
	var v:Vector3=g.velocity
	var planar_speed:=maxf(1.,Vector2(v.x,v.z).length())
	var path:=atan2(v.y,planar_speed)
	var bearing:=M.bearing(v)
	var slope:=-PI*.5
	for t:float in [.18,.41,.69,1.,1.35,1.73,2.12,2.53,2.95,3.36]:
		var run:=planar_speed*t
		var bend:=yaw_rate*minf(.5*t,.54)
		var probe:Vector3=g.pos+M.direction(bearing+bend)*run
		var margin:=minf(45.,8.+run*.24)
		var top:float=g.clearance._height(g,probe)
		# Bridges and towers have collision meshes above the height map.
		if top<2460. and g.pos.y<2600.:
			var from:=Vector3(probe.x,2600.,probe.z)
			var to:=Vector3(probe.x,top,probe.z)
			var hit:float=g.scenery_fraction(from,to)
			if is_finite(hit):top=lerpf(from.y,to.y,hit)
		slope=maxf(slope,atan2(top+margin-g.pos.y,run))
	return (slope-path)*3.91

func assisted(g,dt:float,axes:Vector3,thrust:float,burn:bool,cruise:float,turn:float,ratio:float,level:bool) -> Vector2:
	read(g,g.hero.basis)
	var steer:=clampf(axes.z+axes.y,-1,1)
	var moving:=absf(steer)+absf(axes.x)>.04
	manual=.75 if moving or level else maxf(0.,manual-dt)
	var escort:bool=not g.target and g.recon!=null and g.recon.alive and g.escort_left>0.
	var contact=g.recon if escort else g.target
	var route=g.solstice.route if g.mission==4 and g.solstice else g.ferry.operations.route if g.mission==3 and g.ferry else null
	if g.mission==1 and g.ridge and g.ridge.lark.exercise and g.ridge.lark.loose and not g.ridge.lark.done:
		route={"pos":g.ridge.lark.point}
	if g.mission==0 and g.air.vault and g.air.vault.route:route=g.air.vault.route
	if g.mission==1 and g.ridge and g.ridge.express.route:route=g.ridge.express.route
	var salvage:bool=route!=null and not route.is_empty()
	var following:bool=(salvage or contact!=null and contact.alive) and manual<=0.
	var point:Vector3=(route.pos if salvage else g.aim(contact)) if following else g.pos
	var distance:float=g.pos.distance_to(point)
	var limit:=turn*(1.04-throttle*.32+(.22 if thrust<0. else 0.))*(1.+.45*high)
	var ys:=0.
	var ps:=0.
	if following:
		rates=Vector3.ZERO
		var d:Vector3=point-g.pos if salvage else point-g.pos+contact.vel*minf(.57,distance/2850.)
		ys=clampf(wrapf(M.bearing(d)-heading,-PI,PI)*3.86,-limit,limit)
		ps=clampf((asin(clampf(d.normalized().y,-1.,1.))-pitch)*3.91,-limit*.74,limit*.74)
		if g.mission==1 and not salvage and axes.is_zero_approx():
			# Fly clear after crossing a gun. Turning back immediately at
			# low speed traps the sight in a tight orbit above the target.
			if not contact.air and distance<330. and d.y<0. and g.front.dot(d)<0.:
				ys=.0
			ps=maxf(ps,minf(limit*.74,_ridge_pitch(g,ys)))
	elif dt>0.:
		var cap:=limit*loaded(ratio)/(1.+.54*high)
		var gain:=7.66+1.55*smoothstep(1,1.66,turn)+3.85*high
		ps=step(0,stick_axis(axes.x)*cap*.78,gain,16.2,gain+1.7,dt)/dt
		ys=step(1,stick_axis(steer)*cap,gain,16.2,gain+1.7,dt)/dt
		response=Vector2(ys/cap,ps/(.78*cap)).limit_length()
		if not moving: ps-=pitch*(4.2 if level else .43)
	if dt>0. and g.pos.y>6640:
		ps-=smoothstep(6640,7120,g.pos.y)*minf(1.46,maxf(0,pitch+ps*dt)*(1.-exp(-5.5*dt))/dt)
	var arc:=clampf(ys/limit,-1,1)
	var lean:=lerpf(bank,-1.22*arc,1.-exp(-3.9*dt))
	read(g,M.attitude(heading+ys*dt,clampf(pitch+ps*dt,-1.21,1.21),lean))
	var demand:float=BOOST[g.host.plane] if burn else cruise*1.41 if thrust>0 else 82. if thrust<0 else cruise
	if not burn and thrust==0. and following:
		var flying:bool=g.mission==0 and g.phase<3
		var pace:=smoothstep(490 if flying else 615,1470 if flying else 1640,distance)
		demand=lerpf(117. if flying else 84.,cruise,pace)*(1.-.17*absf(arc))
		if escort: demand=lerpf(82,cruise,smoothstep(290,1070,distance))
		if distance>3350: demand=cruise*1.37
	return Vector2(demand,Vector2(arc,.8*axes.x).length()*(1.+.45*high))

# Use the raw trigger travel for both presets. A partial press is
# analogue thrust. Squeezing both overrides the boost detent.
static func high_g(gas:float,slow:float)->bool:
	return gas>.25 and slow>.25

static func boost_gate(gas:float,slow:float)->bool:
	return gas>.68 and slow<.25

func update(g,dt:float,axes:Vector3,accel:float,brake:float,level:bool):
	if expert!=g.expert: reset(g)
	var plane:int=g.host.plane
	var cruise:float=g.duo.CRUISE[plane]
	var boost:float=BOOST[plane]
	var turn:float=g.duo.TURN[plane]
	var ratio:float=g.speed/cruise
	var tight:=high_g(accel,brake)
	var burn:=boost_gate(accel,brake)
	var thrust:=accel-brake
	if not burn: g.overdrive=0.
	g.boost=burn
	var fast:=smoothstep(cruise,boost,g.speed)
	var demand:=boost if burn else cruise+thrust*(cruise-82 if thrust<0 else cruise*.41)
	var load_:=0.
	var grip:=10.
	if expert:
		high=lerpf(high,1. if tight and not level else 0.,1.-exp(-8.*dt))
		throttle=lerpf(throttle,1. if burn else fast,1.-exp(-4.6*dt))
		precision(g,dt,axes,level,ratio,turn,fast)
		load_=Vector2(rates.x,rates.y).length()/turn
		grip=13. if level else 9.+1.2*high
	else:
		var result:=assisted(g,dt,axes,thrust,burn,cruise,turn,ratio,level)
		high=lerpf(high,1. if tight else 0.,1.-exp(-8.*dt))
		demand=result.x
		load_=result.y
	g.roll_rate=rates.z
	g.pitch_rate=rates.x
	g.yaw_rate=rates.y
	var coast:=smoothstep(1,1.36,ratio)*(1.-clampf(load_,0,1))*(1.-absf(thrust))
	var recovery:=lerpf(lerpf(.93,1.47,smoothstep(.52,1,ratio)),.81,coast)
	var power:=smoothstep(0.,.17,.725+.4*g.duo.banked-g.overdrive)*smoothstep(0.,.22,g.overdrive)
	demand=lerpf(demand,boost*(1.26 if g.host.pilot else 1.13),power)
	var spool:=1.16+.26*smoothstep(1.05,1.62,turn)+1.06*smoothstep(.32,.72,(g.speed-cruise)/(boost-cruise))+power*2.45
	var spool_rate:=spool if burn else 2.24 if thrust<0. else lerpf(recovery,2.4,high)
	demand=lerpf(demand,minf(demand,cruise*(.8-.14*clampf(load_,0,1))),high)
	var spin:=clampf(absf(rates.z)/3.3,0.,1.) if expert else 0.
	g.velocity=M.advance(g.velocity,g.pos.y,g.front,dt,bank,cruise,demand,load_,spool_rate,grip,g.drift if expert else null,spin)
	g.speed=g.velocity.length()
	if not expert:
		throttle=lerpf(throttle,1. if burn else clampf((g.speed-cruise)/(boost-cruise),0,1),1.-exp(-3.6*dt))
