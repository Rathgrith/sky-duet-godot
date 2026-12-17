extends "res://combat.gd"

const SkyWorld = preload("res://world.gd")
const Departure = preload("res://departure/sequence.gd")
var departure
var homeflight=preload("res://cinema/homeflight.gd").new()
var sigil=preload("res://magic/sigil.gd").new()
var airload=preload("res://air/pressure.gd").new()
var seat=preload("res://cockpit/head.gd").new()
var rejoin:=0.
var control=preload("res://air/control.gd").new()
var pitch_rate = 0.0
var roll_rate = 0.0
var yaw_rate = 0.0
var sink = 0.0
var slip = 0.0
var heading_rate = 0.0
var turn_share = 0.0
var trim = 0.0
var drift = Vector3.ZERO
var gates
var pass_chimes
var telemetry
var egress=preload("res://ground/egress.gd").new()
var clearance=preload("res://air/clearance.gd").new()
var wake=preload("res://air/wake.gd").new()
var vortices=preload("res://air/vortices.gd").new()
var droplets=preload("res://air/droplets.gd").new()
var vapour=preload("res://air/contrails.gd").new()
var jet_ai = Unit.new()
var soot=preload("res://contacts/soot.gd").new()
var bank = 0.0
var human_speed = Vector3.ZERO
var boost = false
var dash = 0.0
var dash_time = 0.0
var track_held = 0.0
var view_held = 0.0
var view_command = false
var view_flyby:=false
var selecting_surface:=false
var view_blocked:=false
var target_blocked:=false
var hide_hud = false
var map_open = false
var chase = Basis.IDENTITY
var radar_range = 8000
var aim_hold = 0.0
var lock_cam = false
var cadence = 0.0
var cadence_frames = 0
var next_adjust = 4.0

func setup(app):
	host = app
	mission = host.mission
	record_mode=identify_sortie()
	expert = host.expert
	pilot_auto = host.assist
	sound = host.audio
	add_child(cam)
	cam.near = .16
	cam.far = 50000
	cam.fov = 58
	cam.current = true
	sky = SkyWorld.new()
	add_child(sky)
	if mission==4:sky.setup_caldera()
	elif mission==3:sky.setup_polar()
	else:sky.setup(mission,host.airspace,host.night,host.start_at)
	add_child(fx)
	aegis.setup(self)
	add_child(storm_pattern)
	add_child(special_attack)
	hero = Aircraft.make_jet(host.plane,0)
	Aircraft.set_livery(hero,Aircraft.finish(host.livery,host.plane,host.pilot))
	pilot = Aircraft.make_pilot(host.pilot)
	add_child(hero)
	add_child(pilot)
	add_child(magic)
	fx.add_child(portal)
	fx.add_child(wing_wreck)
	wing_wreck.setup(self)
	fx.add_child(soot)
	soot.setup(self)
	fx.add_child(wake)
	fx.add_child(vortices)
	vortices.setup(self)
	fx.add_child(droplets)
	fx.add_child(vapour)
	vapour.setup(self)
	fx.add_child(plumes)
	plumes.setup(self)
	magic.build(self)
	jet_ai.body = hero
	jet_ai.air = true
	pos = sky.runway+UP*3
	hero.position = pos
	Aircraft.set_docked(pilot,true)
	equipment.attach(hero,host.plane,host.sp_mode)
	mounts.assign(preload("res://hangar/flight_detail.gd").attach(hero,host.plane))
	spawn_world()
	if mission==4:
		solstice=load("res://solstice/hunt.gd").new()
		add_child(solstice)
		solstice.setup(self)
	if mission==3:
		ferry=load("res://ferry/director.gd").new()
		add_child(ferry)
		ferry.setup(self)
	if mission==2:
		telemetry=preload("res://flight/telemetry.gd").new()
	if mission==1 or mission==2 and host.airspace==6:
		pass_chimes=preload("res://flight/pass_chimes.gd").new()
		fx.add_child(pass_chimes)
		pass_chimes.setup(self)
	movie("takeoff",Departure.DURATION,pos,"FALCON    /    起飞")
	if mission in [1,3,4] or mission==0 and host.start_at==0:
		departure = Departure.new()
		add_child(departure)
		departure.build(self,departure_destination())
	if mission==0 and host.start_at==0: calls.start(self,"start")
	if mission==1: calls.start(self,"short" if host.assault==2 else "ridge")
	if mission==2 or mission==0 and host.start_at>0:
		skip()
		if mission==0:
			if not host.practice:
				apply_flight_record(host.checkpoint)
				for lost in host.checkpoint.get("lost",[]): sound.remove_wing(lost)
			air_entry(host.start_at)
			if not host.practice and host.checkpoint: sound.spoken.push_front("retry")
	rival.begin(self)
	cards.begin(self)
	tick(0.0)

func apply_flight_record(record:Dictionary):
	score = record.get("score",0)
	kills = record.get("kills",0)
	time = record.get("time",0.0)
	health = record.get("hp",100)
	if hero.wear:hero.wear.restore(record,health)
	duo.sync = record.get("sync",10.)
	duo.grazes = record.get("grazes",0)
	duo.swaps = record.get("swaps",0)
	bonus = record.get("bonus",0)
	escorted=record.get("escorted",0)
	wing_score=record.get("wing_score",0)
	friend_kills=record.get("friend_kills",0)
	ace_kills=record.get("aces",0)
	guard_breaks=record.get("breaks",0)
	duo.total_banked=record.get("banked",0)
	duo.links=record.get("links",0)
	duo.healed=record.get("healed",0.)
	for key in record.get("radio",[]): calls.seen[key]=true
	calls.peak=record.get("peak",0)

func departure_destination():
	if mission>=3:return sky.flight_start
	var destination = sky.runway+Vector3(0,3350,-1490)
	destination.y = 4010 if mission<2 else 3440
	if mission==0: destination.z=0.
	return destination

func skip():
	if not cut: return
	if cut=="vault" and air.vault:air.vault.resume()
	if cut=="rival":rival.reel.end()
	rejoin=1. if cut_left<=0. and cut!="takeoff" else 0.
	if cut_left>0. and cinema_rig.reel:
		# An interrupted introduction must not queue its caption behind
		# the first tactical line of the encounter.
		var retry=host.checkpoint and sound.current=="retry"
		sound.silence()
		if retry: sound.say("retry")
	cinema_rig.clear(self)
	if mission==1 and cut=="kill": ridge_fall.clear(self)
	if ace_fall.active: ace_fall.clear(self)
	if cut=="kill" and bastion.lost: bastion.cast_visible(self,true)
	if down:
		host.end(victory,reason)
		return
	if cut=="takeoff":
		if mission==0:sky.open_port(host.start_at<3)
		pos = departure_destination()
		# The launch portrait runs on its own +17 s clock. In flight the
		# body, sleeves, broom and casting wheel all follow the sortie.
		pilot.time=duo.simulation_time
		magic.clock=duo.simulation_time
		pilot.seal=1.
		if mission==2: pos = sky.bell_start if host.bells and host.airspace==6 else sky.skim_start if host.skim else sky.flight_start
		if mission==2 and host.airspace==5 and not gates:
			gates=preload("res://flight/lake_route.gd").new()
			add_child(gates)
			gates.setup(self)
		if mission==1 and not host.route: ridge.acquire(self)
		hero.position = pos
		hero.basis = Basis(Vector3.RIGHT,-.056) if mission!=2 else Compass.attitude(-.96) if host.bells and host.airspace==6 else Basis.IDENTITY
		duo.offset=Aircraft.pod_position(host.plane)
		duo.pod_rotation=hero.basis
		pilot.position=hero.to_global(duo.offset)
		pilot.basis=hero.basis
		rider.basis=hero.basis
		front = -hero.basis.z
		up = hero.basis.y
		speed = duo.CRUISE[host.plane]
		velocity = Vector3.FORWARD*speed if mission==0 else front*speed
		if telemetry:
			control.reset(self)
			telemetry.sample(self,time)
			release_commands()
		for i in friends.size():
			var slot=friends[i].site
			friends[i].pos = pos+WING[slot/2]*Vector3(-1 if slot%2==0 else 1,1,1)
			friends[i].vel = velocity
		if mission!=2: orders.setup(self)
		if mission==3:ferry.enter(self)
		if mission==4:solstice.enter(self)
		if record_mode=="short":drill.enter(self,0)
		elif mission==0 and host.start_at==0: air_entry(0)
		if departure:
			departure.finish(self)
			departure = null
			camera_reset = true
			camera_view(0.)
		announced("ENGAGE    /    "+host.MISSIONS[mission])
	invulnerable = maxf(invulnerable,1.65)
	camera_reset = true
	cut = ""
	cut_left = 0.0
	if mission==1 and ridge.express.state==ridge.express.Phase.ENTRY:ridge.express.depart(self)

func advance_protection(dt:float):
	# At 30/60/120 Hz, repeated subtraction of dt from .10 can leave
	# a tiny positive remainder. A hit at the boundary must count.
	invulnerable-=dt
	if invulnerable<.000001:invulnerable=0.

func tick(dt):
	if cards.won>=0:cards.earned_age+=dt
	if cut:
		fairies.conceal()
		cards.stop()
		clear_options()
		monitor.reset()
		if deck_view.observer:deck_view.observer.sleep()
	verdict.advance(self,dt)
	fx.begin()
	sky.tick(dt,pos,phase)
	if cut:
		aegis.clear()
		if pass_chimes:pass_chimes.hide()
		if soot.tracks:soot.clear()
		if wing_wreck.visible or wing_wreck.items or wing_wreck.flashes:wing_wreck.clear()
		sound.wing.stop()
		sound.motor.stop()
		sound.chant.stop()
		airload.reset()
		if pass_cam.active:
			pass_cam.cancel()
			sound.observer.stop()
		sigil.update(self,dt)
		if echoes.source:echoes.clear()
		portal.update(self,dt)
		wake.hide()
		vortices.reset()
		droplets.hide()
		wake.last=-1.
		wake.count=0
		cinema(dt)
		if hero.wear:hero.wear.advance(self)
		fx.finish(dt)
		return
	# The transfer starts the slow-motion interval. Read the switch before
	# scaling this frame so a controller and an immediate call share the
	# same initial pose, velocity and cooldown tick.
	var leaving:=egress.ready(self)
	if not leaving and not bastion.lost and Input.is_action_just_pressed("deploy") and detach<=0 and return_t<=0:
		transfer()
	time += dt
	foreshadow.advance(self,dt)
	if time>next_adjust and host.auto_quality:
		cadence += dt
		cadence_frames += 1
		if cadence>1.4:
			var fps = cadence_frames/cadence
			var viewport = get_viewport()
			var cap = [.66,.85,1.0][host.quality]
			var change = -.07 if fps<42 else .035 if fps>57 else 0.0
			viewport.scaling_3d_scale = clampf(viewport.scaling_3d_scale+change,.60,cap)
			cadence_frames = 0
			cadence = 0
			next_adjust = time+1.1
	var real=dt
	rider.advance_time(real)
	chant_glare=maxf(0.,chant_glare-2.48*real)
	duo.slow=maxf(0.,duo.slow-real)
	if duo.slow>0: dt*=.36
	duo.update(self,dt)
	if mission==2 and host.airspace==6:sky._landmarks.sync_train(duo.simulation_time)
	advance_protection(dt)
	recovery -= dt
	dash -= dt
	if not human:rider.rest(dt)
	message_time -= dt
	hit_time -= dt
	shake = maxf(0,shake-(real*1.93 if human and time-incantation_time<.3 else dt))
	if not leaving:commands(real)
	var previous_heading = planar(front)
	airload.crossed=false
	if human or detach>0. or return_t>0. or duo.recall:airload.reset()
	if leaving:egress.advance(self,dt,real)
	elif duo.recall: duo.meet(self,real)
	elif human: fly_pilot(dt,real)
	else: fly_jet(dt)
	if phase==6 and mission==0 and not duo.recall: bastion.deflect(self)
	heading_rate = previous_heading.signed_angle_to(planar(front),UP)/maxf(dt,.0001)
	if telemetry and (human or duo.recall):
		telemetry.controls(self,time,Vector3.ZERO,0.,false,true)
		telemetry.sample(self,time)
	if not leaving:clearance.update(self)
	if gates:gates.advance(self,dt)
	animate_pair(dt,real)
	if mission==0: squad.update(self,dt)
	actors(dt)
	if not leaving:fairies.advance(self,dt)
	if mission==0:special_attack.advance(self,dt)
	vapour.advance(self,dt)
	if not leaving:
		attack(dt)
		cards.advance(self,dt)
		projectile_tick(dt)
		sigil.update(self,dt)
	if mission==0:echoes.advance(self,dt)
	if not cut: progress(dt,real)
	if not cut:rival.advance(self,dt)
	flourish.advance(self,dt)
	verdict.sync(self)
	plumes.advance(self,dt)
	wake.advance(self)
	if mission==1 and not cut: ridge.render(self,dt)
	calls.tick(self,dt)
	if mission==0 and air.vault and (cut=="vault" or cut=="kill" and air.vault.shattered):
		air.vault.shot(self,.0)
	else:camera_view(real)
	monitor.update(self,real)
	deck_view.advance(self,real)
	aegis.update(self)
	if hero.wear:hero.wear.advance(self)
	vortices.advance(self,dt)
	droplets.advance(self)
	if pass_chimes:pass_chimes.advance(self)
	if mission!=2:
		wing_wreck.advance(self,dt)
		soot.advance(self)
		sound.wing.update(self,real)
	portal.update(self,dt)
	fx.finish(dt)
	sound.observer.update(sound,self,pass_cam,real)
	sound.flight(self,real)

func cinema(dt):
	cut_left -= dt
	if mission==0 and air.vault and (cut=="vault" or cut=="kill" and air.vault.shattered):
		air.vault.shot(self,dt)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if cut=="rival":
		rival.reel.sample(self,dt)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if mission==1 and cut=="heron":
		ridge.express.coach.shot(self,clampf(1.-cut_left/cut_duration,0.,1.))
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if mission==1 and cut=="raiju":
		ridge.storm.cinema(self)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if mission==4 and cut in ["sunbird","corona","final"]:
		solstice.cinema(self,dt)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if mission==3 and cut in ["polar","final"]:
		ferry.cinema(self,dt)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if cut=="final" and victory:
		homeflight.sample(self,dt)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2:skip()
		return
	if cut=="kill" and mission==1 and not ace_fall.active:
		ridge_fall.sample(self,dt)
		if cut_left<=0. or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2: skip()
		return
	if cut=="kill" and (ace_fall.active or phase==6 and bastion.lost):
		if ace_fall.active: ace_fall.sample(self,dt)
		else: bastion.collapse(self,dt)
		if cut_left<=0 or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2: skip()
		return
	if cinema_rig.compose(self,dt):
		if cut_left<=0 or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2: skip()
		return
	var ratio = clampf(1.0-cut_left/cut_duration,0,1)
	var angle = ratio*1.5
	var at = subject
	hero.visible = true
	pilot.visible = true
	var eye = Vector3.ZERO
	if cut=="takeoff":
		var elapsed = minf(cut_duration,cut_duration-cut_left)
		departure.update(self,dt,elapsed)
		if cut_left<=0 or Input.is_action_just_pressed("confirm") and elapsed>.2: skip()
		return
	elif cut=="entry":
		at = subject
		eye = at+Vector3(cos(angle)*22,4+sin(angle)*4,sin(angle)*23+11)
	elif cut=="fort":
		eye = at+Vector3(sin(angle-.75)*620,160-ratio*190,829-ratio*142)
	elif cut=="kill":
		eye = at+Vector3(cos(angle)*92,52,sin(angle)*92)
		if ratio<.75 and fx.counter%5==0: fx.burst(at+Vector3(randf_range(-36,36),randf_range(-14,18),randf_range(-31,31)),24)
	else:
		if ratio<.82 and fx.counter%6==0: fx.burst(subject,24)
		at = pos
		eye = at+Vector3(cos(angle)*33,9+ratio*11,sin(angle)*33)
	cam.position = eye
	cam.look_at(at)
	cam.fov = 49 if cut=="fort" else 53
	if cut_left<=0 or Input.is_action_just_pressed("confirm") and cut_duration-cut_left>.2: skip()

func release_commands():
	view_command=false
	view_flyby=false
	view_held=0.
	track_held=0.
	map_open=false
	selecting_surface=false
	view_blocked=Input.is_action_pressed("standard")
	target_blocked=Input.is_action_pressed("select_enemy")

func can_plot()->bool:
	return mission==1 and not cut and not down and not phase_done and not ridge.complete

func plan_requested()->bool:
	if not can_plot():return false
	if Input.is_action_just_pressed("plan"):return true
	return view_held>=.26 and map_open and Input.is_action_pressed("view_pad") and Input.is_action_just_pressed("plan_pad")

func _surface_buttons():
	var left:=Input.is_action_pressed("surface_lb")
	var right:=Input.is_action_pressed("surface_rb")
	if not left and not right:
		selecting_surface=false
		return
	if view_blocked or not Input.is_action_pressed("view_pad") or not can_plot() or left==right:return
	if not Input.is_action_just_pressed("surface_lb" if left else "surface_rb"):return
	view_command=true
	selecting_surface=true
	pass_cam.cancel()
	cycle(false,"aa" if left else "sea")

func commands(dt):
	if Input.is_action_just_pressed("standard"):view_blocked=false
	if Input.is_action_just_pressed("select_enemy"):target_blocked=false
	rival.command(self,dt)
	_surface_buttons()
	var train_input:bool=mission==1 and ridge.express.command(self,dt)
	if Input.is_action_just_pressed("assist_wing") and not train_input:
		rescue.focus(self)
	elif Input.is_action_pressed("standard") and Input.is_action_just_pressed("sp") and rescue.active:
		view_command=true
		rescue.focus(self)
	var chord_pass:bool=Input.is_action_just_pressed("flyby_stick") and (mission==2 or Input.is_action_pressed("standard") or pass_cam.active)
	if chord_pass and Input.is_action_pressed("standard"):
		view_command=true
		view_flyby=true
	if Input.is_action_just_pressed("flyby_key") or chord_pass:pass_cam.toggle(self)
	if pass_cam.active:
		for key in ["primary","second","select_enemy","scope","deploy","cockpit","sp","jam","team","cycle","select_obj","weapons_aa","weapons_sea","assist_wing"]:
			if Input.is_action_pressed(key):
				pass_cam.cancel()
				break
	if Input.is_action_just_pressed("cockpit"): host.cockpit = not host.cockpit
	if Input.is_action_just_pressed("hud_off"): hide_hud = not hide_hud
	if Input.is_action_just_pressed("look_at_enemy") and not chord_pass: tracking = not tracking
	if Input.is_action_just_pressed("cycle"): cycle()
	if Input.is_action_just_pressed("previous_target"):cycle(false,"",-1)
	if Input.is_action_just_pressed("weapons_aa"): cycle(false,"aa")
	if Input.is_action_just_pressed("weapons_sea"): cycle(false,"sea")
	if Input.is_action_pressed("select_enemy") and not target_blocked: track_held += dt
	if Input.is_action_just_released("select_enemy"):
		if track_held<.26 and not target_blocked:
			cycle(false,"",0 if host.pad and stick().length()>.55 else 1)
		track_held = 0
	if Input.is_action_pressed("standard") and not view_blocked: view_held += dt
	if Input.is_action_just_released("standard"):
		if view_held<.26 and not view_command and not view_blocked:
			if human:
				pilot_auto = not pilot_auto
				host.assist = pilot_auto
				announced("角色追踪    "+("ON" if pilot_auto else "OFF"))
			else:
				expert = not host.expert
				host.expert = expert
				control.reset(self)
				announced("EXPERT    /    专家操控" if expert else "STANDARD    /    标准追踪")
		view_held = 0
		view_command = false
		view_flyby=false
	expert = host.expert
	map_open = Input.is_action_pressed("scope") or view_held>=.26 and not view_flyby
	if Input.is_action_just_pressed("select_obj") and not Input.is_action_pressed("standard"): cycle(true)
	for i in 3:
		var chord = Input.is_action_pressed("standard") and Input.is_action_just_pressed(["select_obj","team","jam"][i])
		if chord or Input.is_action_just_pressed(["orders_auto","orders_form","orders_focus"][i]):
			view_command = view_command or chord
			issue_order(i)

func stick():
	if host.device<0: return Vector2.ZERO
	var s = Vector2(Input.get_joy_axis(host.device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(host.device,JOY_AXIS_RIGHT_Y))
	return s if s.length()>.17 else Vector2.ZERO

func planar_length(v):
	return sqrt(v.x*v.x+v.z*v.z)

func fly_jet(dt):
	var roll = Input.get_axis("roll_left","roll_right")
	var pitch = Input.get_axis("pitch_down","pitch_up")
	var yaw = 0. if selecting_surface else Input.get_axis("yaw_left","yaw_right")
	var accel = Input.get_action_raw_strength("speed_up")
	var slow = Input.get_action_raw_strength("brake")
	var level = Input.is_action_pressed("reset_roll") or not selecting_surface and Input.is_action_pressed("yaw_left") and Input.is_action_pressed("yaw_right")
	var high = control.high_g(accel,slow)
	var previous_basis:Basis=hero.basis.orthonormalized()
	var previous_position = pos
	var axes:=Vector3(pitch,yaw,roll)
	var steps:=clampi(ceili(dt*120.-.00001),1,12) if telemetry else 1
	var h:float=dt/steps
	for i in steps:
		control.update(self,h,axes,accel,slow,level)
		pos+=velocity*h
		pos.y=minf(SKY_HEIGHT,pos.y)
		if not (detach>0. or return_t>0. or duo.recall or down):airload.sample(self,h,accel,slow)
		if telemetry:
			var t:float=time-h*(steps-1-i)
			telemetry.controls(self,t,axes,accel-slow,high,level)
			telemetry.sample(self,t)
	hero.position = pos
	gforce = lerpf(gforce,clampf(absf(pitch)*speed/265.0+absf(roll_rate)*.19+(.5 if high else 0),0,1),1-exp(-dt*5))
	clearance.contact(self,previous_position,previous_basis,false)
	if not down and Vector2(pos.x,pos.z).length()>18900:
		announced("RETURN    /    请返回作战空域",.5)
		if Vector2(pos.x,pos.z).length()>22300: ended(false,"已离开作战空域")

func fly_pilot(dt,real):
	detach=maxf(0.,detach-real)
	var previous_position:Vector3=pos
	rider.input(self,dt)
	clearance.contact(self,previous_position,Basis.IDENTITY,true)

func animate_pair(dt,real=-1.):
	if real<0: real=dt
	if not human:
		Aircraft.animate_unit(hero,dt,bank,boost,control.throttle)
	pilot.time+=dt
	duo.stage(self,dt,real)
	Aircraft.pose_pilot(pilot,dt,rider.sample(self,dt))
	magic_visuals(dt)

func magic_visuals(dt):
	pilot.bubble.visible=false
	pilot.glyph.visible=false
	magic.tick(self,dt)

const EYES=preload("res://cockpit/head.gd").EYES
var lean=0.
var load_pitch=0.
var pace=0.
var throttle=0.
var cast_side=0.
var previous_roll
var pass_cam=preload("res://flyby/pass.gd").new()
var deck_view=preload("res://navy/departure.gd").new()
var monitor=preload("res://contacts/monitor.gd").new()
var tracker=preload("res://duet/orbit.gd").new()
var framing=preload("res://duet/framing.gd").new()
const Compass=preload("res://air/motion.gd")

func camera_view(dt):
	var first=camera_reset
	var aspect=cam.get_viewport().get_visible_rect().size.aspect()
	var r=duo.pickup_pose
	var tr=duo.transition(self)
	tracker.advance(self,dt,bastion.escape[0] if bastion.escape else null)
	var free=tracker.free_look
	var k=1. if human else 0.
	var pivot=pos
	var arc=0.
	var pull=0.
	var shoulder=-duo.escort_side
	if detach>0.:
		var elapsed=1.14-detach
		k=smoothstep(.035,.86,elapsed/1.14)
		pivot-=duo.launch_rotation*duo.launch_offset*(1.-k)
		var reveal=smoothstep(.01,.38,elapsed)*(1.-smoothstep(.40,1.11,elapsed))
		arc=reveal*(.34 if host.hud_shake else .16)*shoulder
	elif r:
		k=1.-smoothstep(r.turn-.34,r.duration-.045,tr.elapsed)
	elif tr:
		k=1.-smoothstep(0.,.57,tr.elapsed)
		pull=pow(1.-smoothstep(.6,tr.duration,tr.elapsed),2.)*(1.-k)
		pivot=hero.position.lerp(pilot.position,k)+UP*sin(PI*k)*minf(21.,duo.rescue_from.length()*.093)
	var sweep=sin(PI*k) if tr else 0.
	var flight=(1.-k)*free
	var cruise=duo.CRUISE[host.plane]
	var maximum=control.BOOST[host.plane]
	var fast=clampf((speed-.55*cruise)/(maximum-.55*cruise),0.,1.)
	var ace=not human and expert
	pace=lerpf(pace,0. if human else fast,1.-exp(-dt*3.8))
	lean=lerpf(lean,0. if human else clampf(-roll_rate*.242 if expert else bank*.51,-1.,1.),1.-exp(-dt*(14. if ace else 6.41)))
	load_pitch=lerpf(load_pitch,0. if human else clampf(pitch_rate/1.65+(.0 if expert else absf(bank)*.33),-1.,1.),1.-exp(-dt*5.25))
	var thrust=clampf((speed-cruise)/(maximum-cruise),0.,1.)
	throttle=lerpf(throttle,0. if human else .45*control.throttle+.55*thrust,1.-exp(-dt*5.87))
	var desired=hero.basis
	if human: desired=Compass.attitude(rider.yaw,rider.pitch,rider.lean*.133)
	elif duo.recall: desired=r.b.slerp(Compass.attitude(rider.yaw,rider.pitch,r.bank*.133),k)
	elif not expert: desired=desired*Basis(FWD,-bank*.604)
	if not human and not tr:
		desired=desired*Compass.attitude(-.036*lean*free,-.031*load_pitch*free,(.055 if ace else .253)*lean*free)
	if detach>0.: desired=duo.launch_rotation.slerp(desired,k)
	var orbit=stick() if not human else Vector2.ZERO
	if not host.cockpit and orbit.length()>.12 and not tr:
		desired=desired*Compass.attitude(orbit.x*2.3,-orbit.y*1.05)
	var follow=ace and tr.is_empty()
	if first:
		chase=desired
		camera_reset=false
	elif follow and previous_roll!=null:
		var delta=(previous_roll.inverse()*hero.basis).get_rotation_quaternion()
		chase=chase*Basis(Vector3.BACK,2.*atan2(delta.z,delta.w))
	previous_roll=hero.basis if follow else null
	var damping=13. if tr else 15.4 if human else 17.1
	chase=chase.slerp(desired,1.-exp(-dt*damping)).orthonormalized()
	var boom=tracker.pose(chase,dt,first)*Compass.attitude(-arc,0.,arc*.10)
	lock_cam=tracker.watching
	rejoin=maxf(0.,rejoin-dt*.96)
	var regain:=rejoin*rejoin
	var surge:float=airload.surge*flight if not tr and host.hud_shake and not lock_cam else 0.
	framing.advance(self,dt,tracker.look,lock_cam,aspect)
	var heat=smoothstep(.0,.39,flash) if human and not lock_cam else 0.
	cast_side=lerpf(cast_side,heat,1.-exp(-7.*dt))
	var load_g=control.high if not human else 0.
	var jet=[27.8,26.5,27.5,24.4][host.plane]+pace*1.5+3.1*throttle+1.81*load_g
	var extra=clampf(duo.rescue_from.z+absf(duo.rescue_from.x)*1.53+13.-jet,0.,13.)*pull
	var skim=0. if lock_cam else framing.skim*(1.-k)
	var bias=.062*flight if mission==2 else 0.
	var jolt=shake if host.hud_shake else 0.
	var optical=50.8+4.2*framing.burst+.74*surge+pace*4.5+throttle*8.3+load_g*4.6+absf(load_pitch)*1.43+1.52*kick
	var lens=framing.lens+lerpf(optical,51.3,k)+maxf(0.,1.43-time)*3.5+3.7*sweep+regain*3.
	var shot={
		"dist":framing.z+1.65*framing.burst+1.18*surge+5.6*regain*(1.-.75*k)+4.25*skim+lerpf(jet,6.26,k)+extra+flight*(.63*kick+1.04*absf(load_pitch)),
		"height":framing.y+regain*(1.5-k)+lerpf(8.34,1.52,k)-skim*1.53+extra*.095+1.29*sweep+flight*(.96*pace+.34*load_pitch+.56*load_g),
		"tilt":bias-.041*skim+lerpf(-.136,-.081,k)+.026*pull-.023*sweep+.006*kick*flight,
		"x":framing.x+tr.get("side",0.)*pull*2.5+2.79*cast_side+jolt*.114*sin(time*57.)+sweep*(1.3*shoulder if detach>0. else 2.65)+flight*(1.19*lean-kick_side),
		"yaw":framing.pan-cast_side*.193-sweep*(.053*shoulder if detach>0. else .08)}
	if r: framing.pickup(r,tr.elapsed,aspect,shot,host.hud_shake)
	var view=tracker.frame(shot.dist,shot.height,shot.tilt,lens,aspect)
	var bob=jolt*(.115*sin(time*72.)+.034*sin(time*124.))
	cam.position=pivot+boom*Vector3(shot.x,view.height+bob-view.dist*sin(bias),view.dist+view.height*sin(bias))
	cam.basis=boom*Compass.attitude(shot.yaw+jolt*.005*cos(time*56.),view.tilt+jolt*.006*sin(time*61.))
	cam.fov=view.fov
	if aspect<1.05 and flight>0.:
		var span=.5*Aircraft.wingtip(hero,-1).distance_to(Aircraft.wingtip(hero,1))
		var fit=Aircraft.TIPS[host.plane].z+span/(.815*maxf(.3,aspect)*tan(deg_to_rad(.5*view.fov)))
		cam.translate_object_local(Vector3.BACK*clampf(fit-jet,0.,48.)*(1.-smoothstep(.86,1.05,aspect))*flight*flight)
	if host.lesson: cam.rotate_object_local(Vector3.RIGHT,-.068*flight*smoothstep(.78,1.44,aspect))
	_clear_lens(pivot)
	seat.apply(self,dt,not tr.is_empty(),orbit)
	hero.visible=seat.blend<=.58
	pilot.visible=hero.visible or human
	pass_cam.advance(self,dt,aspect)

func _clear_lens(pivot:Vector3):
	# An occupied camera socket can lie on the safe side of a ridge while
	# the line of sight still crosses it. Retract the arm before a hard cut.
	var eye:Vector3=cam.position
	if minf(eye.y,pivot.y)>2400.:return
	for i in range(1,11):
		var t:=.1*i
		var point:=pivot.lerp(eye,t)
		var gap:float=sky.height_at(point.x,point.z)+.77-point.y
		if gap>8.:
			eye=pivot.lerp(eye,t-.1)
			break
		if gap>0.:eye.y+=gap/t
	cam.position=eye
