extends Node
## Occurrences, not clip IDs, identify transmissions. A checkpoint can restore
## several calls with the same timestamp, or a pilot can speak a line twice.
const Catalog=preload("res://airwaves/catalog.gd")
const Sheet=preload("res://assets/ui/airwaves.webp")
const Badges=preload("res://cinema/insignia.gd")
const Portraits={
	"marisa":preload("marisa.res"),"reimu":preload("reimu.res"),"crane":preload("crane.res")
}
const KEYS={KEY_UP:"up",KEY_DOWN:"down",KEY_W:"up",KEY_S:"down",KEY_TAB:"down",
	KEY_A:"left",KEY_LEFT:"left",KEY_RIGHT:"right",KEY_D:"right",
	KEY_ESCAPE:"back",KEY_BACKSPACE:"back",KEY_SPACE:"toggle",KEY_ENTER:"toggle",
	KEY_KP_ENTER:"toggle",KEY_X:"sort",KEY_R:"sequence",KEY_Q:"bandPrev",KEY_E:"bandNext"}
const PAD={JOY_BUTTON_A:"toggle",JOY_BUTTON_B:"back",JOY_BUTTON_X:"sort",JOY_BUTTON_Y:"sequence",
	JOY_BUTTON_LEFT_SHOULDER:"bandPrev",JOY_BUTTON_RIGHT_SHOULDER:"bandNext",
	JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",
	JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_START:"back"}
var board=preload("board.gd").new()
var camera=preload("studio.gd").new()
var player=AudioStreamPlayer.new()
var entries:Array=[]
var groups=[]
var group="all"
var chosen={}
var clip_start:=0.
var queue=[]
var ordered=[]
var latest=true
var active=false
var chain=false
var from_result=false
var offset=0.
var duration=0.
var portraits={}
var peaks={}
var held=""
var repeat=0.
var scrub=false
var resume=false
var dragging=false
var ruler=0.
var archive=false
var clock=0.

func _ready():
	add_child(player)
	add_child(camera)

func portrait(key):
	var voice=Catalog.VOICE.get(key,key)
	if not Catalog.CREW.has(voice): return null
	if not portraits.has(voice):
		if voice in Badges.MARKS:
			portraits[voice]=Badges.make(voice)
		elif voice in Portraits:
			portraits[voice]=ImageTexture.create_from_image(Portraits[voice])
		else:
			var tex=AtlasTexture.new()
			tex.atlas=Sheet
			var n=Catalog.CREW[voice].tile
			var size=Sheet.get_size()*.5
			tex.region=Rect2((Vector2(n%2,n>>1)+Vector2(.019,.019))*size,size*.962)
			tex.filter_clip=true
			portraits[voice]=tex
	return portraits[voice]

func face(key):
	if camera.ready_for(key): return camera.view.get_texture()
	return portrait(key)

func record(a,key,at=-1.):
	if not a.audio.lines.has(key) or not key in Catalog.VOICE: return
	var line=a.audio.lines[key]
	var info=Catalog.CREW[line[0]]
	if at<0.: at=a.game.time if is_instance_valid(a.game) else 0.
	entries.append({"key":key,"index":entries.size(),"at":at,"speaker":line[0],
		"text":line[1],"japanese":Catalog.TEXT[key],"start":line[2],"duration":line[3],
		"info":info,"call":info.call,"group":info.group,"ink":Color(info.ink),"name":info.name})

func stop():
	player.stop()
	active=false
	chain=false

func close(_a):
	stop()
	archive=false
	held=""
	scrub=false
	dragging=false
	camera.hide_face()

func reset(a):
	close(a)
	chosen={}
	queue=[]
	ordered=[]
	entries=[]
	duration=0.
	offset=0.

func open(a,result:bool):
	close(a)
	from_result=result
	archive=true
	groups=["all"]
	for band in Catalog.BANDS:
		if entries.any(func(item):return item.group==band): groups.append(band)
	latest=true
	group="all"
	queue=entries.duplicate()
	_order()
	board.reset()
	if queue: _select(queue.back())
	_pose(a)

func replay(a):
	if active:
		stop()
	elif entries:
		queue=entries.duplicate()
		_select(entries.back())
		_play(a)

func _order():
	ordered=queue.duplicate()
	if latest: ordered.reverse()

func _select(entry):
	stop()
	offset=0.
	chosen=entry
	duration=entry.duration
	board.flash=0.
	board.reveal(self)

func enabled(a):
	return not chosen.is_empty() and a.volume>0 and a.radio_level>0 and a.audio.radio.stream!=null

func _play(a):
	if not enabled(a):
		stop()
		return
	if offset>=duration-.001: offset=0.
	player.stop()
	player.stream=a.audio.reel(chosen.start)
	clip_start=a.audio.local_time(chosen.start)
	player.volume_db=linear_to_db(a.radio_level/9.)
	player.play(clip_start+offset)
	active=true

func _pause():
	if active:
		offset=clampf(player.get_playback_position()-clip_start,offset,duration)
		player.stop()
		active=false

func _next(a):
	offset=duration
	var i=queue.find(chosen)+1
	if chain and i>0 and i<queue.size():
		_select(queue[i])
		chain=true
		_play(a)
	else: stop()

func seek(a,seconds):
	if not chosen or not is_finite(seconds): return
	offset=clampf(seconds,0.,duration)
	if active:
		if offset>=duration: _next(a)
		else: _play(a)
	_pose(a)

func action(a,cmd):
	if cmd=="back":
		a.leave_archive()
		return
	if not chosen: return
	scrub=false
	dragging=false
	if cmd.begins_with("listen-"):
		var i=cmd.trim_prefix("listen-").to_int()
		if i<0 or i>=entries.size() or entries[i] not in queue: return
		if chosen.index!=i: _select(entries[i])
		cmd="toggle"
	match cmd:
		"toggle":
			if active: _pause()
			else: _play(a)
		"sequence":
			if chain: stop()
			elif enabled(a):
				_select(queue[0])
				chain=true
				_play(a)
		"older","newer":
			var i=queue.find(chosen)+(1 if cmd=="newer" else -1)
			if i>=0 and i<queue.size():
				var keep=chain
				_select(queue[i])
				chain=keep
				_play(a)
		"up","down":
			var i=posmod(ordered.find(chosen)+(1 if cmd=="down" else -1),ordered.size())
			if ordered[i]!=chosen:
				_select(ordered[i])
				a.audio.play("move",-14)
		"sort":
			latest=not latest
			_order()
		"left","right":
			if enabled(a): seek(a,offset+(.5 if cmd=="right" else -.5))
		_:
			var band=cmd.trim_prefix("band-")
			if cmd in ["bandPrev","bandNext"]:
				band=groups[posmod(groups.find(group)+(1 if cmd=="bandNext" else -1),groups.size())]
			if band in groups and group!=band:
				group=band
				queue=entries.filter(func(item):return group=="all" or item.group==group)
				_order()
				_select(chosen if chosen in queue else ordered[0])
	board.reveal(self)
	_pose(a)

func _pose(a):
	if not chosen: return
	if a.radio_face==0 and "pilot" in chosen.info and (archive or active):
		camera.pose(a,chosen,offset,active)
	else: camera.hide_face()

func tick(a,dt):
	clock+=dt
	board.flash+=dt
	if held and archive:
		repeat-=dt
		if repeat<=0.:
			action(a,held)
			repeat=.13
	if active:
		if not enabled(a): stop()
		else:
			offset=maxf(offset,player.get_playback_position()-clip_start)
			if offset>=duration or not player.playing: _next(a)
	_pose(a)

# The bank's envelope is measured from the Japanese recording every 3 ms.
# Normalize each clip separately, independent of gain or hover selection.
func waveform(a,key,count=68) -> PackedFloat32Array:
	var tag=key+"@"+str(count)
	if tag in peaks: return peaks[tag]
	var bars=PackedFloat32Array()
	if not a.audio.lines.has(key) or count<=0: return bars
	bars.resize(count)
	var levels=a.audio.levels
	var row=a.audio.lines[key]
	var start=roundi(row[2]/.003)
	var n=roundi(row[3]/.003)
	var k=start
	var peak=0.
	for i in count:
		var limit=mini(levels.size(),start+floori(float(n)*(i+1)/count))
		var high=0
		while k<limit:
			high=maxi(high,levels[k])
			k+=1
		bars[i]=high
		peak=maxf(peak,high)
	if peak>0.:
		for i in count: bars[i]/=peak
	peaks[tag]=bars
	return bars

func _drag(a,pos):
	if scrub: seek(a,(pos.x-board.TRACK.position.x)/board.TRACK.size.x*duration)
	elif dragging: board.slide(self,pos.y-ruler)

func input(a,event) -> bool:
	var cmd=""
	if event is InputEventKey and event.pressed:
		cmd=KEYS.get(event.keycode,KEYS.get(event.physical_keycode,""))
		if event.echo and cmd not in ["left","right","up","down"]: return true
		a.pad=false
	elif event is InputEventJoypadButton and event.pressed:
		a.pad=true
		cmd=PAD.get(event.button_index,"")
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var vertical=event.axis==JOY_AXIS_LEFT_Y
		if absf(event.axis_value)>.6:
			a.pad=true
			var dir=("up" if event.axis_value<0 else "down") if vertical else ("left" if event.axis_value<0 else "right")
			if held!=dir:
				held=dir
				repeat=.34
				cmd=dir
		elif absf(event.axis_value)<.32 and vertical==(held in ["up","down"]): held=""
	elif event is InputEventMouse:
		board.mouse=event.position
		if event is InputEventMouseMotion:
			_drag(a,event.position)
			return true
		a.pad=false
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			board.scroll(self,1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				cmd=board.hit()
				if cmd=="scrub" and enabled(a):
					resume=active
					_pause()
					scrub=true
					_drag(a,event.position)
					return true
				if cmd=="scroll":
					dragging=true
					ruler=event.position.y-board.thumb.position.y if board.thumb.has_point(event.position) else board.thumb.size.y*.5
					_drag(a,event.position)
					return true
			else:
				_drag(a,event.position)
				if scrub and resume and offset<duration: _play(a)
				scrub=false
				dragging=false
	if cmd: action(a,cmd)
	return true

func show(hud,a):
	board.paint(hud,a,self)
