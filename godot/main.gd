extends Node3D

const Sound = preload("res://sound.gd")
const Overlay = preload("res://overlay.gd")
const PLANES = ["Su-35","F/A-18F","F-14","Rafale"]
const Rack=preload("res://magic/options/rack.gd")
const SP=Rack.STOCK
var sp_rack:=Rack.new()
var sp_mode:int:
	get:return sp_rack.current(plane)
	set(value):sp_rack.select(plane,value)
var sp_menu=preload("res://magic/options/chooser.gd").new()

func sp_for(index:int)->int:
	return sp_rack.current(index)

func sp_name(index:=-1)->String:
	var frame:int=plane if index<0 else index
	return Rack.title(sp_for(frame),frame)

func sp_cooldown()->float:
	return Rack.cooldown(sp_mode,plane)

const PARTNERS = ["博丽灵梦","雾雨魔理沙"]
const MISSIONS = ["云上截击","群山总攻","自由试飞","极夜渡航","日蚀追猎"]
const TUNES = ["sky","ridge","gate","escort","ridge"]
var profile = "user://skyduet.cfg"
var audio = Sound.new()
var book=preload("res://logbook/book.gd").new()
var rivals=preload("res://rival/ledger.gd").new()
var cards=preload("res://magic/trophies/folio.gd").new()
var intel=preload("res://intel/archive.gd").new()
var campaign=preload("res://campaign/journal.gd").new()
var waves=preload("res://airwaves/archive.gd").new()
var archive_origin:=""
var archive_choice:=0
var short_option:=false
var training:=false
var hud = Overlay.new()
var game
var page = "title"
var choice = 0
var previous = "title"
var plane:int=0:
	set(value):plane=clampi(value,0,PLANES.size()-1)
var pilot = 0
var mission = 0
var expert = true
var roll_preset=1
var assist = true
var cockpit = false
var volume = 8
var quality = 2
var difficulty = 1
var best = [0,0]
var pad = false
var clock = 0.0
var page_time = 0.0
var launch_in = -1.0
var outcome = false
var fail = ""
var device = -1
var stick_hold = 0.0
var album
var hangar
var lesson
var lesson_state={}
var immediate=false
var cover
var auto_pause = true
var night = false
var airspace = 0
var skim = false
var bells = false
var livery = [0,0,0,0,0,0,0,0]
var assault = 0
var recon_site = 3
var legs=preload("res://campaign/legs.gd").new()
var checkpoint = {}
var start_at = 0
var practice = false
var hours = 0.0
var flights = 0
var victories = 0
var tally = 0
# Career counters follow real sorties. A checkpoint's carried scorecard
# remains intact for debriefing and does not add another flight to the log.
var _logged_sortie:=0
var _logged_seconds:=.0
var _logged_kills:=0
var highlights = true
var hud_shake = true
var preview = false
var route = []
var plan_index = 0
var ground_seed = 0
var auto_quality = true
var advice = 0
var bgm = 8
var library=preload("res://soundtrack/listening.gd").new()
var radio_level = 9
var radio_face:=0
var simple_ui:=true
const OPTIONS = ["short_option","plane","pilot","expert","roll_preset","assist","cockpit","quality","volume","best","difficulty","livery","night","airspace","checkpoint","highlights","hud_shake","flights","hours","victories","tally","auto_quality","bgm","radio_level","radio_face","simple_ui"]
const SPACES = ["云海巡航","穿越云隙","绯色晚霞","风暴前沿","金色云顶","雾湖千门","红叶峡谷","海湾新城"]
const RANGE = ["cloud","gap","scarlet","storm","gold","lake","gorge","bay"]
const QUOTA = [77400,22500,7200]
const REGIONS = ["双瀑入口","东港码头","山腰隘口","雪山环湖"]
const RANKS = ["巡游","标准","极限"]
const ITEMS = ["start","ground","ferry","solstice","hangar","drills","guide","settings"]
var clicks = []
var closing = false
var verify_install = false

func _ready():
	get_tree().auto_accept_quit = false
	verify_install = "--verify-install" in OS.get_cmdline_user_args()
	var saved = ConfigFile.new()
	if not verify_install and saved.load(profile)==OK:
		for key in OPTIONS:
			set(key,saved.get_value("player",key,get(key)))
	rivals.read(saved)
	cards.read(saved)
	intel.read(saved.get_value("archive","airframes",{}))
	book.load_data(saved.get_value("archive","records",{}))
	campaign.load_data(book,saved.get_value("archive","objectives",[]))
	roll_preset=clampi(roll_preset,0,2)
	radio_face=clampi(radio_face,0,2)
	sp_rack.read(saved)
	legs.read(saved)
	configure()
	controls()
	add_child(audio)
	audio.host = self
	add_child(waves)
	album = preload("res://album.gd").new()
	add_child(album)
	album.setup(self)
	var canvas = CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.host = self
	Input.joy_connection_changed.connect(_joy_connection)
	for id in Input.get_connected_joypads():
		device = id
		break
	go("title")
	if verify_install:
		await get_tree().create_timer(.9).timeout
		if not closing:
			print("SKY DUET  /  title loaded")
			exit_game()

func _joy_connection(id,connected):
	if connected:
		device = id
	elif id==device:
		device = -1
		for remaining in Input.get_connected_joypads():
			if remaining!=id:
				device=remaining
				break
		pad = false
		if page=="play":
			pause_game()

func configure():
	AudioServer.set_bus_volume_db(0,linear_to_db(volume*.1))
	get_viewport().scaling_3d_scale = [.66,.85,1.0][quality]
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality>0 else Viewport.SCREEN_SPACE_AA_DISABLED
func _bank_flight():
	if not game or game.get_instance_id()!=_logged_sortie:return
	hours+=maxf(.0,game.time-_logged_seconds)
	tally+=maxi(0,game.kills-_logged_kills)
	_logged_seconds=game.time
	_logged_kills=game.kills

func save():
	if verify_install: return
	_bank_flight()
	var cfg = ConfigFile.new()
	for key in OPTIONS:
		cfg.set_value("player",key,get(key))
	if intel.flight.active:cfg.set_value("player","difficulty",intel.stored.difficulty)
	rivals.write(cfg)
	cards.write(cfg)
	sp_rack.write(cfg,plane)
	legs.write(cfg)
	cfg.set_value("archive","records",book.dump_data())
	cfg.set_value("archive","airframes",intel.records)
	cfg.set_value("archive","objectives",campaign.medals)
	book.set_saved(cfg.save(profile)==OK)

func bind(name_,keys=[],buttons=[],axis=-1,sign_=1):
	InputMap.add_action(name_,.16)
	for key in keys:
		var e = InputEventKey.new()
		e.physical_keycode = key
		InputMap.action_add_event(name_,e)
	# Input events created in code default to device 0. Match the current
	# controller even if a reconnect or a virtual pad moved it to another ID.
	for button in buttons:
		var e = InputEventJoypadButton.new()
		e.device = -1
		e.button_index = button
		InputMap.action_add_event(name_,e)
	if axis>=0:
		var e = InputEventJoypadMotion.new()
		e.device = -1
		e.axis = axis
		e.axis_value = sign_
		InputMap.action_add_event(name_,e)

func controls():
	bind("pitch_up",[KEY_S,KEY_DOWN],[],JOY_AXIS_LEFT_Y)
	bind("pitch_down",[KEY_W,KEY_UP],[],JOY_AXIS_LEFT_Y,-1)
	bind("roll_left",[KEY_A,KEY_LEFT],[],JOY_AXIS_LEFT_X,-1)
	bind("roll_right",[KEY_D,KEY_RIGHT],[],JOY_AXIS_LEFT_X)
	bind("yaw_left",[KEY_Q],[JOY_BUTTON_LEFT_SHOULDER])
	bind("yaw_right",[KEY_E],[JOY_BUTTON_RIGHT_SHOULDER])
	bind("speed_up",[KEY_SHIFT,KEY_CTRL],[],JOY_AXIS_TRIGGER_RIGHT)
	bind("brake",[KEY_SPACE],[],JOY_AXIS_TRIGGER_LEFT)
	bind("primary",[KEY_J],[JOY_BUTTON_A])
	bind("second",[KEY_F],[JOY_BUTTON_B])
	bind("sp",[KEY_G],[JOY_BUTTON_DPAD_RIGHT])
	bind("sp_pick",[KEY_G],[],JOY_AXIS_TRIGGER_RIGHT)
	bind("deploy",[KEY_V],[JOY_BUTTON_X])
	bind("jam",[KEY_R],[JOY_BUTTON_DPAD_UP])
	bind("team",[KEY_X],[JOY_BUTTON_DPAD_DOWN])
	bind("select_obj",[KEY_B],[JOY_BUTTON_DPAD_LEFT])
	bind("select_enemy",[KEY_T],[JOY_BUTTON_Y])
	bind("rival_call",[KEY_2,KEY_KP_2])
	bind("scope",[KEY_1,KEY_KP_1])
	bind("flyby_key",[KEY_8,KEY_KP_8])
	bind("flyby_stick",[],[JOY_BUTTON_RIGHT_STICK])
	bind("standard",[KEY_C],[JOY_BUTTON_BACK])
	bind("bell_launch",[KEY_C],[JOY_BUTTON_Y])
	bind("skim_launch",[KEY_X],[JOY_BUTTON_X])
	bind("view_pad",[],[JOY_BUTTON_BACK])
	bind("surface_lb",[],[JOY_BUTTON_LEFT_SHOULDER])
	bind("surface_rb",[],[JOY_BUTTON_RIGHT_SHOULDER])
	bind("plan_pad",[],[JOY_BUTTON_Y])
	bind("look_at_enemy",[KEY_L],[JOY_BUTTON_RIGHT_STICK])
	bind("reset_roll",[KEY_Z])
	bind("cycle",[KEY_TAB])
	bind("previous_target",[KEY_QUOTELEFT])
	bind("cockpit",[KEY_N])
	bind("glance_left",[KEY_U])
	bind("glance_right",[KEY_O])
	bind("glance_up",[KEY_I])
	bind("glance_far",[KEY_Y])
	bind("hud_off",[KEY_H])
	bind("photo",[KEY_K],[JOY_BUTTON_LEFT_STICK])
	bind("plan",[KEY_3,KEY_KP_3])
	bind("album_prints",[KEY_X])
	bind("open_waves",[KEY_V],[JOY_BUTTON_X])
	bind("last_call",[KEY_R],[JOY_BUTTON_RIGHT_SHOULDER])
	bind("sortie_records",[KEY_G],[JOY_BUTTON_RIGHT_STICK])
	bind("zoom",[KEY_H],[JOY_BUTTON_BACK])
	bind("leave",[KEY_ESCAPE])
	bind("continue_sortie",[KEY_R],[JOY_BUTTON_X])
	bind("direct",[KEY_X],[JOY_BUTTON_START])
	bind("intel",[KEY_F],[JOY_BUTTON_Y])
	bind("open_trophies",[KEY_C],[JOY_BUTTON_BACK])
	bind("ace_call",[KEY_R],[JOY_BUTTON_LEFT_STICK])
	bind("flight_lesson",[KEY_T],[JOY_BUTTON_LEFT_STICK])
	bind("repeat_voice",[KEY_P])
	bind("pause_brief",[],[JOY_BUTTON_Y])
	bind("start_brief",[KEY_F])
	bind("route_clear",[KEY_DELETE])
	bind("lesson_restart",[KEY_R],[JOY_BUTTON_Y])
	bind("orders_auto",[KEY_4,KEY_KP_4])
	bind("orders_form",[KEY_5,KEY_KP_5])
	bind("orders_focus",[KEY_6,KEY_KP_6])
	bind("assist_wing",[KEY_7,KEY_KP_7])
	bind("weapons_aa",[KEY_9,KEY_KP_9])
	bind("weapons_sea",[KEY_0,KEY_KP_0])
	bind("confirm",[KEY_ENTER,KEY_KP_ENTER],[JOY_BUTTON_A])
	bind("pause_game",[KEY_ESCAPE,KEY_P],[JOY_BUTTON_START])
	bind("cancel",[KEY_ESCAPE,KEY_BACKSPACE],[JOY_BUTTON_B])
	bind("nav_up",[KEY_W,KEY_UP],[JOY_BUTTON_DPAD_UP])
	bind("nav_down",[KEY_S,KEY_DOWN],[JOY_BUTTON_DPAD_DOWN])
	bind("nav_left",[KEY_A,KEY_LEFT],[JOY_BUTTON_DPAD_LEFT])
	bind("nav_right",[KEY_D,KEY_RIGHT],[JOY_BUTTON_DPAD_RIGHT])
	for i in 2:
		var e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT if i==0 else MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("primary" if i==0 else "second",e)

const Airfields=preload("res://hud/airfields.gd")

func _input(e):
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value)>.3:
		pad = true
		device = e.device
	elif e is InputEventKey or e is InputEventMouseButton:
		pad = false
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F11:
		fullscreen()
	if page=="spaces":
		if e is InputEventMouseMotion:
			Airfields.hover(self,e.position)
			return
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			Airfields.click(self,e.position)
			return
		if (e is InputEventKey or e is InputEventJoypadButton) and e.pressed:
			hud.set_meta("af_cursor",Vector2(-1,-1))
	if page=="intel" and intel.studio and intel.studio.input(e):return
	if sp_menu.cursor>=0 and sp_menu.studio.handle(e):return
	if page=="pause" and hud.hold.input(self,e):return
	if page in ["records","airwaves"]:
		if page=="records": book.input(self,e)
		else: waves.input(self,e)
		return
	if e is InputEventMouseButton and e.pressed:
		if page in ["hangar","duet","photo","trace","prints"]: return
		if page=="play":
			if e.button_index==MOUSE_BUTTON_LEFT and Rect2(1538,12,52,52).has_point(e.position):
				pause_game()
				return
			if not game.cut and not game.down and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_MIDDLE]:
				game.cycle(false,"",-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 0 if e.button_index==MOUSE_BUTTON_MIDDLE else 1)
		elif e.button_index==MOUSE_BUTTON_LEFT:
			for hit in clicks:
				if hit[0].has_point(e.position):
					if hit[1] is Callable: hit[1].call()
					else:
						choice = hit[1]
						activate()
					break

func fullscreen():
	var full = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func exit_game():
	if closing: return
	closing = true
	if page=="play" and game and game.down and game.victory: game.skip()
	save()
	process_mode = Node.PROCESS_MODE_DISABLED
	waves.close(self)
	library.close()
	audio.shutdown()
	# Let the audio mixer retire its playbacks before tearing down the scene.
	await get_tree().create_timer(.20, true, false, true).timeout
	get_tree().quit()

func _notification(what):
	if closing: return
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		exit_game()
		return
	if auto_pause and what==NOTIFICATION_APPLICATION_FOCUS_OUT and page=="play" and game:
		pause_game()

func open_archive(screen:String):
	if screen not in ["records","airwaves"]: return
	if page not in ["title","result","pause"] or screen=="airwaves" and page=="title": return
	archive_origin=page
	archive_choice=choice
	go(screen)
	if screen=="records": book.open(self,archive_origin=="result")
	else:
		audio.hold(true)
		waves.open(self,archive_origin=="result")

func leave_archive():
	if page not in ["records","airwaves"]:return
	var destination=archive_origin if archive_origin in ["title","pause","result"] else "title"
	go(destination,archive_choice)
	archive_origin=""
	audio.hold(destination=="pause")

func go(screen,index=0):
	if page=="settings":library.close()
	if screen=="settings":library.open(self)
	if sp_menu.cursor>=0:sp_menu.close(self,false)
	if game and "pass_cam" in game:
		if game.pass_cam.active:game.pass_cam.suspend(screen!="play")
		if page=="play" and screen!="play":game.release_commands()
	if page=="pause" and screen!="pause" and hud:hud.hold.close(self)
	if page=="result" and screen!="result" and hud: hud.debrief.close()
	if page in ["pause","airwaves"] and page!=screen: waves.close(self)
	if page=="brief" and mission==0 and screen!="brief": hud.air_brief.close(self)
	page = screen
	if screen=="spaces":hud.set_meta("af_cursor",Vector2(-1,-1))
	choice = index
	if page=="title" and not cover:
		get_viewport().scaling_3d_scale=1.
		get_viewport().msaa_3d=Viewport.MSAA_4X if quality>0 else Viewport.MSAA_2X
		cover=preload("res://cover/cover.gd").new()
		add_child(cover)
		cover.build(self)
	elif page!="title" and cover:
		cover.hide()
		cover.queue_free()
		cover=null
		configure()
	clicks.clear()
	page_time = 0
	stick_hold = .3

func release_sortie():
	_bank_flight()
	waves.close(self)
	training=false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if hangar:
		hangar.queue_free()
		hangar = null
	if album: album.reset()
	if game:
		game.queue_free()
		game = null
	save()
	audio.hold(false)
	audio.silence()
	audio.lost.clear()
	audio.quiet()
	audio.song("home")
	practice = false
	start_at = 0
	route.clear()
	skim = false
	bells = false

func title():
	release_sortie()
	go("title",(ITEMS.find("drills") if mission==2 else mission-1 if mission>=3 else mission)+int(not checkpoint.is_empty()))

func briefing():
	go("brief",assault if mission==1 else 0)
	if mission==0: hud.air_brief.reset(self)
	elif mission>=3:audio.silence()
	else: audio.say(SURVEY_CALLS[recon_site] if mission==1 else "",true)

const SURVEY_CALLS=["ridgeSight","ridgePort","ridgePass","ridgeSnow"]

func partner():
	return "M" if pilot else "R"

func survey(index,wait=.52):
	recon_site=posmod(index,4)
	audio.say(SURVEY_CALLS[recon_site],true)
	audio.duration=wait

func direct():
	if page!="brief": return
	if mission==1: assault=choice
	immediate=true
	launch()

func start_lesson():
	if page!="brief": return
	if mission==0: hud.air_brief.close(self)
	lesson_state={"mission":mission,"airspace":airspace,"choice":choice,"cockpit":cockpit,"expert":expert,"assist":assist,"sky":night}
	airspace=2
	mission=2
	cockpit=false
	audio.silence()
	restart_lesson()

func release_lesson():
	if lesson: lesson.release()
	lesson=null
	if game:
		game.hide()
		game.queue_free()
		game=null
	audio.quiet()

func restart_lesson():
	if not lesson_state: return
	release_lesson()
	configure()
	go("lesson")
	lesson=load("res://lesson.gd").new()
	game=load("res://sortie.gd").new()
	add_child(game)
	game.setup(self)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func leave_lesson():
	if not lesson_state: return
	release_lesson()
	for field in ["mission","airspace","expert","assist","cockpit"]: set(field,lesson_state[field])
	night=lesson_state.sky
	go("brief",lesson_state.choice)
	lesson_state={}
	if mission==1: survey(recon_site)
	elif mission==0: hud.air_brief.reset(self)

func airfield_route()->String:
	if choice==6 and Input.is_action_pressed("bell_launch"):return "bells"
	if choice>=2 and (Input.is_action_pressed("speed_up") or Input.is_action_pressed("skim_launch")):return "skim"
	return ""

func launch_airfield(route_name:String):
	training=false
	airspace=choice
	mission=2
	practice=true
	bells=airspace==6 and route_name=="bells"
	skim=airspace>=2 and route_name=="skim"
	launch()

func launch():
	campaign.rebrief=-1
	waves.close(self)
	waves.reset(self)
	if mission==1 and not game: ground_seed = randi()
	if album: album.reset()
	save()
	audio.hold(false)
	audio.silence()
	audio.lost.clear()
	if game:
		game.queue_free()
		game = null
	go("loading")
	launch_in = .12

func begin():
	configure()
	game = load("res://sortie.gd").new()
	add_child(game)
	audio.open_sortie(mission,TUNES[mission])
	game.setup(self)
	if not intel.flight.active:
		legs.begin(self)
		_logged_sortie=game.get_instance_id()
		_logged_seconds=game.time
		_logged_kills=game.kills
	if immediate and game.cut=="takeoff": game.skip()
	immediate=false
	if mission==0 and not practice and not training and start_at==0: save_point(0)
	if intel.flight.active:intel.flight.setup(game)
	else:
		flights += 1
		if album: album.start(game)
	go("play")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func pause_game():
	if intel.flight.active:
		audio.hold(true)
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		go("trial_pause")
		return
	if game and game.down and game.victory:
		game.skip()
		return
	audio.hold(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	go("pause")

func resume():
	audio.hold(false)
	go("play")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func end(win,reason):
	if intel.flight.active:
		intel.flight.step(self,0.)
		return
	outcome = win
	if album: album.finish()
	victories += int(win)
	if game.record_mode=="air" and win: checkpoint.clear()
	if win:legs.records.erase(mission)
	fail = reason
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if mission<2:
		best[mission] = maxi(best[mission],game.score+game.bonus)
	if mission!=2:
		book.finish(self,game)
		campaign.register(self)
	save()
	audio.quiet()
	if not win or audio.score.suite<0:audio.song("home")
	go("result")

func pause_items()->Array[String]:
	var items:Array[String]=["resume"]
	if mission!=2: items.append("radio")
	items.append_array(["trace","photo"])
	if mission==1:items.append("plan")
	if legs.ready(mission) or mission==0 and not practice and not training and checkpoint:items.append("retry")
	items.append_array(["guide","settings","restart","title"])
	return items

func count():
	return {"title":ITEMS.size()+int(not checkpoint.is_empty()),"brief":3 if mission==1 else 4,"pause":pause_items().size(),"settings":15,"campaign":4+int(campaign.cleared()==4),"result":4+int(page=="result" and hud.debrief.has_lead(self)),"drills":5,"spaces":8,"guide":5,"records":1,"plan":4}.get(page,1)

func title_item():
	if not checkpoint.is_empty() and choice==0: return "retry"
	return ITEMS[clampi(choice-int(not checkpoint.is_empty()),0,ITEMS.size()-1)]

func showcase(duet=false):
	go("duet" if duet else "hangar")
	hangar = load("res://hangar.gd").new()
	add_child(hangar)
	hangar.setup(self,duet)

func save_point(section):
	if practice or training or mission!=0 or not game: return
	checkpoint = flight_record(section)
	checkpoint.special=sp_mode
	save()

func save_leg(n:int):
	if not intel.flight.active:legs.capture(self,n)

func flight_record(section)->Dictionary:
	var lost = []
	var wing = []
	wing.resize(game.ALLY.size())
	wing.fill(0.)
	for ally in game.friends:
		if ally.kind=="FALCON": wing[ally.site]=ally.hp
	for i in game.ALLY.size():
		if not game.friends.any(func(u):return u.name_==game.ALLY[i]): lost.append(i)
	var record = {"section":section,"plane":plane,"pilot":pilot,"difficulty":difficulty,"kills":game.kills,"score":game.score,"time":game.time,"lost":lost,"wing":wing,"hp":game.health,"sync":game.duo.sync,"swaps":game.duo.swaps,"grazes":game.duo.grazes,"bonus":game.bonus,"radio":game.calls.seen.keys(),"peak":game.calls.peak,"escorted":game.escorted,"wing_score":game.wing_score,"friend_kills":game.friend_kills,
		"aces":game.ace_kills,"breaks":game.guard_breaks,"links":game.duo.links,
		"healed":game.duo.healed,"banked":game.duo.total_banked}
	if game.hero.wear:
		var marks=game.hero.wear.save(game.health)
		if marks:record.wear=marks
	return record

func retry():
	legs.select(self)
	if mission==0 and not practice and not training and checkpoint:
		plane = checkpoint.plane
		if checkpoint.get("special") is int:sp_mode=checkpoint.special
		pilot = checkpoint.pilot
		difficulty = checkpoint.difficulty
		start_at = checkpoint.section
	launch()

func restart_sortie():
	if mission==0 and not practice: start_at=0
	launch()

func finish_option():
	var lead:=bool(hud.debrief.has_lead(self))
	if lead and choice==0:
		if outcome:campaign.open(self)
		else:retry()
		return
	match choice-int(lead):
		0: restart_sortie()
		1: album.open("trace")
		2:
			var mode=game.record_mode
			var pick=assault
			title()
			if mode in ["rush","assault","total"]:
				mission=1
				assault=pick
				briefing()
			elif mode in ["ridge","ship","crown","siege"]:
				go("drills",1+["ridge","ship","crown","siege"].find(mode))
		3: open_archive("airwaves")

func activate():
	audio.play("ok")
	match page:
		"title":
			match title_item():
				"start","ground","ferry","solstice":
					mission = 4 if title_item()=="solstice" else 3 if title_item()=="ferry" else int(title_item()=="ground")
					training=mission==0 and short_option
					practice = false
					start_at = 0
					assault = 0
					briefing()
				"retry":
					training=false
					practice=false
					mission = 0
					retry()
				"hangar": showcase()
				"drills": go("drills")
				"settings","guide":
					previous = page
					go(title_item())
		"drills":
			training=false
			practice = true
			if choice==0:
				go("spaces",airspace)
				return
			mission = 1 if choice in [1,4] else 0
			assault = 2 if choice==1 else 0
			start_at = [0,0,6,7,0][choice]
			launch()
		"spaces":launch_airfield(airfield_route())
		"brief":
			if mission==1:
				assault = choice
				launch()
			elif choice==0: launch()
			else: change(1)
		"pause":
			match pause_items()[choice]:
				"resume":resume()
				"retry":retry()
				"restart":restart_sortie()
				"settings","guide":
					previous=page
					go(pause_items()[choice])
				"plan":plan()
				"trace","photo":
					if album:
						hud.hold.close(self)
						album.open(pause_items()[choice])
				"title":title()
				"radio":open_archive("airwaves")
		"settings":
			if choice==14: back()
			elif choice==8:library.toggle(self)
			else: change(1)
		"result": finish_option()
		"campaign": campaign.fly(self)
		"guide": back()
		"records","airwaves": leave_archive()
		"plan": mark()

func plan():
	previous = page
	audio.hold(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	go("plan",plan_index)

func mark():
	plan_index = choice
	if game and not game.scramble.towers[choice].alive:
		audio.play("move")
		return
	if choice in route: route.erase(choice)
	else: route.append(choice)

func change(dir):
	match page:
		"title": pilot = 1-pilot
		"drills": pilot = 1-pilot
		"plan": choice = posmod(choice+dir,4)
		"brief":
			if mission==1:
				survey(recon_site+dir)
			elif choice==1: plane = posmod(plane+dir,4)
			elif choice==3: difficulty = posmod(difficulty+dir,3)
			else: pilot = 1-pilot
		"settings":
			match choice:
				0: expert = not expert
				1: cockpit = not cockpit
				2: quality = posmod(quality+dir,3)
				3: volume = clampi(volume+dir,0,10)
				4: fullscreen()
				5: auto_quality = not auto_quality
				6: highlights = not highlights
				7: hud_shake = not hud_shake
				8: bgm = clampi(bgm+dir,0,10)
				9: radio_level = clampi(radio_level+dir,0,10)
				10: roll_preset=posmod(roll_preset+dir,3)
				11: short_option=not short_option
				12: radio_face=posmod(radio_face+dir,3)
				13: simple_ui=not simple_ui
			configure()

func back():
	match page:
		"brief":
			if campaign.rebrief>=0:campaign.return_to_chapter(self)
			else:title()
		"result","drills": title()
		"campaign": campaign.back(self)
		"records","airwaves": leave_archive()
		"spaces": go("drills")
		"plan":
			if game and route:
				game.pick_site(route[0])
			if previous=="pause": go("pause")
			else: resume()
		"settings","guide":
			var config = page=="settings"
			save()
			go(previous, ITEMS.find("settings" if config else "guide")+int(not checkpoint.is_empty()) if previous=="title" else pause_items().find("settings" if config else "guide"))
		"pause": resume()
		"title": exit_game()

func _process(dt):
	clock += dt
	library.tick(self)
	page_time += dt
	if cover: cover.tick(dt)
	if page in ["pause","airwaves"]: waves.tick(self,dt)
	if page=="brief" and mission==0: hud.air_brief.tick(self,dt)
	if page in ["hangar","duet"]: hangar.tick(dt)
	elif page in ["photo","trace","prints"]: album.tick(dt)
	elif page=="lesson":
		if page_time>.13 and Input.is_action_just_pressed("cancel"): leave_lesson()
		elif game.down or page_time>.13 and Input.is_action_just_pressed("lesson_restart"): restart_lesson()
		else:
			game.tick(minf(dt,.08))
			lesson.update(game,minf(dt,.08))
	elif page=="trophies":cards.menu(self,dt)
	elif page in ["intel","trial_pause","trial_result"]:intel.menu(self,dt)
	elif page=="loading":
		launch_in -= dt
		if launch_in<=0: begin()
	elif page=="play":
		if page_time>.1 and Input.is_action_just_pressed("pause_game"): pause_game()
		elif intel.flight.active:
			game.tick(minf(dt,.08))
			intel.flight.step(self,minf(dt,.08))
		elif page_time>.1 and Input.is_action_just_pressed("photo") and album and not game.cut: album.open("photo")
		elif page_time>.1 and mission==1 and game.plan_requested(): plan()
		else:
			game.tick(minf(dt,.08))
			if album and page=="play": album.record(dt)
	elif page_time>.1 and page not in ["records","airwaves"]: menu_input(dt)
	hud.queue_redraw()

func menu_input(dt):
	if page in ["title","drills","campaign"] and not game and sp_menu.cursor<0 and Input.is_action_just_pressed("intel"):
		intel.open(self)
		return
	if page=="settings" and choice==8 and library.handle(self):return
	if sp_menu.handle(self,dt):return
	if page=="brief" and mission==0 and hud.air_brief.pair_input(self): return
	if page=="campaign" and Input.is_action_just_pressed("continue_sortie") and campaign.resume_available(self):
		campaign.request_brief(self)
		return
	if page=="title" and Input.is_action_just_pressed("continue_sortie"):
		audio.play("ok")
		campaign.open(self)
		return
	if page=="title" and Input.is_action_just_pressed("zoom"):
		showcase(true)
		return
	if page in ["title","result"] and Input.is_action_just_pressed("sortie_records") or page=="title" and Input.is_action_just_pressed("sp"):
		open_archive("records")
		return
	if page in ["title","brief","spaces","drills"] and not (page=="brief" and mission>=3) and Input.is_action_just_pressed("look_at_enemy"): night = not night
	if page=="pause" and mission!=2 and Input.is_action_just_pressed("last_call"):
		waves.replay(self)
		return
	if page in ["pause","result"] and mission!=2 and Input.is_action_just_pressed("open_waves"):
		open_archive("airwaves")
		return
	if page=="pause" and album and Input.is_action_just_pressed("photo"):
		hud.hold.close(self)
		album.open("photo")
		return
	if page=="result" and album and (Input.is_action_just_pressed("cycle") or Input.is_action_just_pressed("album_prints")):
		album.open("trace" if Input.is_action_just_pressed("cycle") else "prints")
		return
	if page=="plan" and Input.is_action_just_pressed("pause_game"):
		back()
		return
	if page=="brief":
		if Input.is_action_just_pressed("direct"):
			direct()
			return
		if Input.is_action_just_pressed("flight_lesson"):
			start_lesson()
			return
		if mission==1:
			if Input.is_action_just_pressed("repeat_voice"): survey(recon_site,0.)
			if Input.is_action_just_pressed("route_clear"): route.clear()
	if page=="spaces":
		if Input.is_action_just_pressed("cycle") or Input.is_action_just_pressed("view_pad"):
			pilot=1-pilot
			audio.play("move")
		if choice>=2 and Input.is_action_just_pressed("skim_launch"):
			launch_airfield("skim")
			return
	if page=="brief" and Input.is_action_just_pressed("standard"): pilot = 1-pilot
	if page=="title" and Input.is_key_pressed(KEY_T): go("spaces",airspace)
	if page=="brief" and Input.is_action_just_pressed("cycle"): difficulty = (difficulty+1)%3
	if page=="brief" and mission==1 and Input.is_action_just_pressed("continue_sortie"):
		if recon_site in route: route.erase(recon_site)
		else: route.append(recon_site)
	if Input.is_action_just_pressed("cancel") or page=="pause" and Input.is_action_just_pressed("pause_game"):
		back()
		return
	var dx = int(Input.is_action_just_pressed("nav_right"))-int(Input.is_action_just_pressed("nav_left"))
	var dy = int(Input.is_action_just_pressed("nav_down"))-int(Input.is_action_just_pressed("nav_up"))
	if device>=0:
		var stick = Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
		stick_hold -= dt
		if stick.length()<.35: stick_hold = 0
		elif stick.length()>.64 and stick_hold<=0:
			if absf(stick.x)>absf(stick.y): dx = signi(roundi(stick.x))
			else: dy = signi(roundi(stick.y))
			stick_hold = .25
	if page=="brief" and mission==0:
		var board=hud.air_brief
		if dx or dy: board.jump(self,board.step+(dx if dx else dy))
		var shift=int(Input.is_action_just_pressed("yaw_right"))-int(Input.is_action_just_pressed("yaw_left"))
		if shift: plane=posmod(plane+shift,4)
		if Input.is_action_just_pressed("repeat_voice") or Input.is_action_just_pressed("pause_brief"): board.toggle(self)
		elif Input.is_action_just_pressed("continue_sortie"): board.jump(self,board.step)
		elif Input.is_action_just_pressed("brake") or Input.is_action_just_pressed("start_brief"): board.depart(self)
		elif Input.is_action_just_pressed("confirm"): board.advance(self)
		return
	if page=="spaces" and dx:
		dy=dx
		dx=0
	if page in ["result","campaign"] and dx: dy=dx
	if page=="pause" and simple_ui and (dx or dy):
		var next_index:int=hud.hold.move(choice,count(),dx,dy)
		if next_index!=choice:audio.play("move")
		choice=next_index
		dy=0
		dx=0
	if dy:
		choice = posmod(choice+dy,count())
		if page=="brief" and mission==1: assault=choice
		audio.play("move")
	if dx:
		change(dx)
		audio.play("move")
	if page in ["title","brief","spaces","drills"]:
		var d = int(Input.is_action_just_pressed("yaw_right"))-int(Input.is_action_just_pressed("yaw_left"))
		if d:
			plane = posmod(plane+d,4)
			audio.play("move")
	if page=="pause" and (Input.is_action_just_pressed("select_enemy") or Input.is_action_just_pressed("cockpit")):
		cockpit = not cockpit
	if Input.is_action_just_pressed("confirm"):
		activate()
