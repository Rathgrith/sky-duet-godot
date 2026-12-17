extends RefCounted
# The two clocks mirror partner.js. Camera motion and pickup use real time,
# while the scan, grace period and combat buffs run on the simulation clock.
const CRUISE = [190.,177.,204.,181.]
const TURN = [1.38,1.29,1.09,1.57]
const RANGE = [1250.,1090.]
const U = Vector3.UP
var simulation_time:=0.
var sync = 10.0
var scan = 0.
var grace = 0.
var selected
var dwell = 0.
var mark
var window = 0.
var ready = false
var slow = 0.
var swaps = 0
var banked = 0
var total_banked:=0
var links:=0
var healed:=0.
var burst = 0.
var cleared = 0
var reloaded:=false
var link_chimes:=0
var last_forced:=false
var graze_run:Dictionary={}
var pass_events:Array[Dictionary]=[]
var bank_result:Dictionary={}
var deck_times:Dictionary={}
var serial:=0
const WINDOW:=1.15
const WINDUP:=.29
const SLIP_LIFE:=2.4
const LEAD:=.72
const DODGE:=.36
const ControlGate=preload("res://air/control.gd")
var manual = 0.
var recall = {}
var escort_time = 0.
var escort_side = 1.
var escort_rate = 0.
var escort_bank = 0.
var escort_separation = 0.
var rescue_from = Vector3.ZERO
var initial = Basis.IDENTITY
var rescue_duration = 0.
var offset = Vector3.ZERO
var pod_rotation=Basis.IDENTITY
var launch_rotation=Basis.IDENTITY
var launch_offset=Vector3.ZERO
var pose_bank=0.
var pickup_pose={}
var contact_frame=false
var contact=false
const M=preload("res://air/motion.gd")

func transition(g)->Dictionary:
	if g.detach>0.: return {"kind":"detach","forced":false,"duration":1.14,"elapsed":1.14-g.detach,"side":escort_side,"recall":{}}
	if g.return_t<=0.: return {}
	if pickup_pose:
		var span:float=pickup_pose.window
		return {"kind":"return","forced":false,"duration":span,"elapsed":span-g.return_t,"side":pickup_pose.side,"recall":pickup_pose}
	return {"kind":"return","forced":true,"duration":rescue_duration,"elapsed":rescue_duration-g.return_t,"side":signf(rescue_from.x) if rescue_from.x else 1.,"recall":{}}

func hover(g,dt:float):
	var base:Vector3=g.Aircraft.pod_position(g.host.plane)
	if offset==Vector3.ZERO: offset=base
	var roll:=clampf(g.roll_rate,-4.,4.)
	var t:float=simulation_time
	var jet:float=g.control.throttle if not g.human else g.rider.burn
	offset.x=lerpf(offset.x,base.x+.054*sin(1.94*t)+roll*.044,1.-exp(-8.*dt))
	offset.y=lerpf(offset.y,base.y+.09*sin(2.95*t)-g.control.high*.1,1.-exp(-11.*dt))
	offset.z=lerpf(offset.z,base.z+.056*sin(1.86*t)+.18*jet,1.-exp(-9.*dt))
	pod_rotation=g.hero.basis*M.attitude(.08*sin(1.83*t),.032*sin(2.32*t),.09*sin(t*1.67)-roll*.036)

func stage(g,dt:float,real:float):
	var before:float=g.pilot.seal
	if contact_frame:
		contact_frame=false
		pod_rotation=g.hero.basis
		g.pilot.basis=initial
		g.rider.basis=initial
	elif not recall:
		hover(g,dt)
		if g.human:
			g.pilot.seal=1.-smoothstep(0.,.47,1.-g.detach/1.14)
		else:
			g.pilot.position=g.hero.to_global(offset)
			if g.return_t>0.: return_pilot(g,real,g.pilot.position)
			else:
				g.pilot.seal=1.
				g.pilot.basis=pod_rotation
			g.rider.basis=g.pilot.basis
	else:
		pod_rotation=g.hero.basis
		g.rider.basis=initial
		g.pilot.basis=initial
	contact=not g.human and before<.5 and g.pilot.seal>=.5
	if contact:
		g.fx.orb(g.pilot.position,3.8,Color(.7,1.,1.,.77))

var slip_test = {}
var counter = 0.
var graze_time = 0.
var grazes = 0
var streak = 0
var dash_dir = Vector3.ZERO
var buffer = 0.

func charge(g,value):
	if g.double<=0:
		sync = minf(sync+value,100.)

func focus(u):
	if selected==u: return
	selected = u
	scan = 0.
	grace = 0.
	dwell = 0.
	buffer = 0.
	ready = false

func track(g,dt,d):
	focus(g.target)
	dwell += dt
	if not g.target or g.human or g.return_t>0 or g.recovery>0 or recall or g.phase_done: return
	if g.lock>=1:
		scan = minf(1.,scan+dt/.58)
		grace = 1.25 if scan==1 else .12
	else:
		grace = maxf(0.,grace-dt)
		if not grace: scan = maxf(0,scan-dt*2.8)
	var link = scan>=1 and d<=RANGE[g.host.pilot]
	if link:ready=true
	if scan<1. or d>RANGE[g.host.pilot]+100.:ready=false

# The radio's ready latch survives a missed pass. The pod follows the
# actual handoff envelope, including its 1.25 s scan grace (pod-link.js).
func pod_signal(g)->Vector4:
	var u=g.target
	if scan<=0. or selected!=u or not u or not u.alive or g.human or g.return_t>0. or g.recovery>0. or not active_scene(g):
		return Vector4.ZERO
	var idx:int=g.host.pilot
	var distance:float=g.pos.distance_to(g.aim(u))
	var reach:float=RANGE[idx]
	if scan<1. or distance>reach:
		var near:=clampf((1.66*reach-distance)/(.66*reach),0.,1.)
		return Vector4(scan*(.68+.205*near),0.,0.,idx)
	# A closed collar means the pair can link. The brighter enamel also
	# tells the player whether magic matches the currently exposed layer.
	var magic:bool=u.kind=="GATE" or u.kind=="SEAL" and u.site>0
	var focus:bool=u.armor<=0. or (magic if u.guard>0. else not magic)
	return Vector4(1.,1.,float(focus),idx)

func collect(g,amount:float):
	if g.human and g.spirit<3. and not g.phase_done and not g.down:
		g.spirit=minf(3.,g.spirit+amount)

func hit(g,u,value,basic):
	if not g.human or g.pos.distance_to(g.aim(u))>RANGE[g.host.pilot]: return value
	if window>0 and mark==u: value *= 1.4
	collect(g,minf(value,u.hp)*(1.0 if basic else .26)/96.)
	return value

func change(g,forced):
	if not forced and (g.recovery>0 or g.detach>0 or g.return_t>0): return
	var leaving = not g.human
	last_forced=forced
	bank_result={}
	reset_streak()
	cleared=0
	reloaded=false
	counter = 0.
	slip_test.clear()
	slow = .54
	window = 0.
	mark = null
	burst = 0.
	g.overdrive = 0.
	g.rider.stow()
	g.dash_time = 0.
	g.detach = 0.
	g.silence_cast()
	g.lock = 0.
	g.magic_queue.clear()
	g.gun_delay = 0.
	g.shot_delay = 0.
	g.control.reset(g)
	g.roll_rate = 0.
	g.pitch_rate = 0.
	g.yaw_rate = 0.
	g.drift = Vector3.ZERO
	g.turn_share = 0.
	g.tracking = false
	initial=g.pilot.basis.orthonormalized() if leaving else g.rider.basis
	launch_rotation=g.hero.basis
	launch_offset=g.hero.to_local(g.pilot.position)
	pickup_pose={}
	manual=0.
	g.rider.fire=0.
	g.rider.flash=0.
	g.rider.slip.clear()
	g.control.throttle=0.
	g.lock_cam=false
	swaps += 1
	g.human = leaving
	if leaving:
		if selected==g.target and scan==1. and g.target and g.target.alive and g.pos.distance_to(g.aim(g.target))<=RANGE[g.host.pilot]:
			mark = g.target
			links+=1
			window = 4.5
			g.announced("LINK    /    伤害 ×1.4",1.)
		g.detach = 1.14
		g.invulnerable = maxf(g.invulnerable,.46)
		g.Aircraft.set_docked(g.pilot,false)
		escort_time = 0.
		escort_rate = 0.
		escort_side = 1. if swaps%4==1 else -1.
		escort_separation = .71
		escort_bank = -g.bank
		if g.pilot_auto and g.target:
			var target_direction = g.aim(g.target)+g.target.vel*.45-g.pos
			var diff = wrapf(M.bearing(target_direction)-M.bearing(g.front),-PI,PI)
			if absf(diff)>.025 and absf(diff)<1.6: escort_side=signf(diff)
			escort_separation = lerpf(.52,.065,smoothstep(.02,.16,absf(diff)))
		elif absf(g.bank)>.13: escort_side=signf(-g.bank)
		g.jet_ai.vel = g.velocity
		g.human_speed = g.velocity*.63+initial.y*56.
		g.pos = g.pilot.position
		g.velocity = g.human_speed
		g.rider.enter(g)
		g.bank = 0.
	else:
		banked = 0 if forced else floori(g.spirit)
		if banked:
			bank_result={"at":simulation_time,"units":banked,"hp":minf(100.-g.health,banked*2.),"sp":clampf(g.special,0.,banked*1.5)}
			total_banked+=banked
			healed+=minf(100.-g.health,banked*2.)
			g.health = minf(100.,g.health+banked*2.)
			g.special = maxf(0.,g.special-banked*1.5)
			if g.host.sp_mode==1:g.familiar_sp.refill(float(banked))
			if active_scene(g):burst=4.
		if forced:
			rescue_from = g.hero.to_local(g.pilot.position)
			rescue_duration = 1.84+smoothstep(135.,620.,rescue_from.length())*.49
			g.return_t = rescue_duration
			g.recovery = rescue_duration+2.8
			g.invulnerable = maxf(g.invulnerable,rescue_duration)
			g.pos = g.hero.position
			g.front = -g.hero.basis.z
			g.up = g.hero.basis.y
			g.velocity = g.jet_ai.vel
			g.speed = g.velocity.length()
			g.bank=-escort_bank
		else:
			pickup(g)
			g.invulnerable = maxf(g.invulnerable,1.05)
	if not forced: g.clear_field(135.)
	focus(null)
	g.spirit = 0.
	g.fx.orb(g.pilot.position,6,Color(.4,1,1,.4))

func fly_beside(g,dt):
	escort_time+=dt
	var plane = g.hero
	var v = g.jet_ai.vel
	var heading = -plane.basis.z
	var flat = g.planar(heading)
	var delta = g.pos-plane.position
	var d = delta.length()
	var phase = escort_time*.78
	var arc = 1.27+.56*sin(phase)+.4*cos(phase*1.27)
	var peer=M.bearing(delta)+escort_side*lerpf(.08,arc+.3,1.-smoothstep(52.,247.,d))
	var error=wrapf(peer-M.bearing(flat),-PI,PI)
	var cap = TURN[g.host.plane]*1.13*clampf(184./maxf(1.,v.length()),.47,1.07)
	var rate = escort_side*cap if absf(error)>2.88 else clampf(error*1.85,-cap,cap)
	var peel = 1.-smoothstep(.98,1.47,escort_time)
	escort_rate = lerpf(escort_rate,lerpf(rate,-escort_side*escort_separation*cap,peel)*smoothstep(0.,.29,escort_time),1.-exp(-dt*(3.85+1.62*peel)))
	flat = flat.rotated(U,-escort_rate*dt)
	var ahead = plane.position+v*1.6
	var terrain = maxf(g.sky.height_at(plane.position.x,plane.position.z),g.sky.height_at(ahead.x,ahead.z))
	var altitude = clampf(g.pos.y+15.+sin(phase*1.34)*35.,terrain+140.,6980.)
	var pitch = asin(clampf(heading.y,-1.,1.))
	var wanted = clampf(atan2(altitude-plane.position.y,maxf(151.,d*.66)),-.56,.56)
	var pitch_rate=clampf((wanted-pitch)*2.01,-1.11,1.11)
	pitch+=pitch_rate*dt
	heading = flat*cos(pitch)+U*sin(pitch)
	escort_bank+=clampf(angle_difference(escort_bank,-atan2(escort_rate*v.length(),88.))*4.55,-3.1,3.1)*dt
	var pace = lerpf(99.,minf(244.,CRUISE[g.host.plane]*1.2),smoothstep(215.,580.,d))+11.*sin(phase*1.46)
	var load_=Vector2(escort_rate,pitch_rate).length()/TURN[g.host.plane]
	g.jet_ai.vel=M.advance(v,plane.position.y,heading,dt,escort_bank,CRUISE[g.host.plane],pace,load_,1.57,9.)
	plane.position += g.jet_ai.vel*dt
	plane.position.y = maxf(g.sky.height_at(plane.position.x,plane.position.z)+17.,plane.position.y)
	plane.basis = M.attitude(M.bearing(flat),pitch,escort_bank)

func bow(u):
	return 16.*u*u*(1.-u)*(1.-u)

func pickup(g):
	var origin = g.hero.position
	var anchor = g.pilot.position
	var b = g.rider.attitude
	var delta = origin-anchor
	var side = signf(delta.dot(b.x)+g.jet_ai.vel.dot(b.x)*.32)
	if side==0.:
		side=signf(g.hero.to_local(g.pilot.position).x)
		if side==0.: side=1.
	if offset.is_zero_approx(): offset = g.Aircraft.pod_position(g.host.plane)
	var end = anchor-b*offset
	var cruise = CRUISE[g.host.plane]
	var speed = clampf(lerpf(g.jet_ai.vel.length(),cruise,.42),cruise*.6,cruise*1.1)
	var velocity = -b.z*speed
	var duration = .87+.39*smoothstep(65.,535.,delta.length())
	var turn = duration-.32
	var gate = end+b*Vector3(15.*side,-6.,.32*speed*.65)
	var entry = b*Vector3(-81.*side,32.,-speed*.48)
	var arc = [origin,origin+g.jet_ai.vel*turn/3.,gate-entry*turn/3.,gate]
	var final_arc = [gate,gate+entry*.32/3.,end-velocity*.32/3.,end]
	var axis = (gate-origin).normalized()
	var curl = g.jet_ai.vel.slide(axis)
	if curl.length()<18.: curl = b.x.slide(axis)*side
	if curl.length_squared()<.01: curl = -b.z.slide(axis)
	curl = curl.normalized()*(23.+minf(65.,delta.length()*.16))
	var shift = 0.
	var clearance = 22.
	for i in range(1,16):
		var u = i/16.
		var vec = origin.bezier_interpolate(arc[1],arc[2],gate,u)+curl*bow(u)-anchor
		if vec.length()<clearance:
			clearance = vec.length()
			var h = vec.dot(b.y)
			var needed = sqrt(484.-clearance*clearance+h*h)
			shift = (1. if h>0. else -1.)*minf(58.,(needed-absf(h))/bow(u))
	curl += b.y*shift
	recall = {"arc":arc,"pickup":final_arc,"curl":curl,"b":b,"anchor":anchor,"velocity":velocity,"duration":duration,"turn":turn,"side":side,"lead":.183*(1.-smoothstep(172.,442.,delta.length())),"age":0.,"bank":-g.bank,"glide":clampf(g.speed/108.,0.,1.)}
	recall.window=1.84+.49*smoothstep(135.,620.,delta.length())
	pickup_pose=recall
	g.return_t=recall.window
	g.velocity = Vector3.ZERO
	g.speed = 0.

func meet(g,real):
	# The approach rotation has a bounded rate. Follow the curved tangent
	# at the original simulation cadence, including the gate splice.
	var count:=clampi(ceili(real*120.-.00001),1,10)
	for i in count:
		_approach(g,real/count)
		if not recall:
			g.return_t=maxf(0.,g.return_t-(count-1-i)*real/count)
			break

func _approach(g,real):
	var r = recall
	var elapsed=r.age+real
	r.age = minf(elapsed,r.duration)
	var late = r.age>=r.turn
	var a = r.pickup if late else r.arc
	var t = (r.age-r.turn)/.32 if late else r.age/r.turn
	var u = t if late else t+r.lead*bow(t)
	var p = a[0].bezier_interpolate(a[1],a[2],a[3],u)
	var v=1.-u
	var span=.32 if late else r.turn
	var tangent=3.*((a[1]-a[0])*v*v+(a[2]-a[1])*2.*v*u+(a[3]-a[2])*u*u)/span
	if not late:
		tangent+=r.curl*32.*u*v*(1.-2.*u)/span
		tangent*=1.+r.lead*32.*t*(1.-t)*(1.-2.*t)
	g.jet_ai.vel=tangent
	g.pilot.seal=smoothstep(r.duration-.075,r.duration+.14,r.age)
	if late:
		g.hero.basis = g.hero.basis.slerp(r.b,clampf(real/maxf(.00001,r.duration-r.age+real),0,1))
	else:
		p += r.curl*bow(u)
		var look = minf(1.,u+.096)
		var dir = a[0].bezier_interpolate(a[1],a[2],a[3],look)+r.curl*bow(look)-p
		if dir.length()>.01 and absf(dir.normalized().y)<.9999:
			var rot = Basis.looking_at(dir,U)*Basis(Vector3.BACK,r.side*.96*sin(PI*u))
			var angle = rot.get_rotation_quaternion().angle_to(g.hero.basis.get_rotation_quaternion())
			g.hero.basis = g.hero.basis.slerp(rot,minf(1.,real*9.8/maxf(.001,angle))).orthonormalized()
	g.hero.position = p
	g.hero.position.y = maxf(g.sky.height_at(p.x,p.z)+1.9,p.y)
	g.pos = r.anchor-r.b*offset*smoothstep(r.turn,r.duration,r.age)
	g.return_t = r.window-elapsed
	g.pilot.position = r.anchor
	if r.age<r.duration: return
	g.hero.basis = r.b
	g.front = -r.b.z
	g.up = r.b.y
	g.pos = g.hero.position
	g.velocity = r.velocity
	g.jet_ai.vel=r.velocity
	contact_frame=true
	g.bank=-r.bank
	g.control.reset(g)
	g.control.manual=.48
	g.speed = r.velocity.length()
	g.Aircraft.set_docked(g.pilot,true)
	manual = .48
	recall = {}

func return_pilot(g,real,socket):
	if recall: return
	g.return_t = maxf(0.,g.return_t-real)
	if pickup_pose or g.return_t==0:
		g.pilot.position=socket
		var closed=pickup_pose.window-g.return_t-pickup_pose.duration if pickup_pose else .14
		g.pilot.basis=initial.slerp(pod_rotation,smoothstep(0.,.14,closed))
		g.pilot.seal=smoothstep(-.075,.14,closed)
		if g.return_t<=0.: pickup_pose={}
		g.Aircraft.set_docked(g.pilot,true)
		return
	var elapsed = rescue_duration-g.return_t
	var join = smoothstep(.6,rescue_duration-.79,elapsed)
	var pickup_phase = smoothstep(rescue_duration-.79,rescue_duration,elapsed)
	var side = signf(rescue_from.x)
	var p = rescue_from.lerp(Vector3(10*side,5.45,16),join)
	p.y += sin(PI*join)*minf(52.,5.+rescue_from.length()*.135)
	p.x += sin(PI*join)*side*14.
	p = p.lerp(g.hero.to_local(socket),pickup_phase)
	p += Vector3(0.,2.13,-2.27)*sin(PI*pickup_phase)
	g.pilot.position = g.hero.to_global(p)
	g.pilot.basis = initial.slerp(pod_rotation,smoothstep(.42,rescue_duration-.4,elapsed))
	g.pilot.seal=smoothstep(rescue_duration-.37,rescue_duration-.03,elapsed)
	g.Aircraft.set_docked(g.pilot,g.return_t<=.2)

func update(g,dt):
	simulation_time+=dt
	window = maxf(0.,window-dt)
	if not window or not mark or not mark.alive:
		window = 0.
		mark = null
	manual = maxf(0.,manual-dt)
	graze_time=maxf(0.,graze_time-dt)
	if graze_run and graze_run.phase!=g.phase:reset_streak()
	var slip:Dictionary=g.rider.slip
	if slip:
		slip.age+=dt
		if slip.age>=SLIP_LIFE or not slip.ready and slip.age>maxf(.7,slip.fired+.48):
			slip.clear()
	counter=SLIP_LIFE-slip.age if slip and slip.ready else 0.
	if not active_scene(g):
		burst=0.
		g.overdrive=0.
		slip.clear()
		slip_test.clear()
		counter=0.
		return
	if burst>0. or g.overdrive>0.:
		advance_burst(g,dt,Input.get_action_raw_strength("speed_up"),Input.get_action_raw_strength("brake"))

func active_scene(g)->bool:
	if g.mission==2 or g.down or g.phase_done or g.cut:return false
	if g.mission==1:return not g.ridge.complete
	return not (g.air.pending or g.drill.waiting or g.bastion.regroup)

func advance_burst(g,dt:float,gas:float,brake:float):
	if g.human:
		burst=0.
		g.overdrive=0.
		return
	# Hold all four seconds for the pilot until the returning pod catches.
	if dt<=0. or recall or g.pilot.seal<.5:return
	var fire:=ControlGate.boost_gate(gas,brake)
	if g.overdrive>0.:
		g.overdrive=maxf(0.,g.overdrive-dt) if fire else 0.
	elif burst>0. and fire:
		g.overdrive=.70+.4*banked
		reloaded=false
		cleared=0
		burst=0.
	else:
		burst=maxf(0.,burst-dt)
	if g.overdrive>0.:g.control.manual=maxf(g.control.manual,.28)

func burst_power(g)->float:
	if g.overdrive<=0.:return 0.
	return smoothstep(0.,.17,.725+.4*banked-g.overdrive)*smoothstep(0.,.22,g.overdrive)

func sweep(g,shot,point:Vector3)->bool:
	if g.overdrive<=0. or shot.side!=2 or shot.kind not in ["AA","GUN","RIBBON","MSL"]:return false
	var delta:Vector3=point-g.pos
	if delta.dot(g.front)<-4. or delta.length()>(53. if g.host.pilot else 90.)+(banked-1)*8.:return false
	if not cleared:
		var slot:int=0 if g.rack[0]>=g.rack[1] else 1
		if g.rack[slot]>0.:
			reloaded=true
			g.rack[slot]=0.
	cleared+=1
	if cleared<=18:g.portal.pass_fx.erase(g,shot)
	return true

func can_slip(g)->bool:
	return g.human and g.detach<=0. and not recall and g.return_t<=0. and active_scene(g)

func crossing(g,s,limit:float)->float:
	if s.side!=2 or s.who or s.grazed or s.kind not in ["AA","GUN","MSL","RIBBON"]:return INF
	var relative:Vector3=s.v-g.velocity
	var d:Vector3=s.p-g.pos
	var speed:=relative.length_squared()
	if speed<1.:return INF
	var eta:=-d.dot(relative)/speed
	if eta<.062 or eta>limit or eta>s.left:return INF
	return eta if (d+relative*eta).length()<=2.5+s.radius else INF

func slip_cue(g,limit:=LEAD)->Dictionary:
	if not can_slip(g) or g.invulnerable>0. or g.dash>0. or g.dash_time>0. or g.rider.spent or counter>0.:return {}
	var best:=INF
	var choice
	for shot in g.projectiles:
		var eta:=crossing(g,shot,limit)
		if eta<best:
			best=eta
			choice=shot
	if not choice:return {}
	var v:Vector3=(choice.v-g.velocity).normalized()
	var vertical:=absf(v.x*cos(g.rider.yaw)+v.z*sin(g.rider.yaw))>.76
	return {"eta":best,"vertical":vertical,"now":best<=DODGE,"point":choice.p,"shot":choice}

func cue(g):
	return slip_cue(g).get("eta",INF)

func arm(g):
	var hit:=slip_cue(g,DODGE)
	slip_test={"shot":hit.shot,"left":hit.eta,"point":g.pos+g.velocity*hit.eta,"drift":g.velocity} if hit else {}

func reset_streak():
	graze_time=0.
	graze_run={}
	streak=0

func award(g,s,point:Vector3,timed:=false,side:=1.):
	s.grazed=true
	grazes+=1
	g.bonus+=70
	var energy:float=g.spirit
	var old_sync:float=sync
	charge(g,2.2)
	collect(g,.5)
	if timed:
		counter=SLIP_LIFE
		g.rider.slip={"age":0.,"side":side,"ready":true,"fired":0.,"point":point,"dir":dash_dir,"pos":g.pos}
		return
	var prev:=graze_run
	var join:bool=not prev.is_empty() and prev.phase==g.phase and prev.human==g.human and prev.pilot==g.host.pilot and simulation_time>=prev.at and simulation_time-prev.at<=WINDOW
	streak=prev.streak+1 if join else 1
	graze_time=WINDOW
	serial+=1
	var frame:Basis=g.rider.basis if g.human else g.hero.basis
	var pos:Vector3=frame.inverse()*(point-g.pos)
	var pan:=clampf(pos.x/maxf(.1,Vector2(pos.x,pos.y).length()),-1.,1.)
	graze_run={"at":simulation_time,"streak":streak,"points":streak*70,"sync":sync-old_sync+(prev.sync if join else 0.),"spirit":g.spirit-energy+(prev.spirit if join else 0.),"side":pan,"high":pos.y>=0.,"human":g.human,"pilot":g.host.pilot,"phase":g.phase,"point":point,"serial":serial}
	pass_events.append(graze_run)
	if pass_events.size()>16:pass_events.pop_front()

func resolve(g,dt):
	if not slip_test:return
	slip_test.left-=dt
	if slip_test.left>0:return
	var r=slip_test
	slip_test={}
	var s=r.shot
	if not s in g.projectiles or s.grazed or s.who or s.left<=0 or not can_slip(g):return
	var point:Vector3=s.p+s.v*r.left
	if point.distance_to(r.point)>2.525+s.radius:return
	var delta:Vector3=(g.pos-point).slide((s.v-r.drift).normalized())
	if delta.length()<s.radius+6.5:return
	var right:float=delta.x*cos(g.rider.yaw)+delta.z*sin(g.rider.yaw)
	var side:=signf(right if absf(right)>.15 else delta.y)
	award(g,s,point,true,side if side else 1.)

# A shield consumes this pass without paying it again when protection ends.
func near_pass(g,s,next:Vector3,dt:float):
	if s.grazed or s==slip_test.get("shot") or dt<=0.:return
	var delta:Vector3=next-s.p-g.velocity*dt
	var local:Vector3=next-g.pos
	var along:=local.dot(delta)
	var length2:=delta.length_squared()
	var inner:float=(2.5 if g.human else 12.3)+s.radius
	var outer:float=(19. if g.human else 32.)+s.radius
	if along<0.:
		if s.v.length_squared()>1e-9 or length2<=1e-9:return
		var ahead:=minf(-along/length2,s.left/dt)
		if local.length_squared()+ahead*(2.*along+length2*ahead)<inner*inner:return
	var back:=clampf(along/length2,0.,1.) if length2>1e-9 else 0.
	var offset:=local-delta*back
	if offset.length_squared()>=outer*outer or offset.length_squared()<inner*inner:return
	var at:Vector3=g.pos-g.velocity*(back*dt)
	if not g.clear_path(at+offset,at):return
	s.grazed=true
	if g.invulnerable>0. or g.phase_done:return
	if s.deck_id>=0:
		if simulation_time-deck_times.get(s.deck_id,-INF)<.36:return
		deck_times[s.deck_id]=simulation_time
	award(g,s,next)
