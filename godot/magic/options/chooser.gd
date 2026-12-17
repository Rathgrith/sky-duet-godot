extends RefCounted
## Transient briefing drawer. Only a confirmed selection touches the profile.
const Rack=preload("res://magic/options/rack.gd")
var studio=preload("res://magic/ordnance/turntable.gd").new()
var cursor:=-1
var resume:=false
var repeat:=0.

func open(h):
	cursor=h.sp_mode
	studio.open(h)
	studio.select(h,cursor)
	repeat=.16
	h.clicks.clear()
	resume=h.page=="brief" and h.mission==0 and not h.hud.air_brief.done and not h.hud.air_brief.paused
	if resume:h.hud.air_brief.toggle(h)
	h.audio.play("move")

func close(h,apply:bool):
	if cursor<0:return
	if apply and Rack.compatible(h.plane,cursor):
		h.sp_mode=cursor
		h.save()
	if resume:h.hud.air_brief.toggle(h)
	studio.close()
	cursor=-1
	resume=false
	h.clicks.clear()
	h.stick_hold=.18
	h.audio.play("ok" if apply else "move")

func select(h,i:int):
	cursor=i
	close(h,true)

func handle(h,dt:float)->bool:
	if h.page not in ["brief","drills"]:return false
	if h.page=="brief" and h.mission==0 and h.hud.air_brief.pair.viewport:return false
	if cursor<0:
		if not Input.is_action_just_pressed("sp_pick"):return false
		open(h)
		return true
	studio.tick(dt)
	if Input.is_action_just_pressed("cancel"):close(h,false)
	elif Input.is_action_just_pressed("confirm"):close(h,true)
	else:
		var delta:=int(Input.is_action_just_pressed("nav_down") or Input.is_action_just_pressed("nav_right") or Input.is_action_just_pressed("sp_pick"))-int(Input.is_action_just_pressed("nav_up") or Input.is_action_just_pressed("nav_left"))
		if h.device>=0:
			repeat-=dt
			var axis:=Input.get_joy_axis(h.device,JOY_AXIS_LEFT_Y)
			if absf(axis)<.3:repeat=0.
			elif absf(axis)>.65 and repeat<=0.:
				delta=1 if axis>0. else -1
				repeat=.24
		if delta:
			cursor=Rack.next(h.plane,cursor,delta)
			studio.select(h,cursor)
			h.audio.play("move")
	return true

func draw(ui,h):
	var x:=454. if h.mission==1 else 564.
	var y:=51.
	if h.page=="drills":
		x=1071.
		y=103.
	var text:String=("RT" if h.pad else "G")+"   SP   "+h.sp_name()+"   ›"
	ui.button_(x,y,198,text,open.bind(h))
	if cursor<0:return
	h.clicks.clear()
	studio.select(h,cursor)
	ui.box(0,0,1600,900,Color("020b19d6"))
	ui.box(183,146,1234,608,Color("071627"))
	var accent:Color=Rack.INK[cursor]
	ui.box(183,146,1234,3,accent)
	ui.accent(233,209,h.PLANES[h.plane]+"     /     特殊武装",accent)
	ui.txt(664,209,"冷却",17,Color("9fbdd5"),true,2)
	var pool:Array=Rack.POOLS[h.plane]
	for row in pool.size():
		var i:int=pool[row]
		var y0:=238.+77.*row
		var active:=i==cursor
		var tint:Color=Rack.INK[i]
		var ink:=Color("091827") if active else Color("eff8ff")
		var rect:=Rect2(232,y0,458,69)
		ui.draw_rect(rect,tint if active else Color("11283d"))
		if rect.has_point(ui.get_local_mouse_position()) and not h.pad:ui.draw_rect(rect,tint,false,1.5)
		if h.sp_mode==i:ui.draw_circle(Vector2(249,y0+35),4.,ink if active else tint)
		ui.txt(266,y0+41,Rack.code(i),16,ink if active else tint,true)
		ui.txt(332,y0+43,Rack.title(i,h.plane),24,ink,true)
		if row==0 or row==pool.size()-1:
			ui.txt(495,y0+40,"原厂" if row==0 else "专属",15,ink if active else tint,true)
		ui.txt(664,y0+42,"6 格" if i==1 else "%.1f s"%Rack.cooldown(i,h.plane),20,ink,true,2)
		h.clicks.append([rect,select.bind(h,i)])
	ui.bar(Vector2(721,194),Vector2(721,649),Color("233b53"))
	ui.accent(763,209,Rack.code(cursor)+"    /    "+Rack.title(cursor,h.plane),accent)
	ui.txt(1360,209,"已装备" if h.sp_mode==cursor else "预览",17,accent,true,2)
	for j in 3:
		ui.draw_arc(Vector2(1059,402),86.+j*48.,0.,TAU,88,Color("1a354b"),1.,true)
	if studio.pane:ui.draw_texture_rect(studio.pane.get_texture(),studio.AREA,false)
	ui.txt(1059,609,Rack.description(cursor,h.plane),22,Color("e1effa"),true,1)
	ui.bar(Vector2(232,656),Vector2(1364,656),Color("233b53"))
	ui.txt(233,710,"左摇杆  选择      A  装备      B  返回" if h.pad else "↑ ↓  选择       Enter  装备       Esc  返回",19,Color("cddfea"),true)
	ui.txt(1360,710,"LB / RB  旋转模型" if h.pad else "Q / E  或拖动旋转模型",18,accent,true,2)
	for r in [Rect2(0,0,1600,146),Rect2(0,754,1600,146),Rect2(0,146,183,608),Rect2(1417,146,183,608)]:
		h.clicks.append([r,close.bind(h,false)])
