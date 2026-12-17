extends RefCounted
## Free-flight lesson. Grade the aircraft's attitude and travelled distance.
## The real flight controls and transfer camera stay in charge of both pilots.
const TOTAL := 6
const INK := Color("07172ce8")
const MINT := Color("85f6db")
const GOLD := Color("ffda8e")
const PALE := Color("eff7ff")
const MUTED := Color("abbed6")
const LINE := Color("6d98b866")
const KEYCAP := Rect2(82,773,158,50)
const AXES := ["roll_left","roll_right","pitch_down","pitch_up"]

var step := 0
var done: bool:
	get: return step>=TOTAL
var progress := 0.
var hold := 0.
var lateral := 0.
var pitch := 0.
var bank := 0.
var _previous := Vector3.ZERO
var _transfer := 0.
var _return_span := 0.
var _pulse := 0.
var _held := {}
var _dragging := false
var _origin := Vector2.ZERO
var _mouse_down := false
var _blocked := false

func _press(action:String,strength:=1.):
	if not _held.has(action) and Input.is_action_pressed(action): return
	Input.action_press(action,strength)
	_held[action] = true

func release():
	for action in _held: Input.action_release(action)
	_held.clear()
	_dragging = false
	_blocked = true

func _pointer(g):
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not down:
		if _mouse_down or _held: release()
		_blocked = false
		_mouse_down = false
		return
	var pos: Vector2 = g.get_viewport().get_mouse_position()
	if not _mouse_down and not _blocked and pos.y>112 and pos.y<650:
		_origin = pos
		_dragging = true
	_mouse_down = true
	if not _dragging: return
	var delta := (pos-_origin)/121.5
	var values := [-delta.x,delta.x,-delta.y,delta.y]
	for i in 4:
		var action: String = AXES[i]
		if values[i]>.065:
			_press(action,minf(values[i],1.))
		elif _held.has(action):
			Input.action_release(action)
			_held.erase(action)

func _prompt(g):
	if g.down or g.cut or g.detach>0. or g.return_t>0.: return
	if done:
		release()
		g.host.leave_lesson()
	elif (g.human and step!=4) or (not g.human and step==3):
		release()
		g.transfer()
	elif _held.is_empty():
		if step==2 or (step==0 and g.expert and absf(g.bank)>1.2):
			if g.expert: _press("reset_roll")
		else: _press("pitch_up" if step==0 else "roll_right")

func _complete(g):
	step += 1
	progress = 1. if done else 0.
	hold = 0.
	_pulse = .55
	release()
	g.sound.play("ok" if done else "move",-8.)

func update(g,dt:float):
	if not g or g.down or g.cut:
		release()
		return
	_pulse = maxf(0.,_pulse-dt)
	_pointer(g)
	pitch = rad_to_deg(asin(clampf(g.front.y,-1.,1.)))
	bank = rad_to_deg(atan2(-g.hero.basis.x.y,g.hero.basis.y.y))
	if done:
		if Input.is_action_just_pressed("confirm"):
			release()
			g.host.leave_lesson()
		return
	if g.detach>0. or g.return_t>0.:
		release()
		_return_span = maxf(_return_span,g.return_t)
		_transfer = 1.-clampf(g.detach/1.14 if g.detach>0. else g.return_t/maxf(_return_span,.001),0.,1.)
		progress = _transfer
		return
	_return_span = 0.
	if step<3 and g.human:
		progress = 0.
		hold = 0.
		return
	if step==0 and _held.has("reset_roll") and absf(g.bank)<.045: release()
	var roll := Input.get_axis("roll_left","roll_right")
	match step:
		0:
			progress = clampf(pitch/8.,0.,1.)
			if pitch>=8. and g.velocity.y>0.: _complete(g)
		1:
			progress = clampf(absf(bank)/30.,0.,1.)
			if absf(bank)>=30.: _complete(g)
		2:
			var error := maxf(absf(bank),absf(pitch)) if g.expert else absf(bank)
			var level := Input.is_action_pressed("reset_roll") or (Input.is_action_pressed("yaw_left") and Input.is_action_pressed("yaw_right"))
			if not g.expert: level = absf(roll)<.1
			hold = hold+dt if level and error<5. else 0.
			progress = 1.-clampf((error-5.)/30.,0.,1.) if level else 0.
			if hold>=.15: _complete(g)
		3:
			progress = 0.
			if g.human:
				_previous = g.pos
				lateral = 0.
				_complete(g)
		4:
			if not g.human:
				release()
				step = 3
				progress = 0.
				lateral = 0.
				return
			# Project each step onto the current horizontal right vector. Turning
			# alone, forward momentum and vertical motion cannot finish the task.
			if absf(roll)>.08:
				var right: Vector3 = g.planar(g.front).cross(Vector3.UP)
				lateral += (g.pos-_previous).dot(right)
			_previous = g.pos
			progress = clampf(absf(lateral)/30.,0.,1.)
			if progress>=1.: _complete(g)
		5:
			progress = 0.
			if not g.human: _complete(g)

func _cue(g) -> Array:
	var pad: bool = g.host.pad
	var swap := "X" if pad else "V"
	var side := "左摇杆 ← →" if pad else "A / D"
	var restore := "LB + RB" if pad else "Z"
	if g.down: return ["重新准备","","正在返回试飞起点"]
	if g.detach>0.: return ["离开吊舱","","等镜头跟上搭档"]
	if g.return_t>0.: return ["战机接应","","等搭档回到吊舱"]
	if done: return ["试飞完成","B" if pad else "Esc","返回简报，或留在这里继续飞行"]
	if g.human and step<3: return ["切回战机",swap,"先完成战机姿态训练"]
	match step:
		0:
			if g.expert and absf(g.bank)>1.2:
				return ["先摆平机翼",restore,"按住直到机翼恢复水平"]
			return ["抬起机头","左摇杆 ↓" if pad else "S / ↓","抬头爬升，俯仰达到 +8° 后松开"]
		1: return ["滚转战机" if g.expert else "向一侧转弯",side,"向左或向右倾斜至 30° 后松开"]
		2:
			if g.expert: return ["恢复平飞",restore,"按住至坡度和俯仰都小于 5°"]
			return ["摆平机翼","松开","停止转向，等机翼自动回平"]
		3: return ["交给"+["灵梦","魔理沙"][g.host.pilot],swap,"让搭档离开吊舱，接手飞行"]
		4: return ["侧向移动",side,"向左或向右平移 30 米"]
	return ["切回战机",swap,"等待战机接应"]

func draw(ui,g):
	if not g: return
	var h = g.host
	if h.cockpit and not g.human and not g.lock_cam:
		preload("res://cockpit.gd").draw_seat(ui,g)
	ui.box(0,0,1600,100,INK)
	ui.emblem(54,50,96)
	ui.txt(170,37,"FLIGHT TRAINING    /    "+("EXPERT" if g.expert else "STANDARD"),15,MINT,true)
	ui.txt(169,78,"操控试飞",28,PALE,true)
	ui.txt(330,76,h.PLANES[h.plane]+"    ×    "+h.PARTNERS[h.pilot],19,MUTED)
	ui.button_(1170,28,150,("Y" if h.pad else "R")+"    重试",Callable(h,"restart_lesson"))
	ui.button_(1334,28,212,("B" if h.pad else "Esc")+"    返回简报",Callable(h,"leave_lesson"))
	var cue := _cue(g)
	ui.box(54,656,557,194,INK)
	ui.box(54,656,4,194,MINT if done else GOLD)
	ui.txt(82,696,"%02d   /   06"%mini(step+1,TOTAL),19,MINT,true)
	for i in TOTAL:
		var c := MINT if i<step else GOLD if i==step else LINE
		ui.box(195+65*i,685,57,5,c)
	ui.txt(82,750,cue[0],34,MINT if done else PALE,true)
	if _pulse>0.: ui.txt(579,744,"✓   GOOD",17,Color(MINT,_pulse/.55),true,2)
	if cue[1]:
		ui.draw_rect(KEYCAP,MINT if done else GOLD)
		ui.txt(161,806,cue[1],21,ui.DARK,true,1)
		ui.host.clicks.append([KEYCAP,Callable(self,"_prompt").bind(g)])
	ui.txt(260 if cue[1] else 82,805,cue[2],18,PALE)
	ui.box(58,846,553,4,LINE)
	ui.box(58,846,553*progress,4,MINT)
	if g.human or g.detach>0. or g.return_t>0.:
		ui.box(1207,720,339,130,INK)
		var name_: String = ["HAKUREI REIMU","KIRISAME MARISA"][h.pilot] if g.human else "DUET 07"
		ui.txt(1234,760,name_,16,MINT,true)
		var value := "%d km/h"%roundi(g.velocity.length()*3.6)
		if g.detach>0. or g.return_t>0.: value = "%d %%"%roundi(_transfer*100.)
		elif step in [4,5]: value = "%02d   /   30 m"%mini(30,roundi(absf(lateral)))
		ui.txt(1234,818,value,32,PALE,true)
	else:
		_instruments(ui,g)

func _instruments(ui,g):
	ui.box(1112,656,434,194,INK)
	var center := Vector2(1208,750)
	ui.draw_circle(center,65,Color("102d43"))
	ui.draw_arc(center,65,0.,TAU,64,LINE,1.8,true)
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		ui.bar(center-axis*60,center+axis*60,LINE)
		for n in [-2,-1,1,2]:
			var point: Vector2 = center+axis*n*19
			ui.draw_circle(point,2,MUTED)
	if step<2 and not (step==0 and g.expert and absf(g.bank)>1.2):
		for axis in ([Vector2.DOWN] if not step else [Vector2.LEFT,Vector2.RIGHT]):
			var point: Vector2 = center+axis*61.
			var tangent: Vector2 = axis.orthogonal()*7.
			ui.bar(point,point-axis*10.+tangent,MINT,3.)
			ui.bar(point,point-axis*10.-tangent,MINT,3.)
	var cursor := Vector2(Input.get_axis("roll_left","roll_right"),Input.get_axis("pitch_down","pitch_up")).limit_length()
	ui.bar(center,center+cursor*53.,GOLD,2.)
	ui.draw_circle(center+cursor*53.,7.,GOLD)
	ui.txt(1208,837,"L   /   STICK" if g.host.pad else "W A S D",14,MUTED,true,1)
	for i in 3:
		var y := 705+i*52
		ui.txt(1302,y,["坡度","俯仰","升降率"][i],17,MUTED)
		var number: String = ["%+.1f°"%bank,"%+.1f°"%pitch,"%+d m/s"%roundi(g.velocity.y)][i]
		ui.txt(1518,y,number,22,MINT if step==2 or (i==0 and step==1) or (i==1 and step==0) else PALE,true,2)
		if i<2: ui.box(1302,y+16,216,1,LINE)
