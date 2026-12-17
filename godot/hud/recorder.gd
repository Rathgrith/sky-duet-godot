extends "res://hud/ink.gd"
## The recorder reconstructs the final seconds from the existing flight log.
## Its camera and models live only while that panel is being shown.
class View extends "res://album.gd":
	func _weather(_value:Vector2):
		# Keep the active world untouched while reviewing the sortie.
		pass

	func attach(a):
		host=a
		game=a.game
		history=a.album.history
		combat_log=a.album.combat_log
		squad=a.album.squad
		paint_id=a.album.paint_id
		camera=Camera3D.new()
		camera.near=.05
		camera.far=game.cam.far
		camera.environment=game.sky._environment
		add_child(camera)
		camera.current=true
		set_process_input(false)

	func seek(t:float):
		cursor=t
		if not copied:
			_watch(2)
			orbit=Vector2(.014,.14)
		_playback()
		if replay_fx: replay_fx.align_camera(camera)

const IMAGE:=Rect2(149,143,655,373)
const TRACK:=Rect2(251,523,429,48)
const SALMON:=Color("ff978d")
const AQUA:=Color("9ef3ff")
var visible:=false
var playing:=false
var first:=0.
var end:=0.
var now:=0.
var index:=0
var note:=""
var tip:=""
var cause:=""
# The world is shared, but active models and frozen impact effects are not
# part of the film. Use a camera-only layer while keeping live visibility intact.
const WORLD_ONLY:=1<<19
var _layers:Dictionary={}
var _screen:SubViewport
var _view:View
var _ticks:=PackedFloat32Array()
var _top:GradientTexture2D
var _bottom:GradientTexture2D
var _drag:=false
var _right:=false
var _left:=false

func _init(canvas):
	super(canvas)
	_top=GradientTexture2D.new()
	_top.gradient=Gradient.new()
	_top.gradient.colors=PackedColorArray([Color("031325dc"),Color("02122400")])
	_top.fill_to=Vector2.DOWN
	_bottom=_top.duplicate()
	_bottom.fill_from=Vector2.DOWN
	_bottom.fill_to=Vector2.ZERO

func _suppress(root:Node):
	if root is VisualInstance3D and not _layers.has(root):
		_layers[root]=root.layers
		root.layers=WORLD_ONLY
	for child in root.get_children(): _suppress(child)

func close():
	for node in _layers:
		if is_instance_valid(node): node.layers=_layers[node]
	_layers.clear()
	playing=false
	_drag=false
	_right=false
	_left=false
	if is_instance_valid(_screen):
		_screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
		_screen.queue_free()
	_screen=null
	_view=null

func prepare(a):
	close()
	var log=a.album.history
	visible=not a.outcome and not log.is_empty()
	_ticks.clear()
	if not visible:
		cause="" if a.outcome else a.game.reason
		if cause=="机体损毁": cause="战机耐久耗尽"
		if cause=="撞击地表": cause="撞击地形"
		return
	end=log.back().t
	first=log[a.album._index(end-6.)].t
	var tape=a.album.combat_log
	if tape and tape.count:
		var start:int=tape.count-1
		while start and tape.at(start-1).segment==tape.at(start).segment: start-=1
		first=maxf(first,minf(tape.at(start).t,end))
	now=first
	index=a.album._index(first)
	playing=end-first>.08
	for i in range(index+1,log.size()):
		if log[i].hp<log[i-1].hp-.001: _ticks.append(log[i].t)
	if a.game.health<log.back().hp-.001: _ticks.append(end)
	_report(a,log.back())

func _report(a,f):
	var g=a.game
	cause=g.reason
	tip="可在航迹回放中查看最后一段飞行。"
	note="本次出击未完成任务。"
	if cause in ["撞击地表","撞击地形","触水坠毁"]:
		var level:float=g.sky.height_at(g.pos.x,g.pos.z)
		var water:bool=cause=="触水坠毁" or level<=.05
		cause="触水坠毁" if water else "撞击地形"
		note=("%s海拔 %d m，碰撞前速度 %d km/h。"%["水面" if water else "碰撞处",roundi(level),roundi(f.stats[1])])
		tip="低空转弯时，给机翼两侧留出空间。"
		if water: tip="贴水转弯前，先留出一些高度。"
		if f.human: tip="低空飞行时，留意前方地形和下降速度。"
	elif cause in ["侦察机失联","运输队失联"]:
		note="护航目标耐久归零，倒计时还剩 %d 秒。"%ceili(g.escort_left) if g.escort_left>0 else "护航目标的耐久已耗尽。"
		tip="留意护航目标的耐久条和连向它的红线。"
	elif g.health<=0. or cause=="机体损毁":
		var hit=a.album.combat_log.recent(end,.19) if a.album.combat_log else null
		var human:bool=hit.pilot if hit else f.human
		cause="共享耐久耗尽" if human else "战机耐久耗尽"
		note="战机与搭档的共享耐久已归零。"
		if hit:
			var zone:String=a.PARTNERS[a.pilot] if human else hit.zone
			note="%s遭%s命中，损失最后 %s 点耐久。"%[zone,hit.label,String.num(hit.loss,1).trim_suffix(".0")]
		elif f.hp>0.: note="%s受击，损失最后 %s 点耐久。"%[a.PARTNERS[a.pilot] if f.human else "战机",String.num(f.hp,1).trim_suffix(".0")]
		tip="主动归机时，每整格灵力可修复 2 点耐久。"

func toggle():
	if not visible:
		visible=true
		playing=true
	else: playing=not playing
	if playing and now>=end: now=first

func _step(delta:int):
	var book=h.host.album
	_drag=false
	playing=false
	visible=true
	index=clampi(index+delta,book._index(first),book.history.size()-1)
	now=maxf(first,book.history[index].t)

func _scrub():
	playing=false
	now=lerpf(first,end,clampf((h.get_local_mouse_position().x-TRACK.position.x)/TRACK.size.x,0.,1.))
	_drag=true

func input(event:InputEvent):
	if event is InputEventJoypadMotion:
		if event.axis==JOY_AXIS_TRIGGER_LEFT:
			if not _left and event.axis_value>.58: _step(-1)
			_left=event.axis_value>.38
		elif event.axis==JOY_AXIS_TRIGGER_RIGHT:
			if not _right and event.axis_value>.58: _step(1)
			_right=event.axis_value>.38
	elif event is InputEventKey and event.is_pressed():
		match event.keycode:
			KEY_P:
				if not event.echo: toggle()
			KEY_BRACKETLEFT: _step(-1)
			KEY_BRACKETRIGHT: _step(1)
	elif event is InputEventJoypadButton and event.is_pressed() and event.button_index==JOY_BUTTON_BACK:
		toggle()

func photos():
	close()
	visible=false

func _paint(a):
	if not _screen:
		_screen=SubViewport.new()
		_screen.size=Vector2i(656,370)
		_screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
		h.add_child(_screen)
		_view=View.new()
		_screen.add_child(_view)
		_view.attach(a)
		_view.camera.cull_mask&=~WORLD_ONLY
		for root in [a.game.hero,a.game.pilot,a.game.magic,a.game.fx,a.game.special_attack,a.game.storm_pattern]: _suppress(root)
		if a.game.mission==3 and a.game.ferry:_suppress(a.game.ferry.prism)
		if a.game.mission==4 and a.game.solstice:_suppress(a.game.solstice)
		for u in a.game.friends+a.game.enemies:
			if u.air and u.alive and is_instance_valid(u.body): _suppress(u.body)
	if not _view.copied or not is_equal_approx(_view.cursor,now):
		_view.seek(now)
		_screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	h.draw_texture_rect(_screen.get_texture(),IMAGE,false)
	h.draw_texture_rect(_top,Rect2(149,143,655,88),false)
	h.draw_texture_rect(_bottom,Rect2(149,405,655,111),false)
	if _view.replay_fx: _view.replay_fx.feedback(h,IMAGE,false)

func show(panel,a):
	var log=a.album.history
	if _drag:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _scrub()
		else: _drag=false
	if playing:
		now=minf(end,now+minf(.1,h.get_process_delta_time()))
		if now>=end: playing=false
	index=a.album._index(now)
	var f=log[index]
	var hp:float=f.hp if now<end else minf(f.hp,a.game.health)
	var hit:float=maxf(0.,log[maxi(index-1,0)].hp-hp)
	var mode:String=a.PARTNERS[a.pilot] if f.human else a.PLANES[a.plane]
	panel._time=f.t
	panel._event=mode+"    "+("耐久 −%s    /    剩余 %d%%"%[String.num(hit,1).trim_suffix(".0"),ceili(hp)] if hit>.001 else "%d m    /    %d km/h"%[roundi(f.stats[0]),roundi(f.stats[1])])
	h.box(149,143,655,522,Color("071828"))
	_paint(a)
	if playing: path([Vector2(171,168),Vector2(181,174),Vector2(171,180)],AQUA)
	else: h.box(171,168,11,11,SALMON)
	word(194,174,"最后飞行记录",18)
	word(316,174,"F L I G H T   R E C O R D E R",13)
	word(782,174,("−%.1f s"%(end-now)) if end-now>.01 else "0.0 s",21,PAPER,2)
	word(171,486,mode,19,AQUA)
	word(322,486,"SPD  %d km/h"%roundi(f.stats[1]),19)
	word(526,486,"ALT  %d m"%roundi(f.stats[0]),19)
	word(782,486,"HP  %d%%"%ceili(hp),19,SALMON if hp<30. or hit>0. else PAPER,2)
	a.clicks.append([IMAGE,toggle])
	h.box(149,516,655,62,Color("061421"))
	h.box(149,516,655,1,panel.RULE)
	if playing:
		for x in [174,183]: h.box(x,539,5,17,AQUA)
	else: path([Vector2(174,539),Vector2(188,548),Vector2(174,557)],AQUA)
	panel._key(196,547,42 if a.pad else 27,"VIEW" if a.pad else "P")
	a.clicks.append([Rect2(149,516,95,62),toggle])
	var per:=429./maxf(.001,end-first)
	var x0:=251.+(now-first)*per
	h.box(251,545,429,5,Color("30445a"))
	h.box(251,545,x0-251.,5,AQUA)
	for t in _ticks: h.box(249+(t-first)*per,540,4,14,RED)
	h.box(x0-2,537,4,21,PAPER)
	a.clicks.append([TRACK,_scrub])
	for s in [-1,1]:
		var x:float=743.+24.*s
		var tint:=DIM if (now<=first and s<0 or now>=end and s>0) else PAPER
		h.box(x+8*s,539,2,16,tint)
		path([Vector2(x-7*s,539),Vector2(x+5*s,547),Vector2(x-7*s,555)],tint)
		a.clicks.append([Rect2(x-21,520,42,54),func():_step(s)])
	h.box(149,578,655,87,Color("141f33"))
	h.box(168,595,3,50,SALMON)
	panel._number(186,607,note,19,PAPER,0,483.)
	panel._number(186,633,tip,17,DIM,0,483.)
	var photo:=Rect2(681,598,104,45)
	h.draw_rect(photo,panel.RULE,false,1.)
	panel._key(693,620,23,"↓" if a.pad else "X")
	panel._text(725,620,"纪念照",16,AQUA)
	a.clicks.append([photo,func():a.album.open("prints")])
	h.draw_rect(Rect2(149,143,655,522),panel.RULE,false,1.)
