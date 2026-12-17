extends Node3D
## Deck-local motion is evaluated from one clock. At 9.4 seconds the nose,
## wing stations and follow camera coincide with the first live flight frame.
const Aircraft = preload("res://aircraft.gd")
const Cabin = preload("res://cockpit.gd")
const Stage = preload("res://departure/stage.gd")
const Lens = preload("res://departure/lens.gd")
const DURATION = 9.4
const RELEASE = 3.5
const LIFT = 6.4
const ACCEL = 278./(2.9*2.9)
const CRUISE = [190.,177.,204.,181.]
const SLOTS = [Vector3(32,2,48),Vector3(74,19,139),Vector3(243,-54,385),Vector3(587,182,732)]
const LENGTH = [21.4,18.31,19.13,15.27]
const NAMES = ["Su-35","F/A-18F","F-14","Rafale"]
var stage = Stage.new()
var lens = Lens.new()
var mixdown = AudioStreamPlayer.new()
var air = 0
var pilot = 0
var seated = false
var inside = false
var seat_mix = false
var elapsed = 0.
var landing = Vector3.ZERO
var stamp
var pulse
var traces = {}
var track_started = false
var sounds = []

func build(g,arrival):
	air = g.host.plane
	pilot = g.host.pilot
	seated = g.host.cockpit
	landing = arrival
	add_child(stage)
	stage.build(g)
	var last = path(DURATION)
	stage.position = arrival-Vector3(0,stage.mounts[0]+last.height,-last.dist)
	stamp = g.pilot.glyph.duplicate()
	stamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stamp)
	pulse = MeshInstance3D.new()
	pulse.mesh = QuadMesh.new()
	pulse.material_override = Aircraft._glow("arrival"+str(pilot),stage.tint)
	add_child(pulse)
	add_child(mixdown)
	for i in 2: sounds.append(load("res://departure/flight%d%d%d.res"%[air,pilot,i]))
	mixdown.volume_db = -1.4
	g.sound.quiet()
	g.cam.near = .09
	for u in g.friends: u.body.visible = false

func _process(_dt):
	if track_started:
		mixdown.stream_paused = get_parent().sound.paused

func _sync(t):
	if not track_started or seat_mix!=inside:
		seat_mix = inside
		mixdown.stream = sounds[int(inside)]
		mixdown.play(t)
		track_started = true
	elif absf(mixdown.get_playback_position()-t)>.16 and t<9.29:
		mixdown.seek(t)

func arc(x,width):
	if x<=0.: return 0.
	if x<width: return x*x*x/(width*width)*(1.-.5*x/width)
	return x-.5*width

func path(t):
	var run = clampf(t-RELEASE,0.,2.9)
	var flight = maxf(0.,t-LIFT)
	var rise = minf(flight,2.46)
	var edge = ACCEL*2.9
	var rate = (CRUISE[air]-edge)/2.46
	var dist = .5*ACCEL*run*run+edge*flight+rate*rise*(flight-.5*rise)
	var pitch = .132*smoothstep(6.04,6.77,t)+.052*smoothstep(6.72,7.42,t)-.24*smoothstep(7.44,9.38,t)
	var height = 2.2*sin(maxf(0.,pitch))+17.4*arc(flight,.49)+10.9*arc(flight-.34,.75)-37.4*arc(flight-1.17,1.83)
	var bank = .24*sin(PI*smoothstep(6.45,9.27,t))
	var thrust = .014+.986*smoothstep(2.46,3.26,t)-smoothstep(7.18,DURATION,t)
	return {"dist":dist, "speed":ACCEL*run+rate*rise,"height":height,"pitch":pitch,"bank":bank,"thrust":thrust}

func update(g,dt,t):
	elapsed = t
	if Input.is_action_just_pressed("cockpit"): seated = not seated
	inside = seated and t>=2.35
	var k = path(t)
	var bob = sin(k.dist*1.8)*.012*smoothstep(0.,45.,k.speed)*(1.-smoothstep(6.23,6.4,t)) if g.host.hud_shake else 0.
	g.pos = stage.position+Vector3(0,stage.mounts[0]+k.height+bob,-k.dist)
	g.hero.position = g.pos
	g.hero.basis = Basis.from_euler(Vector3(k.pitch,0,k.bank))
	g.front = -g.hero.basis.z
	g.up = g.hero.basis.y
	g.bank = k.bank
	g.speed = k.speed
	g.velocity = g.front*g.speed
	g.boost = k.thrust>.68
	g.gforce = .39*lens.bell(t,6.57,.3)
	g.hero.time = t
	g.hero.thrust = k.thrust
	Aircraft.animate_unit(g.hero,0.,g.bank,g.boost)
	for wing in g.hero.wings:
		wing.rotation.y = signf(wing.position.x)*(.39-.38*k.thrust*smoothstep(6.74,8.,t))
	var span = LENGTH[air]/21.4
	var station = g.hero.to_global(Vector3(-3.64,2.04,-3.25*span))
	var core = g.hero.to_global(Aircraft.pod_position(air))+Vector3.UP*.052*sin((t-DURATION)*3.37)
	_rendezvous(g,t,station,core)
	g.magic_visuals(dt)
	g.hero.visible = not inside
	g.pilot.visible = not inside
	stage.update(g,t,k.dist,k.height,k.thrust,inside)
	lens.compose(g,dt,t,stage.position,station,span,k.dist,k.pitch,k.bank,inside)
	if t>6.67: _formation(g,t,dt)
	_sync(t)

func _signal(actor,t):
	var amount = smoothstep(.24,.78,t)*(1.-smoothstep(1.29,1.64,t))
	if amount<=0.: return
	var side = "left" if pilot else "right"
	var sign_ = -1. if pilot else 1.
	var rig = actor.rig
	var joint = actor.joints
	var nod = -.172*lens.bell(t,1.19,.139)
	var head = joint["head"]
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*Quaternion(Vector3.RIGHT,nod))
	var goal = actor.body.transform*rig.get_bone_global_pose(head).origin
	goal += Vector3(sign_*(.163 if pilot else .241),.086-.029*lens.bell(t,1.11,.16) if pilot else .093,-.207 if pilot else -.172)
	var hand = joint[side+"Hand"]
	var from = actor.body.transform*rig.get_bone_global_pose(hand).origin
	Aircraft._reach(actor,side,from.lerp(goal,amount),Vector3(sign_,-.54,.07))
	var target = Vector3(.26,.96,-.23) if pilot else Vector3(-.91,.33,-.24)
	var base = rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis
	var rest = Vector3.RIGHT*sign_
	if joint.has(side+"MiddleProximal"):
		rest = rig.get_bone_rest(joint[side+"MiddleProximal"]).origin.normalized()
	var q = Quaternion(rest,(base.inverse()*actor.body.basis.inverse()*target).normalized())
	rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(q,amount))

func _rendezvous(g,t,station,core):
	var actor = g.pilot
	var fold = smoothstep(1.48,2.22,t)
	var energy = lens.bell(t,2.045,.217)
	var open = 1.-smoothstep(1.66,2.17,t)
	var moving = station.lerp(core,fold)
	moving.y += .064*sin(6.1*t)*(1.-fold)+1.2*sin(fold*PI)
	actor.position = moving
	actor.basis = g.hero.basis
	actor.time = t+17.
	actor.seal = smoothstep(1.58,2.31,t)
	actor.thrust = .25+.6*fold
	actor.context={"night":g.host.night,"pair":false}
	Aircraft.animate_unit(actor,0.,0.,false)
	if t<2.22:
		actor.basis = Basis.from_euler(Vector3(.036+.053*sin(t*3)+fold*.18,.54+.277*t+.18*smoothstep(.34,.88,t)-1.44*fold,-.094+.077*sin(t*2)))
		_signal(actor,t)
		actor.scale = Vector3.ONE*maxf(.015,open)
		actor.bubble.visible = false
		actor.glyph.visible = false
	else:
		actor.thrust = 0.
		actor.scale = Vector3.ONE
	stamp.visible = t<2.33
	pulse.visible = t<2.66
	if not pulse.visible: return
	var bind = smoothstep(1.58,2.31,t)
	stamp.position = station.lerp(core,bind)+Vector3.UP*(-1.03*(1.-bind)+1.1*sin(bind*PI))
	stamp.rotation = Vector3(.09+.16*energy,t*(-.84 if pilot else .84),0.)
	stamp.scale = Vector3.ONE*(1.31+.92*energy)*maxf(.008,1.-smoothstep(2.1,2.33,t))
	pulse.position = moving
	pulse.scale = Vector3.ONE*(.01+energy*6.2)
	for j in 74:
		var a = j*2.39996+t*(1.74+1.31*fold)
		var h = fposmod(j*.618+t*.622,1.)
		var r = (.92+.54*pow(sin(j*73.1),2))*(1.-h*.42)
		var p = moving+Vector3(cos(a)*r,2.2*(h-.39),sin(a)*r)*(.98+.85*energy)
		var tint = Color(stage.tint,sin(h*PI)*(.55+.45*energy)*(1.-smoothstep(2.31,2.66,t)))
		g.fx.orb(p,.04+.024*cos(a),tint)
		if j%3==0 and energy>.04: g.fx.streak(p,core.lerp(p,.41+.49*h),.012,Color(tint,energy*.74))

func _formation(g,t,dt):
	var screen = g.cam.get_viewport().get_visible_rect().size
	var aspect = screen.x/maxf(screen.y,1.)
	for i in g.friends.size():
		var a = g.friends[i]
		var pair = mini(i>>1,3)
		var slot = SLOTS[pair]
		var side = -1. if i%2==0 else 1.
		var bank = 0.
		a.body.visible = true
		if pair==0:
			var u = t-(7.33 if side<0 else 7.91)
			var progress = smoothstep(-.53,1.61,u)
			var z = 52.-102.*(1.-pow(1.-clampf((u+.55)/2.08,0.,1.),2))
			var tall = 1.-smoothstep(.48,1.14,aspect)
			var bend = smoothstep(-.06,.79-.14*tall,u)*(1.-smoothstep(.85,1.89,u))
			var close = smoothstep(8.49,DURATION,t)
			var width = clampf(aspect/1.72,.26,1.11)
			var spread = 19.+(slot.x-19.)*width*progress*(1.-.88*bend)-1.1*tall*bend
			var p = Vector3(side*spread,4.9-1.5*progress+side*.9+bend*(2.35-side*.9),z-(13.3+19.3*tall)*bend)
			a.pos = g.hero.to_global(p).lerp(g.pos+Vector3(side*slot.x,slot.y,-slot.z),close)
			bank = .68*side*(1.-progress)
			a.body.basis = Basis.from_euler(Vector3(.14-.19*progress,-side*.19*(1.-progress),bank)).slerp(Basis.IDENTITY,close)
		else:
			var back = DURATION-t
			var u = minf(1.,back*.25)
			var reach = 136.+42.*pair
			var climb = -32. if pair==2 else 18.
			var sweep = u*u*(2.-u)
			var rate = u*(4.-3.*u)*.25
			a.pos = landing+Vector3(side*(slot.x+reach*sweep),slot.y+climb*sweep,-slot.z+CRUISE[air]*back)
			var yaw = side*atan2(reach*rate,CRUISE[air])
			var pitch = atan2(-climb*rate,Vector2(reach*rate,CRUISE[air]).length())
			bank = -side*.45*sin(PI*smoothstep(0.,1.,u))
			a.body.basis = Basis.from_euler(Vector3(pitch,yaw,bank))
		a.vel = -a.body.basis.z*CRUISE[air]
		Aircraft.animate_unit(a.body,dt,bank,t<8.92)
		if not traces.has(i): traces[i] = []
		var trail = traces[i]
		var point = a.pos+a.body.basis.z*8.
		if not trail or point.distance_to(trail[-1])>9.: trail.append(point)
		if trail.size()>42: trail.pop_front()
		for j in range(1,trail.size()):
			g.fx.streak(trail[j-1],trail[j],.33+(trail.size()-j)*.023,Color(.93,.97,1.,.63*j/trail.size()))

func finish(g):
	mixdown.stop()
	track_started = false
	g.host.cockpit = seated
	g.hero.visible = not seated
	g.pilot.visible = not seated
	g.pilot.scale = Vector3.ONE
	g.pilot.seal = 1.
	g.pilot.thrust = 0.
	g.hero.thrust = 0.
	g.cam.near = .16
	g.cam.fov = 57.2
	g.gforce = 0.
	g.boost = false
	g.bank = 0.
	g.pilot.position = g.hero.to_global(Aircraft.pod_position(air))
	g.pilot.basis = g.hero.basis
	for a in g.friends:
		a.body.visible = true
		a.body.basis = Basis.IDENTITY
	g.animate_pair(.0)
	visible = false
	queue_free()

func draw_ui(ui,g):
	var t = elapsed
	if inside: Cabin.draw_seat(ui,g)
	var iris = smoothstep(8.86,9.4,t)
	var alpha = 1.-smoothstep(9.1,9.4,t)
	var top = -72.*iris
	var dark = Color("020914")
	var accent = Color("ffda89") if pilot else Color("ff92ac")
	ui.box(0,top,1600,72,dark)
	ui.box(0,828-top,1600,72,dark)
	ui.accent(62,44+top,"D E C K    0 7         /         妖怪之山",accent)
	ui.txt(1532,44+top,"START   暂停      /      A   跳过" if g.host.pad else "ESC    暂停        /        ENTER    跳过",17,ui.MIST,true,2)
	ui.box(0,826-top,1600*t/DURATION,3,accent)
	var note = "搭档就位" if t<1.94 else ("仪表通电" if inside else "起飞准备") if t<RELEASE else "离舰滑跑" if t<LIFT else "编队爬升"
	ui.txt(62,873-top,note,23,ui.WHITE,true)
	ui.txt(210,873-top,"N     "+("切至舱外" if seated else "切至座舱"),18,ui.MIST)
	if t>3.55 and not inside: ui.txt(1532,874-top,"%d  km/h"%roundi(g.speed*3.6),24,accent,true,2)
	var intro = smoothstep(.12,.47,t)*(1.-smoothstep(1.76,2.29,t))
	var reveal = smoothstep(6.79,7.47,t)*(1.-smoothstep(8.99,9.33,t))
	ui.shadowed = true
	if intro>0.:
		var x = 87.-42.*(1.-intro)
		ui.draw_texture_rect(ui.CREST[pilot],Rect2(x,651,114,114),false,Color(Color.WHITE,intro))
		ui.txt(x+134,694,"FALCON    /    "+("KIRISAME MARISA" if pilot else "HAKUREI REIMU"),17,Color(accent,intro),true)
		ui.txt(x+134,744,("雾雨魔理沙" if pilot else "博丽灵梦")+"   ×   "+NAMES[air],35,Color(ui.WHITE,intro),true)
	if reveal>0.:
		var x = 1510.+42.*(1.-reveal)
		ui.txt(x,164,"MISSION    04     /     ECLIPSE RUN" if g.mission==4 else "MISSION    03     /     NIGHT FERRY" if g.mission==3 else "MISSION    02     /     SUMMIT SIEGE" if g.mission else "TRAINING     /     INTERCEPT" if g.training_active() else "MISSION    01     /     INTERCEPT",19,Color(accent,reveal),true,2)
		ui.txt(x,229,"日蚀追猎" if g.mission==4 else "极夜渡航" if g.mission==3 else "群山总攻" if g.mission else "短程演练" if g.training_active() else "云上截击",48,Color(ui.WHITE,reveal),true,2)
	ui.shadowed = false
	if alpha>0.: ui.radio(870)
