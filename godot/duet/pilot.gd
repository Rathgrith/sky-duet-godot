extends RefCounted
## A tap keeps the old sidestep for last-second grazes. Holding the same
## control sustains thrust, with steerable movement after the initial dodge.
const CAPACITY:=4.5
const OVERHEAT:=1.8
const REFILL:=3.2
const IMPULSE:=.265
const EVADE:=.10
const REARM:=1.42
var fuel:=CAPACITY
var cooling:=0.
var spent:=false
var powered:=false
var duration:=0.
var was_held:=false

func rest(dt:float):
	powered=false
	duration=0.
	if fuel>=CAPACITY:return
	var remaining:=maxf(.0,dt-cooling)
	cooling=maxf(.0,cooling-dt)
	# A small correction recovers much faster than a deep discharge.
	var rate:=CAPACITY/REFILL if spent else lerpf(1.12,2.45,fuel/CAPACITY)
	fuel=minf(CAPACITY,fuel+remaining*rate)
	if fuel>=CAPACITY-.00001:
		fuel=CAPACITY
		spent=false

func stow():
	powered=false
	was_held=false
	duration=0.

func _drive(g,dt:float,move:Vector3):
	var held:=Input.is_action_pressed("speed_up")
	if held and not was_held and not spent and not powered:
		start_dash(g,move)
	was_held=held
	if not powered:
		rest(dt)
		g.dash_time=-dt
		return
	var available:=fuel if held else minf(fuel,maxf(0.,IMPULSE-duration))
	var used:=minf(available,dt)
	g.dash_time=available-dt
	fuel=maxf(0.,fuel-used)
	duration+=used
	if fuel<=.00001:
		spent=true
		fuel=0.
		cooling=OVERHEAT
	else:
		var used_ratio:=1.-fuel/CAPACITY
		cooling=.12+.61*used_ratio*used_ratio
	if spent or available<=dt+.00001:
		powered=false
		if spent:was_held=true

const M=preload("res://air/motion.gd")
var yaw:=0.
var pitch:=0.
var lean:=0.
var burn:=0.
var flash:=0.
var fire:=0.
var wind:={"air":0.,"flow":Vector3.ZERO}
var slip:Dictionary={}
var attitude:=Basis.IDENTITY
var basis:=Basis.IDENTITY

func enter(g):
	yaw=M.bearing(g.front)
	pitch=asin(clampf(g.front.y,-1.,1.))
	lean=0.
	burn=0.
	fire=0.
	flash=0.
	slip.clear()
	wind.air=0.
	attitude=M.attitude(yaw,pitch)
	basis=g.pilot.basis
	g.speed=g.velocity.length()
	g.up=attitude.y

func advance_time(real:float):
	flash=maxf(0.,flash-.64*real)
	fire=maxf(0.,fire-5.14*real)

func input(g,dt:float):
	var look:Vector2=g.stick()
	var x:=float(Input.is_key_pressed(KEY_E))-float(Input.is_key_pressed(KEY_Q))+look.x
	var z:=Input.get_axis("pitch_up","pitch_down")
	var y:=float(Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_DOWN))
	if y: z=0.
	if g.host.device>=0 and not g.selecting_surface:
		y+=float(Input.is_joy_button_pressed(g.host.device,JOY_BUTTON_RIGHT_SHOULDER))-float(Input.is_joy_button_pressed(g.host.device,JOY_BUTTON_LEFT_SHOULDER))
	var motion:=Vector3(Input.get_axis("roll_left","roll_right"),clampf(y,-1.,1.),-z)
	_drive(g,dt,motion)
	step(g,dt,motion,Vector2(x,-look.y).clamp(Vector2(-1,-1),Vector2.ONE),Input.is_action_pressed("primary"))

func start_dash(g,motion:Vector3):
	if spent or powered or fuel<=0.:return
	powered=true
	duration=0.
	if g.dash<=0.:
		g.duo.arm(g)
		# Only the initial impulse can avoid damage. Sustained flight and
		# fast tap cycling must never extend the protection window.
		g.invulnerable=maxf(EVADE,g.invulnerable)
		g.dash=REARM
	g.duo.dash_dir=M.attitude(yaw,pitch)*(motion.normalized() if motion.length_squared()>.2 else Vector3.FORWARD)
	g.dash_time=minf(IMPULSE,fuel)

func step(g,dt:float,move:Vector3,turn:Vector2,shooting:bool):
	# The web flight integrator steps at 120 Hz. Keep the dash boundary and
	# the escort's turn independent of the display rate. Only advance the
	# control pair here. Mesh, pose, camera and effects still tick once.
	var count:=clampi(ceili(dt*120.-.00001),1,10)
	var h:=dt/count
	for i in count:
		_advance(g,h,move,turn,shooting,g.dash_time+(count-1-i)*h>0.)
	g.pilot.position=g.pos
	basis=M.attitude(yaw,pitch*.76)
	if g.detach>0.:
		basis=g.duo.initial.slerp(basis,smoothstep(.08,.88,1.-g.detach/1.14))
	g.pilot.basis=basis
	g.gforce=0.
	g.boost=g.dash_time>0.
	g.Aircraft.animate_unit(g.hero,dt,-g.duo.escort_bank,g.hero.position.distance_squared_to(g.pos)>478.*478.)

func _advance(g,dt:float,move:Vector3,turn:Vector2,shooting:bool,dash:bool):
	var manual:=absf(turn.x)+absf(turn.y)>.04
	if manual: g.duo.manual=.33
	var escort:bool=not g.target and g.recon!=null and g.recon.alive and g.escort_left>0.
	var contact=g.recon if escort else g.target
	var valid:bool=contact!=null and contact.alive
	var following:bool=valid and g.pilot_auto and g.duo.manual<=0.
	var ps:=turn.y*5.25*.78
	var ys:=turn.x*5.25
	var d:=0.
	if following or valid and not manual and shooting:
		var delta:Vector3=g.aim(contact)-g.pos
		d=delta.length()
		delta+=contact.vel*minf(.57,d/2850.)
		ys=clampf(wrapf(M.bearing(delta)-yaw,-PI,PI)*6.3,-5.25,5.25)
		ps=clampf((asin(clampf(delta.normalized().y,-1,1))-pitch)*6.7,-5.25*.74,5.25*.74)
	yaw+=ys*dt
	pitch=clampf(pitch+ps*dt,-1.21,1.21)
	lean=lerpf(lean,-.34*ys/5.25-move.x*.47,1.-exp(-6.1*dt))
	attitude=M.attitude(yaw,pitch,lean)
	g.front=-attitude.z
	g.up=M.attitude(yaw,pitch).y
	g.bank=-lean
	if dash and duration>IMPULSE:
		var desired:Vector3=M.attitude(yaw,pitch)*(move.normalized() if move.length_squared()>.08 else Vector3.FORWARD)
		var direction:Vector3=g.duo.dash_dir
		var angle:=direction.angle_to(desired)
		# Limit the turn even for a 180-degree change of stick direction.
		if angle>dt*5.6:
			var axis:=direction.cross(desired)
			if axis.length_squared()<.000001:axis=direction.cross(Vector3.RIGHT if absf(direction.x)<.9 else Vector3.UP)
			desired=direction.rotated(axis.normalized(),dt*5.6)
		g.duo.dash_dir=desired.normalized()
	if following and move.is_zero_approx():
		var hold:=190. if escort else 375. if g.phase<3 and g.mission==0 else 485.
		move.z=-clampf((d-hold)/210.,-.82,1.)
	var drive:Vector3=g.duo.dash_dir*339. if dash else M.attitude(yaw,pitch)*move.limit_length(1.)*99.
	g.human_speed=g.human_speed.lerp(drive,1.-exp(-dt*(29. if dash else 9.5)))
	g.human_speed.y=minf(g.human_speed.y,4.*maxf(0.,7140.-g.pos.y))
	burn=lerpf(burn,float(dash),1.-exp(-16.*dt))
	g.speed=g.human_speed.length()
	if not move.z and not shooting and not valid: g.human_speed*=exp(-dt*.72)
	g.velocity=g.human_speed
	g.pos+=g.velocity*dt
	g.pos.y=minf(g.pos.y,7140.)
	g.duo.fly_beside(g,dt)

func crossing(g,pos:Vector3,v:Vector3):
	var delta:Vector3=pos-g.pos
	var d2:=delta.length_squared()
	if d2>84100. or d2<.001 or v.length_squared()<1024.: return
	var relative:Vector3=v-g.velocity
	var speed2:=relative.length_squared()
	if speed2<=3600.: return
	var inward:=-delta.dot(relative)
	if inward<=0. or inward>=.31*speed2: return
	var eta:=inward/speed2
	var miss:=sqrt(maxf(0.,d2-eta*inward))
	var impact:=(1.-smoothstep(23.,197.,miss))*smoothstep(60.,245.,sqrt(speed2))
	impact*=smoothstep(4.,20.,inward/sqrt(d2))*(1.-smoothstep(.097,.31,eta))
	if impact>wind.air:
		wind.air=impact
		wind.flow=v.normalized()

func wake(g,dt:float):
	if not g.human or not g.host.hud_shake or g.lock_cam or g.detach>0. or g.cut or g.down:
		wind.air=0.
		return
	wind.air*=exp(-5.6*dt)
	if wind.air<.008: wind.air=0.
	crossing(g,g.hero.position,g.jet_ai.vel)
	for u in g.enemies:
		if u.air and u.alive and u.launch<=0: crossing(g,u.pos,u.vel)
	for u in g.friends:
		if u.air and u.alive and u.kind!="RECON": crossing(g,u.pos,u.vel)

func sample(g,dt:float):
	wake(g,dt)
	var unfold:=smoothstep(.14,.64,1.-g.pilot.seal)
	var r:Dictionary=g.duo.recall
	var bank:float=lean if g.human else r.bank*unfold if r else 0.
	var glide:float=clampf(g.speed/108.,0.,1.) if g.human else lerpf(.85,r.glide,unfold) if r else .85
	var gesture:float=1.-smoothstep(.03,1.02,5.2-g.double) if g.double>0. else 0.
	var magic:=maxf(flash,gesture) if g.human else 0.
	var focus:=maxf(fire,maxf(float(g.flash>0.),magic)) if g.human else 0.
	return {"bank":bank,"travel":glide,"magic":magic,"fire":focus,"tr":g.duo.transition(g),"vel":g.velocity,
		"girl_rot":basis,"yaw":yaw,"pitch":pitch,"aim":g.front,"human":g.human,"active":true,"rest":0.,
		"target":g.aim(g.target) if g.target and g.target.alive else null,"slip":slip,"guns":g.cast_round,
		"dash":g.dash_time,"wake":wind,"unfold":unfold,"shake":g.host.hud_shake,"boost":burn,
		"night":g.host.night,"quality":g.host.quality,"weather":g.sky._weather,"cover":g.sky.lane.cover,
		"cloud":g.sky._cloud,"sigil":g.sigil.active if g.human and not g.cut else {},"speech":g.sound.mouth(g.host.pilot)}
