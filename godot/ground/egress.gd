extends RefCounted
## A cleared sortie is already won, even if the last contact's kill camera
## finished before the director could run. Fly the extraction in the live
## world while its radio, convoy and delayed chain reactions finish.
const M=preload("res://air/motion.gd")
var started:=false
var age:=0.
var yaw:=0.
var pitch:=0.
var turn:=0.

func ready(g)->bool:
	if g.down:return false
	match g.mission:
		0:return g.phase==7 and g.boss!=null and not g.boss.alive
		1:return g.ridge.complete or g.ridge.points>=g.quota
		3:return g.ferry.completed()
		4:return g.solstice.completed()
	return false

func _begin(g):
	started=true
	g.release_commands()
	g.tracking=false
	g.pass_cam.cancel()
	g.sound.observer.stop()
	g.clear_options()
	g.silence_cast()
	g.magic_queue.clear()
	g.rider.stow()
	g.dash_time=0.
	g.boost=false
	g.overdrive=0.
	g.duo.slow=0.
	g.airload.reset()
	g.control.reset(g)
	g.clearance.alert=false
	g.Aircraft.set_casting(g.pilot,false)
	g.sigil._clear()
	g.projectiles.clear()
	g.launches.clear()
	g.incoming.clear()
	g.inbound.clear()
	g.threat=0.
	g.lock_warning=null
	g.lock=0.
	g.target=null
	g.duo.focus(null)
	yaw=M.bearing(g.front)
	pitch=asin(clampf(g.front.y,-1.,1.))
	var inside:=angle_difference(yaw,M.bearing(-g.pos))
	turn=signf(inside)*minf(.32,absf(inside)*.42)

func _path(g,dt:float)->Vector3:
	age+=dt
	var solo:bool=g.human
	var cruise:float=96. if solo else g.duo.CRUISE[g.host.plane]
	var speed:=lerpf(g.speed,cruise,1.-exp(-dt*1.45))
	var steering:=turn*smoothstep(0.,.66,age)
	yaw+=steering*dt
	var ahead:=M.direction(yaw)
	var climb:=lerpf(.38,.16,smoothstep(.9,3.8,age))
	var floor_pitch:=-1.5
	if g.mission==1 or g.pos.y<2800.:
		# Take the steeper tangent when a hill, ship or the sea is close.
		for sec in [.08,.24,.52,.96,1.6]:
			var run:=maxf(2.,speed*sec)
			var point:Vector3=g.pos+ahead*run
			var h:float=g.clearance._height(g,point)
			var margin:=minf(43.,run*.28)+(1. if solo else 3.)
			floor_pitch=maxf(floor_pitch,atan2(h+margin-g.pos.y,run))
	pitch=lerpf(pitch,maxf(climb,floor_pitch),1.-exp(-dt*3.1))
	var actual:=clampf(maxf(pitch,floor_pitch),-1.46,1.46)
	var limit:float=g.SKY_HEIGHT-g.pos.y
	actual=minf(actual,asin(clampf(limit/maxf(1.,speed),0.,1.)))
	g.bank=lerpf(g.bank,.87*steering,1.-exp(-dt*3.4))
	g.pitch_rate=move_toward(g.pitch_rate,0.,5.*dt)
	g.roll_rate=move_toward(g.roll_rate,0.,7.*dt)
	g.yaw_rate=steering
	g.gforce=lerpf(g.gforce,0.,1.-exp(-dt*4.))
	return M.direction(yaw,actual)*speed

func advance(g,dt:float,real:float):
	# A pickup already in progress owns its spline until the pod closes.
	g.invulnerable=maxf(g.invulnerable,1.)
	if g.duo.recall:
		g.duo.meet(g,real)
		return
	if not started:_begin(g)
	g.velocity=_path(g,dt)
	g.speed=g.velocity.length()
	g.pos+=g.velocity*dt
	var actual:=asin(clampf(g.velocity.y/maxf(.001,g.speed),-1.,1.))
	if g.human:
		g.detach=maxf(0.,g.detach-real)
		g.rider.yaw=yaw
		g.rider.pitch=actual
		g.rider.lean=-g.bank
		g.rider.burn=move_toward(g.rider.burn,0.,dt*4.)
		g.rider.attitude=M.attitude(yaw,actual,-g.bank)
		g.front=-g.rider.attitude.z
		g.up=M.attitude(yaw,actual).y
		g.human_speed=g.velocity
		g.rider.basis=g.pilot.basis.slerp(M.attitude(yaw,.76*actual),1.-exp(-dt*6.)).orthonormalized()
		g.pilot.basis=g.rider.basis
		g.pilot.position=g.pos
		g.duo.fly_beside(g,dt)
		g.Aircraft.animate_unit(g.hero,dt,-g.duo.escort_bank,false)
	else:
		var attitude:=M.attitude(yaw,actual,-g.bank)
		g.hero.basis=g.hero.basis.slerp(attitude,1.-exp(-dt*6.)).orthonormalized()
		g.front=-g.hero.basis.z
		g.up=g.hero.basis.y
		g.hero.position=g.pos
