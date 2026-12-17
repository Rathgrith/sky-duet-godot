extends "res://logbook/records.gd"
## Page state is independent of the last debrief. Browsing another mission
## or difficulty must never move the benchmark on the results screen.
# Existing record keys and report indices remain stable across the update.
const DISPLAY:=[0,1,2,3,9,10,4,5,6,7,8]
func adjacent(delta:int)->int:
	return DISPLAY[posmod(DISPLAY.find(index)+delta,DISPLAY.size())]

var index:=0
var level:=1
var slot:=0
var expanded:=false
var from_result:=false
var changed:=.0
var cursor:=Vector2(-1.,-1.)
var focus:=[.0,.0,.0,.0]
var last_draw:=.0
var stick:=[false,false]
var page
var next_cue:=0
var side:=false

func _chime(a,key:String):
	if not a is Node or not a.is_inside_tree() or a.volume<=0:return
	var clock:=Time.get_ticks_msec()
	if key=="medal":
		if clock<next_cue:return
		side=not side
		key="high" if side else "low"
		next_cue=clock+86
	else:next_cue=clock+330
	var cue:="book_"+key
	if not a.audio.sounds.has(cue):a.audio.sounds[cue]=load("res://logbook/"+key+".res")
	a.audio.play(cue,-3.)

func finish(a,g)->Dictionary:
	var once:=_last_id
	var result:=super.finish(a,g)
	if result and result.improved and _last_id!=once:_chime(a,"best" if result.previous.wins else "first")
	return result

var pad:=false

func level_x()->int:
	return 958 if pad else 979

func open(a,after_sortie:bool):
	if not page:page=preload("res://logbook/panel.gd").new()
	from_result=after_sortie
	expanded=false
	changed=.0
	last_draw=-1.
	stick=[false,false]
	cursor=Vector2(-1.,-1.)
	level=report.difficulty if from_result and report else a.difficulty
	index=IDS.find(report.id) if from_result and report else -1
	slot=0
	if index<0:
		index=0
		for i in IDS.size():
			if row(IDS[i],level).wins:
				index=i
				break
	else:
		for i in KEYS.size():
			if KEYS[i] in report.improved:
				slot=i
				break
	for i in 4:focus[i]=float(slot==i)

func show(hud,a):
	if not page:open(a,false)
	var blend:=1.-exp(-18.*maxf(0.,a.page_time-last_draw))
	for i in 4:
		var target:=1.5 if not a.pad and _medal(i).has_point(cursor) and (not expanded or i==slot) else float(i==slot)
		focus[i]=lerpf(focus[i],target,blend)
	last_draw=a.page_time
	pad=a.pad
	page.render(hud,a,self)

func _medal(i:int)->Rect2:
	return Rect2(501,305,313,496) if expanded else Rect2(501+252.75*i,305,252.75,361)

func _select(a,kind:String,n:=0):
	match kind:
		"exit":
			if not expanded:
				a.leave_archive()
				return
			expanded=false
			a.audio.play("move",-10.,.82)
		"toggle":
			expanded=not expanded
			a.audio.play("ok")
		"medal":
			var next:=posmod(n,4)
			if next==slot:_select(a,"toggle")
			else:
				slot=next
				_chime(a,"medal")
		"mission","level":
			if kind=="mission":index=posmod(n,IDS.size())
			else:level=posmod(n,3)
			changed=a.page_time
			a.audio.play("move")

func _click(a,p:Vector2):
	if Rect2(1390,42,137,58).has_point(p) or Rect2(501,835,133,50).has_point(p):_select(a,"exit")
	elif Rect2(319,835,183,50).has_point(p):_select(a,"toggle")
	elif Rect2(level_x(),47,309,50).has_point(p):_select(a,"level",floori((p.x-level_x())/103.))
	elif Rect2(level_x()-74,47,74,50).has_point(p):_select(a,"level",level-1)
	elif Rect2(level_x()+309,47,74,50).has_point(p):_select(a,"level",level+1)
	else:
		for i in IDS.size():
			if page.mission_rect(i).has_point(p):
				_select(a,"mission",i)
				return
		for i in 4:
			if (not expanded or slot==i) and _medal(i).has_point(p):
				_select(a,"medal",i)
				return

func input(a,event:InputEvent)->bool:
	if not page:return false
	if event is InputEventMouseMotion:
		cursor=event.position
		return true
	if event is InputEventMouseButton and event.pressed:
		cursor=event.position
		match event.button_index:
			MOUSE_BUTTON_LEFT:_click(a,cursor)
			MOUSE_BUTTON_RIGHT:_select(a,"exit")
			MOUSE_BUTTON_WHEEL_DOWN:_select(a,"mission",adjacent(1))
			MOUSE_BUTTON_WHEEL_UP:_select(a,"mission",adjacent(-1))
		return true
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:return false
		if absf(event.axis_value)<.3:stick[event.axis]=false
		elif absf(event.axis_value)>.62 and not stick[event.axis]:
			stick[event.axis]=true
			var d:=1 if event.axis_value>0. else -1
			if event.axis==JOY_AXIS_LEFT_Y:_select(a,"mission",adjacent(d))
			else:_select(a,"medal",slot+d)
		return true
	if not event.is_pressed():return false
	var k
	if event is InputEventJoypadButton:
		k={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_RIGHT_STICK:KEY_G,
			JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}.get(event.button_index)
	elif event is InputEventKey:
		k=event.keycode if event.keycode else event.physical_keycode
		if event.echo and k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_G,KEY_ESCAPE,KEY_BACKSPACE]:return true
	cursor=Vector2(-1.,-1.)
	match k:
		KEY_ESCAPE,KEY_G,KEY_BACKSPACE:_select(a,"exit")
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_select(a,"toggle")
		KEY_Q:_select(a,"level",level-1)
		KEY_E:_select(a,"level",level+1)
		KEY_W,KEY_UP:_select(a,"mission",adjacent(-1))
		KEY_S,KEY_DOWN:_select(a,"mission",adjacent(1))
		KEY_A,KEY_LEFT:_select(a,"medal",slot-1)
		KEY_D,KEY_RIGHT:_select(a,"medal",slot+1)
		KEY_TAB:_select(a,"medal",slot+(-1 if event.shift_pressed else 1))
		_:return false
	return true
