extends Node
# One sortie, held in memory. Only an explicit Save writes to user://photos.
const Reprise=preload("res://flightlog/reprise.gd")
const FILM_ANGLE:=Vector2(2.53,.21)
const LENGTHS:=[21.4,18.1,19.1,15.45]
var film:Reprise
var before_film:Dictionary={}
var film_focus:=0.
var film_subject:=Vector3.ZERO
const WingTable=preload("res://flightlog/wing_table.gd")
const WingReview=preload("res://hud/wing_review.gd")
const WING_ANGLE=Vector2(2.19,.48)
var wing_table:WingTable
var before_wings:Dictionary={}
var losses:Dictionary={}
var recorded_losses:=0
var cut_waiting:=false
const CombatTape = preload("res://flightlog/tape.gd")
const CombatView = preload("res://flightlog/projector.gd")
var combat_log:CombatTape
var replay_fx:CombatView
const Contacts = preload("res://contacts/models.gd")
const Magic = preload("res://magic/duet.gd")
const Aircraft = preload("res://aircraft.gd")
const Posture = preload("res://duet/record.gd")
const Portal = preload("res://duet/portal.gd")
var photo_folder := "user://photos"
const BLUE := Color("70dfff")
const PINK := Color("ff91be")
const GOLD := Color("ffdb91")
const WHITE := Color("f0f8ff")
const MUTED := Color("9ab7cb")
const INK := Color("071930ed")
const RULE := Color("6092b457")
const LENSES := ["原景", "前侧", "追影", "翼涡", "向阳", "俯瞰", "远景", "映水", "正侧", "斜后", "雪峰"]
const RATIOS := [0.0, 16.0 / 9, 2.39, 1.0]
const SETTINGS := ["对象", "机位", "视野", "景深", "曝光", "色调", "画幅"]
const RATES := [.5, 1.0, 2.0, 4.0, 8.0, 16.0]
const TraceReview=preload("res://hud/trace_review.gd")
const CHARTS:=["高度","速度","滚转","俯仰","转弯率","升降率"]
const TRACK_ANGLE:=Vector2(.78,.60)
const PLOT := Rect2(92,666,1416,102)
const THUMB := 152.0

class Sample:
	var sim_clock:float
	var change:=0
	var focus_weight:=0.
	var axis:=Basis.IDENTITY
	var cut_:bool
	var hp:float
	var t: float
	var jet: Transform3D
	var partner: Transform3D
	var pod: Transform3D
	var posture: Posture
	var portal: Portal.Cue
	var climate: Vector4
	var cover: float
	var spell: float
	var ribbon: Array
	var jets: Dictionary
	var human: bool
	var motion: Vector3
	var pilot_time: float
	var pose: Vector4
	var weather: Vector2
	var effects: Vector4
	var link: Vector4
	var gesture: Vector4
	var fold: Vector2
	var magic_clock: float
	var wheel:Vector4
	var skill:float
	var velocity: Vector3
	var fittings := 0
	var high_g:float
	var section:int
	var stats: PackedFloat32Array
	var position: Vector3

var host
var game
var history: Array[Sample] = []
var events := []
var photos := []
# Static appearance is keyed by the original slot, never the survivor index.
class Identity:
	var label:String
	var kind:String
	var index:int
	var ally:bool
	var site:int
	var phase:int
	var health:float
	var first:float
	var last:float

var squad := {}
var replay_magic
var replay_portal: Portal
var magic_state := {}
var paint_id := 0
var replay_mounts := []
var last_cut := ""
var captured_cut := false
var last_frame := -1.0
var last_phase := -1
var last_form := false
var done := false
var capture
var shot_cam
var waiting := false
var generation := 0
var mode := ""
var previous := ""
var previous_choice := 0
var opened := -1
var notice := ""
var notice_time := 0.
var camera: Camera3D
var original := {}
var weather := Vector2.ZERO
var hidden := false
var grid := false
var subjects := []
var focus := 0
var field := 1
var lens := 0
var exposure := 0
var tone := 0
var depth := 0
var aspect := 0
var twilight := false
var zoom := 1.
var orbit := Vector2.ZERO
var tilt := 0.
var pan := Vector2.ZERO
var fov := 52.
var untouched := true
var cursor := 0.
var running := false
var rate := 1
var chart := 0
var detail := false
var follow := 0
var selected := 0
var copied: Node3D
var replicas := {}
var current_print := 0
var raw := false
var saving_card := false
var drag := ""
var left_trigger := false
var right_trigger := false
var from_print := false
var receiver
var bay_subject: Node3D
var scenic:=preload("res://album/scenic.gd").new()

# The two fairy contacts keep a negative sortie slot. Their unfolded rig,
# casting hand and return trail are independent of aircraft throttle.
const Fairy=preload("res://shade/avatar.gd")
const FairyPattern=preload("res://shade/pattern.gd")

class FairyCast extends Node3D:
	var fx:=preload("res://effects.gd").new()
	var pattern:=FairyPattern.new()
	var cam:Camera3D
	var world

	func _ready():
		add_child(fx)

	func clear_path(a:Vector3,b:Vector3)->bool:
		return world.clear_path(a,b)

	# Only the visual routines run on seek. No contacts, combat tick, or
	# voice cues can be triggered by scrubbing a recorded spell.
	func draw(avatar:Fairy,one:Dictionary,two:Dictionary,w:float):
		visible=true
		pattern._art.hide_cast()
		if not two:two=one
		for key in one:
			if key in ["visible","fired"]:pattern.set(key,one[key])
			elif one[key] is Vector3:pattern.set(key,one[key].lerp(two[key],w))
			else:pattern.set(key,lerpf(one[key],two[key],w))
		fx.begin()
		fx._clock=avatar.clock
		var caster:={"pos":avatar.position}
		if avatar.index==0:pattern._art.paper(self,caster,pattern)
		else:pattern._art.stars(self,caster,pattern)
		fx.finish(.0)

var fairy_cast:FairyCast

func _traffic()->Array:
	var contacts:Array=game.friends+game.enemies
	# Recall removes the target immediately, but the visible flight home
	# lasts another second. Never add it back to the live target list.
	var f=game.fairies
	if f.returning and f.actor and is_instance_valid(f.actor.body) and not f.actor.body.is_queued_for_deletion():
		contacts.append(f.actor)
	return contacts

func _fairy_sample(u)->Array:
	var avatar:Fairy=u.body
	var spell:={}
	var p=game.fairies.pattern
	if p.id>=0 and not p.done and not game.fairies.returning:
		for key in ["age","power","fired","center","facing","side","up","gap","beam","tip","radius","visible"]:
			spell[key]=p.get(key)
	return [avatar.transform,u.hp,avatar.clock,avatar.focus,avatar.lean,u.vel.length(),avatar._open,
		avatar._path.duplicate(),avatar._times.duplicate(),spell,game.fairies.returning]

func _restore_fairy(avatar:Fairy,one:Array,two:Array,w:float):
	avatar.clock=lerpf(one[2],two[2],w)
	avatar.focus=lerpf(one[3],two[3],w)
	avatar.lean=lerpf(one[4],two[4],w)
	avatar._path.assign(one[7])
	avatar._times.assign(one[8])
	avatar.pose(.0,avatar.lean,avatar.focus,lerpf(one[6],two[6],w))

func photo_hint(g)->String:
	return scenic.hint(g)

func _scenic_lens()->bool:
	return mode=="photo" and scenic.handles(self)

func _cycle_lens(step:int):
	var order:=[0,1,8,9,5,3,6,4,scenic.SHADOW]
	if scenic.snowy(self):order.insert(1,scenic.SUMMIT)
	if focus==0 and scenic.over_water(game):order.append(scenic.WATER)
	lens=order[posmod(order.find(lens)+step,order.size())]
	_preset()

func _focus_lens():
	if (lens==scenic.WATER and focus!=0) or (lens==scenic.SUMMIT and not scenic.snowy(self)):lens=0
	if _scenic_lens() or lens==0:_preset()
	untouched=lens==0 and focus==0



func setup(app):
	host = app


func reset():
	if combat_log:
		combat_log.detach()
		combat_log=null
	generation += 1
	if mode:
		_restore()
	mode = ""
	history.clear()
	events.clear()
	photos.clear()
	squad.clear()
	losses.clear()
	recorded_losses=0
	cut_waiting=false
	subjects.clear()
	last_frame = -1.
	last_phase = -1
	last_form = false
	last_cut = ""
	current_print = 0
	waiting = false
	saving_card = false
	done = false
	game = null
	if is_instance_valid(capture):
		capture.queue_free()
	capture = null


func start(sortie):
	reset()
	game = sortie
	if game.mission!=2:
		combat_log=CombatTape.new()
		combat_log.attach(game)
	paint_id = Aircraft.finish(host.livery,host.plane,host.pilot)


func _stamp(t: float) -> String:
	return "%02d:%02d" % [int(t) / 60, int(t) % 60]


func _mark(label, important := false):
	events.append([game.time, label, important])
	_request_photo(label)


func record(_dt):
	if not game or done or mode:
		return
	if combat_log: combat_log.sample(game)
	var hit:bool=game.wing_losses.size()>recorded_losses
	if game.cut:
		if hit:_capture(true)
		cut_waiting=true
		# Record the damage frame once. The end movie freezes simulation
		# time, so its orbit must not overwrite the pilot's last view.
		if game.cut!=last_cut and game.cut=="final" and not game.victory and game.time>last_frame+.0001:
			_capture(true)
		if game.cut != last_cut:
			last_cut = game.cut
			captured_cut = false
			if game.cut == "kill":
				events.append([game.time,game.caption.get_slice("/",0).strip_edges() + "  击破",true])
		# Wait for the cinematic camera to settle before taking its still.
		var home:bool=game.cut=="final" and game.victory
		if game.cut_duration - game.cut_left >= (2.4 if home else .65) and not captured_cut:
			if game.cut in ["entry", "fort", "takeoff", "final", "kill"]:
				_request_photo("编队返航" if home else game.caption.get_slice("/",0).strip_edges())
			captured_cut = true
		return
	last_cut = ""
	if game.gates and game.gates.pending:
		var gate:Dictionary=game.gates.pending
		game.gates.pending={}
		events.append([gate.at,"穿越鸟居 · "+gate.name,true,gate])
		_capture(true)
	else:
		_capture(hit or (not history.is_empty() and game.health<history.back().hp-.001))

func _capture(force:bool):
	var changed: bool = last_form != game.human
	var section:int=game.drill.index if game.training_active() else game.phase
	var step := .033 if game.detach > 0 or game.return_t > 0 else .033 if game.dash_time>0. else .066 if game.human else .099
	if not force and not changed and section == last_phase and game.time - last_frame < step:
		return
	var s := Sample.new()
	s.t = game.time
	s.sim_clock=game.duo.simulation_time
	s.cut_=cut_waiting or (not history.is_empty() and section!=last_phase)
	s.section=section
	cut_waiting=false
	s.hp=game.health
	s.jet = game.hero.transform
	s.partner = game.pilot.transform
	s.axis=game.rider.basis.orthonormalized()
	var passage:Dictionary=game.duo.transition(game)
	s.focus_weight=float(game.human)
	if passage:
		if passage.forced:
			s.change=-2
			s.focus_weight=0.
		elif passage.kind=="detach":
			s.change=1
			s.focus_weight=smoothstep(.15,.90,passage.elapsed/passage.duration)
		elif passage.recall:
			s.change=-1
			s.focus_weight=1.-smoothstep(passage.recall.turn-.34,passage.recall.duration-.045,passage.elapsed)
	s.pod = Transform3D(game.duo.pod_rotation, game.duo.offset)
	if game.pilot.body.visible:
		s.posture = Posture.new(game.pilot)
	s.portal = game.portal.capture()
	s.spell = game.pilot.spell
	s.climate = game.sky._weather
	s.cover = game.sky.lane.cover
	# One immutable head sample suffices; only the last .34s are used on seek.
	if game.magic.silk.history:
		s.ribbon = game.magic.silk.history[0]
	s.human = game.human
	s.position = game.pos
	s.motion = Vector3(game.hero.time, game.hero.thrust, game.hero.turn)
	s.pilot_time = game.pilot.time
	s.pose = Vector4(game.pilot.turn, game.pilot.thrust, game.pilot.seal, game.pilot.cast)
	s.weather = Vector2(game.sky._wind, game.sky._dusk)
	# Do not join opposite sides of a recall, a cinematic or a stage jump.
	# Heading is undefined near vertical flight and during a hover.
	var turn:=0.
	var v:Vector3=game.velocity
	if history:
		var prior:Sample=history.back()
		var dt:=maxf(0.,s.t-prior.t)
		var reach:=12.+1.6*dt*maxf(v.length(),prior.velocity.length())
		s.cut_=s.cut_ or s.position.distance_squared_to(prior.position)>reach*reach
		if not s.cut_ and not changed and dt>.00001:
			var p:=Vector2(-prior.velocity.z,prior.velocity.x)
			var q:=Vector2(-v.z,v.x)
			if p.length()>maxf(2.,prior.velocity.length()*.045) and q.length()>maxf(2.,v.length()*.045):
				var arc:=p.angle_to(q)
				if absf(arc)<PI*.5:turn=lerpf(prior.stats[4],rad_to_deg(arc)/dt,1.-exp(-dt/.18))
	s.high_g=0. if game.human else game.control.high
	s.stats=PackedFloat32Array([game.pos.y,v.length()*3.6,wrapf(rad_to_deg(game.bank),-180.,180.),rad_to_deg(asin(clampf(game.front.y,-1.,1.))),turn,v.y])
	s.effects = Vector4(game.return_t,game.dash_time,game.invulnerable,game.overdrive)
	s.link=game.magic.link_data
	s.gesture=game.magic.gesture
	s.fold=game.magic.fold
	s.magic_clock = game.magic.clock
	s.wheel=game.magic.wheel
	s.skill=game.magic.skill
	s.velocity = game.velocity
	for i in game.mounts.size():
		if game.mounts[i].visible: s.fittings |= 1<<i
	for u in _traffic():
		if not u.air or not u.alive and u.kind!="FAIRY":
			continue
		s.jets[u.slot] = _fairy_sample(u) if u.kind=="FAIRY" else [u.body.transform, u.hp, u.body.time, u.body.thrust, u.body.turn, u.vel.length()]
		if u.kind=="FALCON":
			s.jets[u.slot].append(game.orders.wing.get(u.site,{}).get("phase","form"))
		if not squad.has(u.slot):
			var identity := Identity.new()
			identity.label = u.name_
			# The compact crow and a full-size bandit share their gameplay kind.
			identity.kind = u.body.role.to_upper() if u.body is Contacts.Flight else u.kind
			identity.index = u.body.index
			identity.ally = u.friend
			identity.site = u.site
			identity.phase = 0 if identity.kind=="BANDIT" else game.phase
			identity.health = u.health
			identity.first = s.t
			squad[u.slot] = identity
		squad[u.slot].last = s.t
	# A loss may occur between the regular samples, even before the first
	# camera frame. Retain immutable event data, never an active aircraft.
	while recorded_losses<game.wing_losses.size():
		var loss:Dictionary=game.wing_losses[recorded_losses].duplicate()
		recorded_losses+=1
		losses[loss.slot]=loss
		if not squad.has(loss.slot):
			var id_card:=Identity.new()
			id_card.label=loss.name_
			id_card.kind="FALCON"
			id_card.ally=true
			id_card.site=loss.i
			id_card.index=loss.model
			id_card.health=100.
			id_card.first=s.t
			squad[loss.slot]=id_card
		squad[loss.slot].last=loss.time
		events.append([loss.time,loss.name_+"  被击落",true,{},loss.slot])
		_request_photo(loss.name_+"  被击落")
	if not history.is_empty():
		for id in history.back().jets:
			if not s.jets.has(id) and squad[id].ally and not losses.has(id):
				_mark(squad[id].label + "  离队")
	history.append(s)
	if last_phase != section:
		_mark(game.drill.task() if game.training_active() else game.OBJECTIVE[game.phase] if game.mission == 0 and game.phase < game.OBJECTIVE.size() else host.MISSIONS[game.mission])
	if changed:
		_mark(host.PARTNERS[host.pilot] + ("  脱离" if game.human else "  归机"))
	last_phase = section
	last_form = game.human
	last_frame = s.t
	# Drop in batches to avoid shifting a long history every frame.
	if s.t - history[0].t > 1805:
		var offset := 0
		while history[offset].t < s.t - 1800:
			offset += 1
		history = history.slice(offset)
		while events and events[0][0] < history[0].t:
			events.pop_front()
		for id in losses.keys():
			if losses[id].time<history[0].t:losses.erase(id)


func finish():
	if done or not game:
		return
	done = true
	if combat_log: combat_log.detach()
	events.append([game.time, game.reason, false])


func _request_photo(label, export_png := false):
	if waiting or DisplayServer.get_name() == "headless" or not game or (not export_png and not host.highlights):
		return
	var source: Camera3D = camera if mode else game.cam
	if not is_instance_valid(source):
		return
	# A one-frame secondary viewport captures the real 3D scene without any
	# CanvasLayer or flashes from hiding the player's HUD.
	if not capture:
		capture = SubViewport.new()
		capture.world_3d = get_viewport().world_3d
		capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(capture)
		shot_cam = Camera3D.new()
		capture.add_child(shot_cam)
		shot_cam.current = true
	waiting = true
	var token := generation
	var t: float = cursor if mode=="trace" else game.time
	var width := 2560 if export_png else 1440
	var viewport_ratio: float = get_viewport().get_visible_rect().size.aspect()
	capture.size = Vector2i(width, roundi(width / viewport_ratio))
	shot_cam.global_transform = source.global_transform
	shot_cam.near = source.near
	shot_cam.far = source.far
	shot_cam.fov = source.fov
	shot_cam.environment = source.environment
	shot_cam.attributes = source.attributes
	capture.render_target_update_mode = SubViewport.UPDATE_ONCE
	var crop: float = RATIOS[aspect] if mode == "photo" else 0.
	await RenderingServer.frame_post_draw
	if token != generation:
		return
	waiting = false
	var img: Image = capture.get_texture().get_image()
	if img == null or img.is_empty():
		return
	if crop > 0:
		var size := img.get_size()
		var w := mini(size.x, roundi(size.y*crop))
		var h := mini(size.y, roundi(size.x/crop))
		img = img.get_region(Rect2i((size.x-w)/2,(size.y-h)/2,w,h))
		if crop == 1.:
			img.resize(1650,1650,Image.INTERPOLATE_LANCZOS)
	if export_png:
		_save(img, label)
		if img.get_width() > 1440:
			img.resize(1440, roundi(1440./img.get_size().aspect()))
	if photos.size() >= 7:
		photos.remove_at(1)
	photos.append([ImageTexture.create_from_image(img), label, t])
	current_print = photos.size()-1


func _save(image: Image, label: String):
	var folder := ProjectSettings.globalize_path(photo_folder)
	var stamp := Time.get_datetime_string_from_system().replace(":","-")
	var filename := "SkyDuet-%s-%s-%d.png" % [label.validate_filename(),stamp,Time.get_ticks_msec()%1000]
	var ok := DirAccess.make_dir_recursive_absolute(folder) == OK and image.save_png(folder.path_join(filename)) == OK
	notice = "已保存  /  O 打开照片文件夹" if ok else "无法写入照片文件夹"
	notice_time = 3.


func open(view: String):
	if mode or not game or view not in ["photo","trace","prints"]:
		return
	if view == "photo" and (game.cut or game.down):
		return
	if view == "trace" and history.is_empty():
		return
	if view=="trace" and not done and not game.cut and game.time>last_frame+.0001:
		_capture(true)
	previous = host.page
	previous_choice = host.choice
	weather = Vector2(game.sky._wind, game.sky._dusk)
	for node in [game.hero, game.pilot, game.fx, game.magic, game.storm_pattern]:
		original[node] = node.visible
	for u in _traffic():
		if u.alive or u.kind=="FAIRY":
			original[u.body] = u.body.visible
	camera = Camera3D.new()
	camera.near = .05
	camera.far = game.cam.far
	camera.transform = game.cam.transform
	camera.fov = game.cam.fov
	camera.environment = game.sky._environment.duplicate()
	camera.attributes = CameraAttributesPractical.new()
	add_child(camera)
	camera.current = true
	host.audio.hold(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	from_print = false
	raw = false
	_set_view(view)


func _radius(subject:Node3D) -> float:
	if subject is Fairy:return 50. if mode=="trace" and not hidden else 35.
	if subject is Contacts.Flight:
		return 37. if subject.civil else 23. if subject.role=="crow" else 46.
	if subject is Aircraft.Unit and subject.index>=4:
		return 21.
	return 14.


func _set_view(view: String):
	mode = view
	host.go(view)
	opened = Engine.get_process_frames()
	hidden = false
	grid = false
	notice_time = 0.
	drag = ""
	zoom = 1.
	pan = Vector2.ZERO
	orbit = Vector2.ZERO
	running = false
	detail = false
	follow = 0
	selected = 0
	rate = 1
	chart = 0
	if mode == "photo":
		subjects = [[game.pilot if game.human else game.hero, host.PARTNERS[host.pilot] if game.human else host.PLANES[host.plane], 1.65 if game.human else 14.]]
		for u in _traffic():
			if (u.alive or u.kind=="FAIRY") and u.air and u != game.target:
				subjects.append([u.body,u.name_,_radius(u.body)])
		if game.target and game.target.alive:
			subjects.append([game.target.body,game.target.name_,_radius(game.target.body) if game.target.air else maxf(14.,game.target.radius)])
		if game.mission==2 and game.sky._area==7 and game.sky.harbor:
			bay_subject=Node3D.new()
			bay_subject.position=Vector3(370.,605.,-4660.)
			add_child(bay_subject)
			subjects.append([bay_subject,"BAY CITY",2400.])
		_reset_photo()
	elif mode == "trace":
		cursor = history.back().t
		rate = 3 if cursor-history[0].t>120. else 1
		orbit = TRACK_ANGLE
		for node in original:
			node.visible = false
	elif mode == "prints":
		if copied:
			copied.visible = false


func _weather(value: Vector2):
	game.sky._wind = value.x
	game.sky._dusk = value.y
	game.sky.tick(0.,game.pos,game.phase)


func _preview_light(night:bool):
	if game.sky._night==night:return
	game.sky.photo_light(night,camera)
	# Only the material changes. Pilot animation, cloth, audio and AI
	# remain at the instant at which the shutter was opened.
	var unit=game.pilot
	if unit.finish_fx:
		unit.finish_fx.update(unit,0.,{"active":true,"quality":host.quality,"night":night,
			"weather":game.sky._weather,"cloud":game.sky._cloud,"cover":game.sky.lane.cover,
			"sigil":game.sigil.active if game.human and not game.cut else {},"shake":host.hud_shake,
			"unfold":1.-unit.seal,"magic":unit.spell,"fire":unit.cast})

func _restore():
	if mode=="photo":_preview_light(host.night)
	if bay_subject:
		bay_subject.queue_free()
		bay_subject=null
	_release_film()
	_drop_formation()
	if receiver:
		receiver.release()
		receiver=null
	for node in original:
		if is_instance_valid(node):
			node.visible = original[node]
	original.clear()
	if mode!="photo":_weather(weather)
	if copied:
		copied.visible = false
		copied.queue_free()
		copied = null
	replicas.clear()
	magic_state.clear()
	replay_mounts.clear()
	replay_magic = null
	replay_portal = null
	replay_fx = null
	fairy_cast=null
	game.cam.current = true
	if game.pass_cam.active: game.pass_cam._expose(game,game.cam.get_viewport().get_visible_rect().size.aspect(),game.cam)
	camera.queue_free()
	camera = null


func close():
	if not mode:
		return
	if mode == "prints" and zoom > 1.:
		zoom = 1.
		pan = Vector2.ZERO
		return
	if mode == "trace" and from_print:
		from_print = false
		_release_film()
		_drop_formation()
		_set_view("prints")
		return
	_restore()
	mode = ""
	host.go(previous,previous_choice)
	host.audio.hold(previous == "pause")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if previous == "play" else Input.MOUSE_MODE_VISIBLE


func _reset_photo():
	focus = 0
	field = 1
	lens = 0
	exposure = 0
	tone = 0
	depth = 4 if _pan_shot() and host.hud_shake and host.quality>0 else 0
	aspect = 0
	twilight=host.night
	_preview_light(host.night)
	_preset()


func _pan_shot() -> bool:
	return mode=="photo" and lens==0 and focus==0 and game.pass_cam.active


func _preset():
	if _scenic_lens():
		scenic.set_lens(self)
		untouched=false
		return
	orbit = Vector2(.0,.2) if lens==0 else Vector2(-1.1,.39) if lens==3 else Vector2(.84,.16)
	zoom = 3.55 if lens==6 else 1.
	fov = game.cam.fov if lens == 0 and focus == 0 else 46.
	tilt = 0.
	pan = Vector2.ZERO
	if _pan_shot(): orbit = Vector2.ZERO
	untouched = lens == 0 and focus == 0


func _orbit_camera(pose: Transform3D, radius: float, person: bool):
	var b := pose.basis.orthonormalized()
	var axes := b * Basis(Vector3.UP,orbit.x) * Basis(Vector3.RIGHT,-orbit.y)
	var center := pose.origin
	if person:
		center -= b.y * (.39 if follow else .13)
	elif follow:
		center -= b.y * 1.2
	center += (axes.x * pan.x + axes.y * pan.y) * radius
	var distance := radius * (2.79 if person else 1.95) * zoom
	var eye := center + axes.z * distance
	eye.y = maxf(eye.y,game.sky.height_at(eye.x,eye.z)+.55)
	camera.position = eye
	var ray := (center-eye).normalized()
	if ray.length_squared() > .98 and absf(ray.dot(axes.y)) < .999:
		camera.look_at(center,axes.y)
		camera.rotate_object_local(Vector3.FORWARD,tilt)


# Orbit the frozen tracking camera about the jet, retaining its off-axis
# composition and roll when the first wheel or stick event arrives.
func _pan_view():
	var base:Transform3D = game.cam.transform
	var rotation := Basis(base.basis.y,orbit.x) * Basis(base.basis.x,-orbit.y)
	var axes := rotation * base.basis
	var offset:Vector3 = rotation * (base.origin-game.pos) * zoom
	var eye:Vector3 = game.pos + offset + (axes.x * pan.x + axes.y * pan.y)*14.
	eye.y = maxf(eye.y,game.sky.height_at(eye.x,eye.z)+.55)
	camera.transform = Transform3D(axes * Basis(Vector3.FORWARD,tilt),eye)


func _photo():
	var entry = subjects[focus]
	var subject = entry[0]
	game.hero.visible = original[game.hero] if untouched else true
	game.pilot.visible = original[game.pilot] if untouched else true
	if not _pan_shot() and depth == 4: depth = 0
	if untouched:
		camera.transform = game.cam.transform
	elif _pan_shot():
		_pan_view()
	elif _scenic_lens():
		scenic.frame(self)
	else:
		_orbit_camera(_view_pose(subject),entry[2],subject == game.pilot)
	if not _scenic_lens():camera.fov = fov
	if lens==scenic.WATER and DisplayServer.get_name()!="headless":
		if not receiver:
			receiver=preload("res://album/receiver.gd").new()
			receiver.attach(self)
		receiver.show()
		receiver.frame(self)
	elif receiver:receiver.hide()
	game.pass_cam.photo(game,camera,depth==4)
	var env := camera.environment
	env.tonemap_exposure = 1.02 * pow(2., exposure * .25)
	env.adjustment_enabled = tone != 0
	env.adjustment_saturation = [1.,1.44,.62,0.][tone]
	env.adjustment_contrast = [1.,1.11,1.14,1.2][tone]
	var attr = camera.attributes
	var distance := camera.position.distance_to(subject.position)
	attr.dof_blur_far_enabled = depth in [1,2,3]
	attr.dof_blur_far_distance = distance + entry[2]*.65
	attr.dof_blur_far_transition = distance * .55
	attr.dof_blur_amount = [0.,.19,.51,.95,0.][depth]


func _adjust(amount: int):
	match field:
		0: focus = posmod(focus + amount,subjects.size())
		1:
			_cycle_lens(amount)
		2: fov = clampf(fov + amount*3,4 if _pan_shot() else 18,85)
		3: depth = posmod(depth+amount,5 if _pan_shot() else 4)
		4: exposure = clampi(exposure+amount,-8,8)
		5: tone = posmod(tone+amount,4)
		6: aspect = posmod(aspect+amount,4)
	if field == 0:
		_focus_lens()


func _index(t: float) -> int:
	var lo := 0
	var hi := history.size()
	while lo + 1 < hi:
		var mid := (lo + hi) / 2
		if history[mid].t <= t:
			lo = mid
		else:
			hi = mid
	return lo


func _seek(t: float):
	cursor = clampf(t, history[0].t, history.back().t)
	running = false


func _jump(step: int):
	var ordered := events.duplicate()
	if step < 0:
		ordered.reverse()
	for mark in ordered:
		if (mark[0] - cursor) * step > .12:
			_seek(mark[0])
			if wing_table and mark.size()>=5:
				selected=mark[4]
				detail=true
			return
	_seek(history[0].t if step < 0 else history.back().t)


func review_view()->Texture2D:
	if not wing_table or DisplayServer.get_name()=="headless":return null
	return wing_table.get_texture()

func _drop_formation():
	if not wing_table:return
	wing_table.render_target_update_mode=SubViewport.UPDATE_DISABLED
	wing_table.queue_free()
	wing_table=null
	before_wings.clear()

func _formation():
	if wing_table:
		for key in before_wings:set(key,before_wings[key])
		_drop_formation()
		if copied:copied.visible=follow!=0
		if follow:_playback()
		return
	if not history:return
	var ids:=WingReview._slots(self)
	ids=ids.filter(func(id):return id and (squad[id].last>=history[0].t or losses.has(id)))
	if not ids:
		_watch(2)
		return
	for prop in ["follow","detail","zoom","orbit","pan","rate","selected","hidden"]:
		before_wings[prop]=get(prop)
	if copied:copied.visible=false
	follow=2
	detail=true
	zoom=1.
	orbit=WING_ANGLE
	pan=Vector2.ZERO
	rate=1
	hidden=false
	if selected not in ids:
		selected=ids[0]
		if losses:selected=losses.keys().back()
		for id in ids:
			if history[_index(cursor)].jets.has(id):
				selected=id
				break
	wing_table=WingTable.new()
	add_child(wing_table)
	wing_table.setup(self)
	_playback()

func select_wing(id:int):
	if not wing_table or not wing_table.jets.has(id):return
	selected=id
	detail=true
	if not history[_index(cursor)].jets.has(id) and losses.has(id):
		_seek(maxf(history[0].t,losses[id].time-3.5))
		running=cursor<losses[id].time
		rate=1
	_playback()

func _release_film():
	if not film:return
	if copied and copied.get_parent()==film:copied.reparent(self,false)
	film.render_target_update_mode=SubViewport.UPDATE_DISABLED
	film.queue_free()
	film=null
	before_film.clear()

func _follow():
	if wing_table:
		for key in before_wings:set(key,before_wings[key])
		_drop_formation()
		if film:
			copied.visible=true
			_playback()
			return
	if film:
		var saved:=before_film.duplicate()
		_release_film()
		for key in saved:set(key,saved[key])
		copied.visible=follow!=0
		if follow:_playback()
		return
	for prop in ["follow","detail","zoom","orbit","pan","rate","selected","hidden"]:
		before_film[prop]=get(prop)
	# Only the interactive log needs a second camera. The battle recorder and
	# the gate effect inspector can still request their own full-scene view.
	follow=0
	_watch(1)
	film=Reprise.new()
	add_child(film)
	film.setup(self)
	copied.reparent(film,false)
	rate=1
	orbit=FILM_ANGLE
	_playback()

func _shoot(a:Sample,b:Sample,u:float):
	# Use the flight axis captured before the body and broom gestures.
	var k:=lerpf(a.focus_weight,b.focus_weight,u)
	match a.change:
		1:k=smoothstep(0.,.60,k)
		-1:k=smoothstep(.035,.52,k)
		-2:k=0.
	var jet:Transform3D=replicas[-1].transform
	var pilot:Vector3=replicas[-2].position
	var separation:=jet.origin.distance_to(pilot)
	var leash:=lerpf(1.,5./maxf(5.,separation),smoothstep(0.,.56,k))
	var pivot:=pilot.lerp(jet.origin,(1.-k)*leash)+Vector3.UP*lerpf(.68,.032,k)
	var aspect_ratio:float=get_viewport().get_visible_rect().size.aspect() if hidden else 1089./464.
	var far_range:float=LENGTHS[host.plane]*1.25*maxf(1.,1.41/aspect_ratio)
	var close_range:float=(4.8 if host.pilot else 4.34)*maxf(1.,.94/aspect_ratio)
	var margin:=6.*k*(1.-k)*(1.-k)*minf(3.,separation*.12)
	var radius:float=(far_range*pow(close_range/far_range,k)+margin)*(1.44 if detail else 1.)*zoom
	var angle:=orbit.x+(PI if detail else 0.)
	var pitch:=orbit.y-.135*k
	var axes:=jet.basis.orthonormalized().slerp(a.axis.slerp(b.axis,u),k)
	var offset:=axes*Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))
	var up:=axes.y
	var right:=up.cross(offset).normalized()
	pivot+=(right*pan.x+offset.cross(right)*pan.y)*radius*.49
	film.cam.transform=Transform3D(Basis.looking_at(-offset,up),pivot+offset*radius)
	film_subject=pivot
	film_focus=k
	film.light(self,lerpf(a.sim_clock,b.sim_clock,u),lerpf(a.weather.y,b.weather.y,u),pivot)

func _watch(type: int):
	if film:_release_film()
	if wing_table:
		_drop_formation()
		follow=0
	if not copied:
		copied = Node3D.new()
		add_child(copied)
		replicas[-1] = Aircraft.make_jet(host.plane,0)
		Aircraft.set_livery(replicas[-1],paint_id)
		replay_mounts.assign(Aircraft.FlightDetail.attach(replicas[-1],host.plane))
		replicas[-2] = Aircraft.make_pilot(host.pilot)
		for unit in replicas.values():
			copied.add_child(unit)
		replay_magic = Magic.new()
		copied.add_child(replay_magic)
		magic_state = {"host":host,"hero":replicas[-1],"pilot":replicas[-2],"cut":"",
			"human":false,"return_t":0.,"invulnerable":0.,"pos":Vector3.ZERO,
			"duo":{"offset":Vector3.ZERO,"pod_rotation":Basis.IDENTITY}}
		replay_magic.build(magic_state)
		replay_portal = Portal.new()
		copied.add_child(replay_portal)
		if combat_log:
			replay_fx=CombatView.new()
			copied.add_child(replay_fx)
	follow = type if follow != type else 0
	copied.visible = follow != 0
	zoom = 1.
	pan = Vector2.ZERO
	orbit = Vector2(.35,.17) if follow else TRACK_ANGLE
	detail = false
	hidden = false
	if follow and before_film.is_empty():
		_playback()


# Recreate the same deployed or folded partner in a separate scene. The
# live sortie, its clock and its scan target remain untouched while seeking.
func _restore_partner(a:Sample,b:Sample,blend:float,pilot,index:int):
	pilot.bubble.visible=false
	pilot.glyph.visible=false
	pilot.spell=lerpf(a.spell,b.spell,blend)
	Posture.restore(pilot,a.posture,b.posture,blend)
	var ray_a:Vector3=a.posture.seal_ray if a.posture else Vector3.ZERO
	var ray_b:Vector3=b.posture.seal_ray if b.posture else Vector3.ZERO
	var light_a:Vector3=a.posture.seal_light if a.posture else Vector3.ZERO
	var light_b:Vector3=b.posture.seal_light if b.posture else Vector3.ZERO
	pilot.finish_fx.update(pilot,0.,{"active":true,"night":host.night,"quality":host.quality,
		"weather":a.climate.lerp(b.climate,blend),"cover":lerpf(a.cover,b.cover,blend),
		"seal_ray":ray_a.lerp(ray_b,blend),"seal_light":light_a.lerp(light_b,blend),"shake":host.hud_shake,
		"cloud":game.sky._cloud,"magic":pilot.spell,"fire":pilot.cast,"power":1.})
	var pod:=a.pod.interpolate_with(b.pod,blend) if blend>0. else a.pod
	magic_state.duo.offset=pod.origin
	magic_state.duo.pod_rotation=pod.basis
	magic_state.pos=a.position.lerp(b.position,blend)
	magic_state.human=a.human
	magic_state.return_t=a.effects.x
	magic_state.invulnerable=a.effects.z
	# The pod's link is a visual state, independent of the sound latch.
	# Interpolate only the growing arc, never the full link/affinity bits.
	replay_magic.link_data=a.link
	if a.link.y==b.link.y:replay_magic.link_data.x=lerpf(a.link.x,b.link.x,blend)
	replay_magic.gesture=a.gesture.lerp(b.gesture,blend)
	replay_magic.fold=a.fold.lerp(b.fold,blend)
	replay_magic.attitude=a.axis.slerp(b.axis,blend)
	replay_magic.clock=lerpf(a.magic_clock,b.magic_clock,blend)
	replay_magic.wheel=a.wheel
	replay_magic.skill=a.skill
	if a.human and b.human:
		replay_magic.wheel=a.wheel.lerp(b.wheel,blend)
		replay_magic.wheel.x=lerp_angle(a.wheel.x,b.wheel.x,blend)
		replay_magic.skill=lerpf(a.skill,b.skill,blend)
	# Rebuild the short strip from recorded world positions. Do not join
	# unrelated points after a jump or vary its shape with the replay speed.
	var silk=replay_magic.silk
	silk.history.clear()
	for k in range(index,-1,-1):
		if k<index and history[k+1].cut_:break
		var row:=history[k].ribbon
		if not row: break
		if row[0]>=replay_magic.clock: continue
		silk.history.append(row)
		if replay_magic.clock-row[0]>=silk.SPAN: break
	replay_magic.tick(magic_state,0.)
	# The original follow camera keeps the mounted pod, with a clear view
	# of the detached partner. Battle replay still includes all live effects.
	if film and pilot.body.visible:replay_magic.pivot.hide()
	if film:replay_portal.hide()
	else:replay_portal.replay(magic_state,a.portal,b.portal,blend,cursor-a.t)


func _view_pose(subject:Node3D)->Transform3D:
	# Flying avatars look down their -Z axis. Frame the face and hands
	# rather than the dorsal crest in the default tracking angle.
	var pose:=subject.transform
	if subject is Fairy:
		pose.basis=pose.basis*Basis(Vector3.UP,PI)
		# Leave space for the graph below and the mission label above.
		if mode=="trace" and not hidden:pose.origin-=pose.basis.y*5.6
	return pose

func _contact(id:int):
	if not replicas.has(id):
		var plane:Identity=squad[id]
		var unit
		if plane.kind=="FAIRY":
			unit=Fairy.new()
			unit.build(plane.index)
		else:unit=Contacts.make(plane.kind,plane.index,plane.ally,plane.site,plane.phase)
		if not unit:
			unit=Aircraft.make_jet(plane.index,1 if plane.ally else 2)
		replicas[id]=unit
		copied.add_child(unit)
	return replicas[id]


func _replay_wake(jet:Contacts.Flight,id:int,frame:int,speed:float):
	var first:=frame
	var lifetime:=1.84 if jet.civil else .73
	while first>0 and cursor-history[first-1].t<lifetime and history[first-1].jets.has(id):
		if history[first].t-history[first-1].t>.25: break
		first-=1
	var path:Array[Transform3D]=[]
	var ages:Array[float]=[]
	for k in range(first,frame+1):
		if cursor-history[k].t<.001: break
		path.append(history[k].jets[id][0])
		ages.append(cursor-history[k].t)
	Contacts.restore_wake(jet,speed,path,ages)


func _playback():
	if wing_table:
		wing_table.sample(self)
		return
	var i := _index(cursor)
	var a := history[i]
	var b := history[mini(i+1,history.size()-1)]
	if b.cut_ or b.t-a.t>.32:b=a
	var blend := clampf((cursor-a.t)/maxf(.001,b.t-a.t),0,1)
	var plane = replicas[-1]
	var pilot = replicas[-2]
	plane.transform = a.jet.interpolate_with(b.jet,blend) if blend>0. else a.jet
	pilot.transform = a.partner.interpolate_with(b.partner,blend) if blend>0. else a.partner
	var m := a.motion.lerp(b.motion,blend)
	var p := a.pose.lerp(b.pose,blend)
	for k in replay_mounts.size():
		replay_mounts[k].visible = bool(a.fittings & (1<<k))
	plane.time = m.x
	plane.thrust = m.y
	plane.turn = m.z
	pilot.time = lerpf(a.pilot_time,b.pilot_time,blend)
	pilot.turn = p.x
	pilot.thrust = p.y
	pilot.seal = p.z
	pilot.cast = p.w
	Aircraft.animate_unit(plane,0,0,false)
	if not film:_weather(a.weather.lerp(b.weather,blend))
	_restore_partner(a,b,blend,pilot,i)
	if replay_fx and not film:
		replay_fx.draw(combat_log,game,cursor,magic_state.pos,pilot.basis,lerpf(a.weather.x,b.weather.x,blend))
	var subject = pilot if a.human else plane
	for id in replicas.keys():
		if id in [-1,-2]:continue
		if not a.jets.has(id):
			replicas[id].visible=false
			replicas[id].queue_free()
			replicas.erase(id)
		else:
			replicas[id].visible=false
	if fairy_cast:fairy_cast.hide()
	if film and replay_fx:replay_fx.hide()
	if film:
		plane.visible=true
		pilot.visible=true
		_shoot(a,b,blend)
		return
	var caster:Fairy
	var first_cast:Dictionary
	var next_cast:Dictionary
	if follow==2:
		for id in a.jets:
			if detail and selected!=id: continue
			var jet=_contact(id)
			jet.visible=true
			var one=a.jets[id]
			var two=b.jets.get(id,one)
			jet.transform=one[0].interpolate_with(two[0],blend) if blend>0. else one[0]
			if jet is Fairy:
				_restore_fairy(jet,one,two,blend)
				if id==selected:subject=jet
				if one[9]:
					caster=jet
					first_cast=one[9]
					next_cast=two[9]
				continue
			jet.time=lerpf(one[2],two[2],blend)
			jet.thrust=lerpf(one[3],two[3],blend)
			jet.turn=lerpf(one[4],two[4],blend)
			Contacts.animate(jet,0.,jet.turn,false)
			if jet is Contacts.Flight:
				_replay_wake(jet,id,i,lerpf(one[5],two[5],blend))
			if id==selected:
				subject=jet
	plane.visible = follow == 1 or not detail or subject == plane or subject == pilot
	pilot.visible = plane.visible
	if not pilot.visible: replay_portal.hide()
	_orbit_camera(_view_pose(subject),1.7 if subject == pilot else _radius(subject),subject == pilot)
	camera.fov = 48.
	if caster:
		if not fairy_cast:
			fairy_cast=FairyCast.new()
			fairy_cast.world=game
			fairy_cast.cam=camera
			copied.add_child(fairy_cast)
		fairy_cast.draw(caster,first_cast,next_cast,blend)


func _ally():
	if wing_table:
		var allies:=WingReview._slots(self)
		var start:=allies.find(selected)
		for k in range(1,9):
			var slot:int=allies[(start+k)%8]
			if WingReview._known(self,history[_index(cursor)],slot):
				select_wing(slot)
				break
		return
	var ids = [0]
	for id in squad:
		if squad[id].last>=history[0].t:
			ids.append(id)
	selected = ids[(ids.find(selected)+1)%ids.size()]
	if not selected or history[_index(cursor)].jets.has(selected):
		return
	var aircraft:Identity=squad[selected]
	_seek(maxf(aircraft.first,aircraft.last-3.5))
	running=true


func _png():
	if mode == "photo":
		_request_photo(subjects[focus][1],true)
	elif mode == "trace" and wing_table:
		if review_view():_save(review_view().get_image(),"Formation")
	elif mode == "trace" and film:
		if DisplayServer.get_name()!="headless":
			var lens=film
			await RenderingServer.frame_post_draw
			if film==lens and is_instance_valid(lens):_save(lens.get_texture().get_image(),"Replay")
	elif mode == "trace" and follow:
		_request_photo("Replay",true)
	elif mode == "prints" and photos and not saving_card:
		if raw:
			_save(photos[current_print][0].get_image(),"Original")
		elif DisplayServer.get_name() != "headless":
			saving_card = true
			var token := generation
			host.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			if token != generation:
				return
			saving_card = false
			var image: Image = get_viewport().get_texture().get_image()
			image.resize(1920,1080,Image.INTERPOLATE_LANCZOS)
			_save(image, "Souvenir")


func _pick_print(step: int):
	if not photos:
		return
	current_print = posmod(current_print+step,photos.size())
	zoom = 1.
	pan = Vector2.ZERO


func _handle(key: int):
	if mode=="trace" and film and not wing_table and hidden and key in [KEY_ESCAPE,KEY_BACKSPACE]:
		hidden=false
		return
	if key in [KEY_ESCAPE,KEY_BACKSPACE] or key == KEY_K and mode == "photo":
		close()
		return
	if key == KEY_O and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(photo_folder)):
		OS.shell_open(ProjectSettings.globalize_path(photo_folder))
		return
	if key == KEY_H:
		if mode == "prints":
			raw = not raw
			zoom = 1.
		else:
			hidden = not hidden
		return
	if mode == "photo":
		match key:
			KEY_LEFT: field = posmod(field-1,7)
			KEY_RIGHT: field = posmod(field+1,7)
			KEY_UP: _adjust(1)
			KEY_DOWN: _adjust(-1)
			KEY_TAB:
				focus = posmod(focus+(-1 if Input.is_key_pressed(KEY_SHIFT) else 1),subjects.size())
				_focus_lens()
			KEY_R: _reset_photo()
			KEY_G: grid = not grid
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _png()
			KEY_V, KEY_T, KEY_F:
				lens = 3 if key == KEY_V else 4 if key == KEY_T else scenic.SUMMIT if scenic.snowy(self) else 6
				field=1
				_preset()
			KEY_L:
				twilight = not twilight
				_preview_light(twilight)
	elif mode == "trace":
		match key:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_P:
				if cursor >= history.back().t:
					cursor = history[0].t
				running = not running
			KEY_LEFT, KEY_A: _seek(cursor-2)
			KEY_RIGHT, KEY_D: _seek(cursor+2)
			KEY_HOME: _seek(history[0].t)
			KEY_END: _seek(history.back().t)
			KEY_COMMA: _seek(cursor-.05)
			KEY_PERIOD: _seek(cursor+.05)
			KEY_UP: rate = posmod(rate+1,RATES.size())
			KEY_DOWN: rate = posmod(rate-1,RATES.size())
			KEY_TAB:
				if wing_table:_ally()
				else:chart = (chart+1)%CHARTS.size()
			KEY_Q: _jump(-1)
			KEY_E: _jump(1)
			KEY_R:
				orbit = WING_ANGLE if wing_table else FILM_ANGLE if film else Vector2(.35,.17) if follow else TRACK_ANGLE
				zoom = 1.
				pan = Vector2.ZERO
			KEY_L: _follow()
			KEY_F: _formation()
			KEY_G: _watch(2)
			KEY_C:
				if follow == 2:
					_ally()
			KEY_V:
				if follow == 1 and not film:
					orbit.x += PI
				else:
					detail = not detail
			KEY_X: _png()
	elif mode == "prints" and photos:
		match key:
			KEY_Q: _pick_print(-1)
			KEY_E: _pick_print(1)
			KEY_X:
				zoom = 2.15 if zoom == 1. else 1.
				pan = Vector2.ZERO
			KEY_R:
				if history:
					from_print = true
					_set_view("trace")
					_seek(photos[current_print][2])
					detail = true
			KEY_ENTER, KEY_KP_ENTER: _png()


func _pad(button: int):
	var keys := {
		JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE,
		JOY_BUTTON_DPAD_DOWN: KEY_DOWN, JOY_BUTTON_DPAD_UP: KEY_UP,
		JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
		JOY_BUTTON_LEFT_SHOULDER: KEY_Q, JOY_BUTTON_RIGHT_SHOULDER: KEY_E,
		JOY_BUTTON_Y: KEY_G if mode == "photo" else KEY_R,
		JOY_BUTTON_X: KEY_H if mode == "photo" else KEY_V if mode == "trace" else KEY_X,
		JOY_BUTTON_BACK: KEY_R if mode == "photo" else KEY_TAB if mode == "trace" else KEY_H,
		JOY_BUTTON_LEFT_STICK: KEY_F if mode == "trace" else KEY_K,
		JOY_BUTTON_RIGHT_STICK: KEY_L if mode == "photo" else KEY_C if follow == 2 else KEY_X
	}
	if keys.has(button):
		_handle(keys[button])


func _mouse(e):
	var point: Vector2 = e.position
	if not e.pressed:
		drag = ""
		return
	if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if mode == "prints":
			_handle(KEY_X)
		else:
			zoom = clampf(zoom*(.89 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.13),.9 if mode=="trace" and not follow else .32,7.)
			untouched = false
		return
	if mode == "prints":
		if not raw and point.y > 713 and point.y < 811:
			var idx := int(floor((point.x-(800.-photos.size()*THUMB*.5))/THUMB))
			if idx>=0 and idx<photos.size():
				_pick_print(idx-current_print)
		elif zoom > 1.:
			drag = "pan"
		else:
			_handle(KEY_X)
	elif mode=="trace" and wing_table and not hidden:
		if WingReview.PLOT.grow(10).has_point(point):
			drag="seek"
			_scrub(point.x)
		elif not WingReview.click(self,point) and WingReview.VIEW.has_point(point):
			drag="orbit"
	elif mode=="trace" and (not follow or film) and not hidden:
		if TraceReview.PLOT.grow(8.).has_point(point):
			drag="seek"
			_scrub(point.x)
		elif not TraceReview.click(self,point) and TraceReview.VIEW.has_point(point):
			if e.double_click:_handle(KEY_R)
			else:drag="orbit"
	elif mode == "trace" and not hidden and PLOT.grow(10).has_point(point):
		drag = "seek"
		_scrub(point.x)
	elif mode == "trace" and not hidden and point.y > 585 and point.y < 655:
		_handle(KEY_TAB)
	elif mode == "photo" and not hidden and point.y>699 and point.y<821:
		field = clampi(floori((point.x-72)/208),0,6)
		_adjust(-1 if e.button_index == MOUSE_BUTTON_RIGHT else 1)
	else:
		drag = "pan" if e.button_index==MOUSE_BUTTON_RIGHT or e.shift_pressed else "orbit"


func _scrub(x: float):
	var plot:Rect2=WingReview.PLOT if wing_table else PLOT if follow and not film else TraceReview.PLOT
	_seek(lerpf(history[0].t,history.back().t,(x-plot.position.x)/plot.size.x))


func _input(e):
	if not mode or not host or host.page != mode or opened == Engine.get_process_frames():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		_handle(e.keycode if e.keycode else e.physical_keycode)
	elif e is InputEventJoypadButton and e.pressed:
		_pad(e.button_index)
	elif e is InputEventMouseButton:
		_mouse(e)
	elif e is InputEventMouseMotion:
		if drag == "seek":
			_scrub(e.position.x)
		elif drag == "orbit":
			if mode=="trace" and film and not wing_table:
				orbit+=e.relative*Vector2(.009,.008)
				orbit.y=clampf(orbit.y,-.37,1.36)
			elif mode=="trace" and not follow:
				orbit+=e.relative*Vector2(.009,.008)
				orbit.y=clampf(orbit.y,.19,PI*.5)
			else: orbit += e.relative * (Vector2(.006,-.006) if _scenic_lens() else Vector2(-.005,.005))
			untouched = false
		elif drag == "pan":
			if _scenic_lens():
				var ratio:float=RATIOS[aspect] if aspect else 16./9.
				pan+=e.relative/Vector2(minf(1600.,900.*ratio),minf(900.,1600./ratio))
			else:pan += e.relative * (Vector2(1,1) if mode == "prints" else Vector2(-.002,.002))
			untouched = false


func _axis(id: int) -> float:
	if host.device < 0:
		return 0.
	var v := Input.get_joy_axis(host.device,id)
	return v if absf(v) > .14 else 0.


func _keys(a: Key, b: Key) -> float:
	return float(Input.is_key_pressed(a))-float(Input.is_key_pressed(b))


func tick(dt):
	if not mode:
		return
	notice_time -= dt
	var left := _axis(JOY_AXIS_TRIGGER_LEFT)
	var right := _axis(JOY_AXIS_TRIGGER_RIGHT)
	var stick := Vector2(_axis(JOY_AXIS_RIGHT_X),-_axis(JOY_AXIS_RIGHT_Y))
	var move := Vector2(_axis(JOY_AXIS_LEFT_X),-_axis(JOY_AXIS_LEFT_Y))
	if mode == "prints":
		if zoom > 1.:
			pan += (Vector2(Input.get_axis("nav_left","nav_right"),Input.get_axis("nav_up","nav_down")) + Vector2(stick.x,-stick.y))*dt*520
			pan = pan.clamp(Vector2(-860,-460),Vector2(860,460))
		return
	if mode == "trace":
		if right>.65 and not right_trigger: _handle(KEY_L)
		if left>.65 and not left_trigger: _handle(KEY_H)
		right_trigger = right > .45
		left_trigger = left > .45
		if running:
			cursor += dt * RATES[rate]
			if cursor >= history.back().t:
				cursor = history.back().t
				running = false
	elif mode == "photo":
		var roll := Input.get_axis("yaw_left","yaw_right")
		stick += Vector2(_keys(KEY_D,KEY_A),_keys(KEY_W,KEY_S))
		var dolly := left-right+_keys(KEY_MINUS,KEY_EQUAL)
		if Input.is_key_pressed(KEY_PLUS):
			dolly -= 1.
		tilt += roll * dt
		zoom = clampf(zoom * exp(dolly*dt*1.25),.32,7.)
		if absf(roll)+absf(dolly) > 0.:
			untouched = false
	if stick.length_squared()+move.length_squared() > .001:
		untouched = false
	if mode=="trace" and not follow:
		orbit+=Vector2(stick.x*2.5,-stick.y*1.9)*dt
		orbit.y=clampf(orbit.y,.19,PI*.5)
		return
	if _scenic_lens():
		orbit+=stick*Vector2(2.2,1.82)*dt
		pan=(pan+Vector2(move.x,-move.y)*dt*.41).clamp(Vector2(-.46,-.46),Vector2(.46,.46))
	else:
		orbit += stick*dt*1.52
		pan += move*dt
	orbit.y = clampf(orbit.y,-1.53,1.53)
	if mode == "photo":
		_photo()
	elif follow:
		if film and not wing_table:orbit.y=clampf(orbit.y,-.37,1.36)
		_playback()


func draw_ui(ui):
	match mode:
		"photo": _photo_ui(ui)
		"trace": _trace_ui(ui)
		"prints": _prints_ui(ui)
	if notice_time > 0 and not saving_card:
		ui.box(520,36,560,48,INK)
		ui.center(68,notice,19,GOLD,true)


func _photo_ui(ui):
	var w := minf(1600.,900.*RATIOS[aspect]) if aspect else 1600.
	var h := minf(900.,1600./RATIOS[aspect]) if aspect else 900.
	var left := (1600.-w)*.5
	var top := (900.-h)*.5
	if left>0:
		ui.box(0,0,left,900,Color.BLACK)
		ui.box(1600.-left,0,left,900,Color.BLACK)
	if top>0:
		ui.box(0,0,1600,top,Color.BLACK)
		ui.box(0,900.-top,1600,top,Color.BLACK)
	if hidden:
		return
	if grid:
		for i in [1,2]:
			var x: float = left+w*i/3.
			var y: float = top+h*i/3.
			ui.bar(Vector2(x,top),Vector2(x,top+h),Color("ffffff60"))
			ui.bar(Vector2(left,y),Vector2(left+w,y),Color("ffffff60"))
	ui.box(72,53,293,55,INK)
	ui.accent(93,86,"P H O T O    /    "+_stamp(game.time),GOLD)
	ui.box(1245,53,282,55,INK)
	ui.txt(1386,87,("月夜" if twilight else "原景") + "     /     " + ("RS  光照" if host.pad else "L  光照"),18,WHITE,true,1)
	var vals := [subjects[focus][1],"掠影" if _pan_shot() else "全湾" if lens==0 and scenic.city(self) else "对月" if lens==4 and twilight else LENSES[lens],"%02d°" % roundi(fov),["全景","轻柔","浅景深","特写","摇摄"][depth],"%+.2f EV" % (exposure*.25),["自然","浓郁","银蓝","黑白"][tone],["原画幅","16 : 9","2.39 : 1","1 : 1"][aspect]]
	for i in SETTINGS.size():
		var active: bool = i == field
		var x := 72+i*208
		ui.box(x,716,205,89,WHITE if active else INK)
		if active: ui.box(x,711,205,5,GOLD)
		ui.txt(x+18,746,SETTINGS[i],16,INK if active else MUTED,true)
		ui.txt(x+18,784,vals[i],17 if str(vals[i]).length()>12 else 21,INK if active else WHITE,true)
		if active: ui.txt(x+187,746,"−    +",15,INK,true,2)
	var snow_key:="F  雪峰    " if scenic.snowy(self) else ""
	ui.footer("双摇杆  取景    LT / RT  远近    十字键  调节    Y  三分线    X  隐藏    View  重置    A  保存    B  返回" if host.pad else snow_key+"拖动  环绕    右键  平移    滚轮  远近    Q E  倾斜    方向键  调节    Tab  换人    G  三分线    H  隐藏    R  重置    Enter  保存    Esc  返回")


func _trace_ui(ui):
	if wing_table:
		if hidden:
			ui.draw_rect(Rect2(0,0,1600,900),Color.BLACK)
			if review_view():ui.draw_texture_rect(review_view(),Rect2(0,109,1600,682),false)
		else:WingReview.show(ui,self)
		return
	if film:
		if hidden:
			if DisplayServer.get_name()!="headless":ui.draw_texture_rect(film.get_texture(),Rect2(0,0,1600,900),false)
		elif DisplayServer.get_name()!="headless":
			TraceReview.show(ui,self,film.get_texture())
		return
	if history.is_empty():
		return
	var index := _index(cursor)
	var s := history[index]
	if not follow:
		TraceReview.show(ui,self)
		return
	if hidden:
		return
	var subject: String = host.PARTNERS[host.pilot] if s.human else host.PLANES[host.plane]
	if follow == 2 and selected:
		subject = squad[selected].label
		if not s.jets.has(selected):
			subject+="   /   未入场" if cursor<squad[selected].first else "   /   离场"
		elif squad[selected].kind=="FAIRY":
			var state:Array=s.jets[selected]
			subject+="   /   归队" if state[10] else "   /   施法" if state[9] else "   /   展翼"
		else:
			subject+="   %d%%"%roundi(s.jets[selected][1]*100./maxf(1.,squad[selected].health))
	if follow and replay_fx: replay_fx.feedback(ui,Rect2(0,0,1600,900),true)
	ui.box(68,42,514,91,INK)
	ui.accent(91,76,["F L I G H T    /    航迹回放","T R A C K    /    本机跟拍","F L I G H T    /    机群跟拍"][follow],GOLD)
	ui.txt(91,112,subject,22,GOLD if follow==2 and selected and not squad[selected].ally else PINK if s.human and follow!=2 else BLUE,true)
	ui.box(1138,42,395,91,INK)
	ui.txt(1509,78,("%s    /    %s" % [_stamp(cursor),_stamp(history.back().t)]),26,WHITE,true,2)
	ui.txt(1509,112,("播放中" if running else "暂停") + "    × " + str(RATES[rate]),18,GOLD,true,2)
	var event := ""
	for item in events:
		if item[0]>cursor+.001:
			break
		event = item[1]
	if event:
		ui.box(591,69,538,41,INK)
		ui.center(97,event,19,WHITE,true)
	ui.box(68,588,1465,214,INK)
	for i in CHARTS.size():
		var x := 92+i*238
		ui.txt(x,623,CHARTS[i],15,GOLD if chart==i else MUTED,true)
		ui.txt(x+207,634,"%0.1f" % s.stats[i],24,WHITE,true,2)
		if chart==i:
			ui.box(x,646,207,3,GOLD)
	_curve(ui)
	if host.pad:
		ui.footer("A  播放    十字键  定位与倍速    LB / RB  事件    View  曲线    RT  跟拍    LS  编队    RS  换机    X  机位    LT  隐藏    B  返回")
	elif follow:
		ui.footer("空格  播放    ← →  定位    , .  微调    ↑ ↓  倍速    Q E  事件    L  航迹    F  友军    G  机群    C  换机    V  机位    H  隐藏    X  保存    Esc  返回")
	else:
		ui.footer("空格  播放    ← →  定位    ↑ ↓  倍速    Tab  曲线    Q E  事件    V  近景    L  本机跟拍    F  友军    G  机群    R  复位    Esc  返回")


func _project(v:Vector3)->Vector2:
	var a:=v.rotated(Vector3.UP,-orbit.x)
	return Vector2(a.x,a.z*sin(orbit.y)-a.y*cos(orbit.y))


func _diamond(ui, point: Vector2, size: float):
	var d := Vector2(size,0)
	var h := Vector2(0,size)
	ui.draw_polyline(PackedVector2Array([point-h,point+d,point+h,point-d,point-h]),GOLD,2.,true)


func _curve(ui):
	var lo := 0.
	var hi := 1.
	var stride := maxi(1,history.size()/950)
	for i in range(0,history.size(),stride):
		var value: float = history[i].stats[chart]
		lo = minf(lo,value)
		hi = maxf(hi,value)
	var begin: float = history[0].t
	var scale_x := PLOT.size.x / maxf(.001, history.back().t-begin)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(0,history.size(),stride):
		var f := history[i]
		var x := (f.t-begin)*scale_x+PLOT.position.x
		var y := remap(f.stats[chart],lo,hi,PLOT.end.y-2,PLOT.position.y+3)
		points.append(Vector2(x,y))
		colors.append(PINK if f.human else BLUE)
	ui.bar(Vector2(PLOT.position.x,PLOT.end.y),PLOT.end,RULE)
	if points.size()>1:
		ui.draw_polyline_colors(points,colors,2,true)
	for mark in events:
		if mark[0]<begin:
			continue
		var p := Vector2(clampf((mark[0]-begin)*scale_x,0,PLOT.size.x)+PLOT.position.x,PLOT.end.y)
		if mark[2]:
			_diamond(ui,p,6.)
		else:
			ui.draw_circle(p,3.5,WHITE)
	var playhead := (cursor-begin)*scale_x + PLOT.position.x
	ui.bar(Vector2(playhead,PLOT.position.y),Vector2(playhead,PLOT.end.y+4),GOLD,2.5)
	ui.draw_circle(Vector2(playhead,PLOT.end.y+4),5.5,GOLD)


func _cover(ui, tex: Texture2D, rect: Rect2):
	var source := tex.get_size()
	var size := rect.size/maxf(rect.size.x/source.x,rect.size.y/source.y)
	ui.draw_texture_rect_region(tex,rect,Rect2((source-size)*.5,size))


func _prints_ui(ui):
	ui.box(0,0,1600,900,Color("041426"))
	if photos.is_empty():
		ui.center(440,"暂无照片" if host.highlights else "已关闭自动拍照",32,WHITE,true)
		ui.footer("Esc / B  返回")
		return
	var item = photos[current_print]
	var tex: Texture2D = item[0]
	if raw or zoom > 1.:
		var size := tex.get_size()*minf(1600./tex.get_width(),900./tex.get_height())*zoom
		ui.draw_texture_rect(tex, Rect2((Vector2(1600,900)-size)*.5+pan, size), false)
		if zoom>1.:
			return
	else:
		var photo := Rect2(75,68,952,600)
		if saving_card:
			photo = Rect2(65,65,978,770)
		_cover(ui,tex,photo)
		ui.box(photo.position.x,photo.end.y-64,photo.size.x,64,Color("041426bc"))
		ui.txt(photo.position.x+22,photo.end.y-23,_stamp(item[2])+"     /     "+str(item[1]),20,WHITE,true)
		var y := 70 if saving_card else 0
		ui.accent(1091,112+y,"S O R T I E    /    A L B U M",GOLD)
		ui.emblem(1282,248+y,262)
		ui.txt(1088,399+y,host.PARTNERS[host.pilot],34,WHITE,true)
		ui.txt(1091,440+y,host.PLANES[host.plane],23,BLUE,true)
		ui.box(1091,475+y,407,2,RULE)
		ui.txt(1091,525+y,"0%d    /    %s" % [game.mission if game.mission>=3 else game.mission+1,host.MISSIONS[game.mission]],24,WHITE,true)
		ui.txt(1091,576+y,"SCORE    %06d" % game.score,29,GOLD,true)
		ui.txt(1091,626+y,"击破   %02d       航时   %s" % [game.kills,_stamp(game.time)],19,MUTED,true)
		if saving_card:
			return
		for i in photos.size():
			var x := 800.-photos.size()*THUMB*.5+i*THUMB
			_cover(ui,photos[i][0],Rect2(x,714,THUMB-8,82))
			if i == current_print:
				ui.box(x,799,THUMB-8,4,GOLD)
	if not saving_card:
		ui.footer("LB / RB  换图    View  原图    X  放大    Y  查看航迹    A  保存    B  返回" if host.pad else "Q E  换图    H  原图或纪念照    X  放大    R  查看航迹    Enter  保存    O  打开目录    Esc  返回")
