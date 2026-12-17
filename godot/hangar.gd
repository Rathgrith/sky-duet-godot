extends Node3D
## Local inspection, painting and portrait sessions. Only confirmed pairings
## update the profile. The portrait camera has its own weather and leader.
const Aircraft=preload("res://aircraft.gd")
const Stage=preload("res://hangar/stage.gd")
const UI=preload("res://hangar/instruments.gd")
const NAMES=["Su-35","F/A-18F","F-14","Rafale"]
const LABELS=["FLANKER-E","SUPER HORNET","TOMCAT","RAFALE"]
const PILOTS=["博丽灵梦","雾雨魔理沙"]
const COLOURS=["博丽朱印","夜樱","原厂涂装","黄金彗星","星图","原厂涂装"]
const RIVAL_HINTS=["01   云顶战击落两架近卫","02   击破首座核心，速攻除外","03   击破两座冰锚","04   收齐四枚碎片"]
const SHOTS=["前侧","侧面","后侧","正面"]
const CAMERAS=["全景","俯视","尾徽","后方","舱盖"]
const LIGHTS=["影棚","云海","晚霞","月夜"]
const LENSES=[Vector3(.89,.36,1.),Vector3(PI*.5,.195,1.),Vector3(2.54,.34,1.),Vector3(0.,.153,1.)]
const ZOOMS=[Vector3(1.02,.626,1.225),Vector3(0,1.54,2.4),Vector3(1.22,.281,.425),Vector3(PI,.29,.86),Vector3(.926,.247,.315)]
var host
var stage=Stage.new()
var cam=Camera3D.new()
var gui=UI.new()
var mode="crew"
var last="crew"
var plane=-1
var pilot=0
var jet
const Mount=preload("res://magic/ordnance/mount.gd")
var equipment
var mirror_equipment
var reflection
var stand
var pair=[]
var photoset=false
var solo=false
var twin_falls=false
var moon=false
var spin=false
var hidden=false
var compare=false
var flying=false
var lens=0
var lights=0
var finish=0
var card=0
var elapsed=0.
var entered=0.
var toast=""
var notice=0.
var orbit=Vector3(.87,.32,1.)
var aim=orbit
var crew_view=orbit
var lock_time=0.
var pending=false
var capturing=false
var dragging=false
var travelled=0.
var press_point=Vector2.ZERO
var offset=Vector3.ZERO
var hits=[]
var stick_delay=0.
var pan=Vector2.ZERO
var near_point=Vector3.ZERO
var stored_path=""
var group_origin=Vector3(0,2.36,0)
var easing=0.

func setup(app,duet:bool):
	host=app
	photoset=duet
	moon=host.night
	pilot=host.pilot
	card=host.plane
	add_child(stage)
	stage.build()
	add_child(cam)
	cam.near=.039
	cam.far=650.
	cam.current=true
	for i in 2:
		var actor=Aircraft.make_pilot(i)
		pair.append(actor)
		add_child(actor)
	stage.night=float(moon)
	_select(host.plane,pilot)
	_open("pair" if duet else "crew")
	orbit=aim
	tick(0.)

func _select(index,person,preview=-1):
	pilot=posmod(person,2)
	index=posmod(index,4)
	if plane!=index:
		if jet:
			jet.queue_free()
			stand.queue_free()
			reflection.queue_free()
		plane=index
		jet=Aircraft.make_jet(index,0)
		add_child(jet)
		stand=stage.stand(plane)
		reflection=Aircraft.make_jet(index,0)
		stage.room.add_child(reflection)
		equipment=Mount.new()
		mirror_equipment=Mount.new()
		equipment.attach(jet,index,host.sp_for(index))
		mirror_equipment.attach(reflection,index,host.sp_for(index))
		Aircraft.park(reflection,true)
		for node in reflection.find_children("*","MeshInstance3D",true,false):
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	finish=worn() if preview<0 else posmod(preview,Aircraft.SWATCHES)
	compare=false
	_coat()
	easing=.23
	lock_time=.4

func worn()->int:
	var id:=Aircraft.finish(host.livery,plane,pilot)
	return id%3 if id<Aircraft.RIVAL_BASE else 3+id-Aircraft.RIVAL_BASE

func unlocked(i:int)->bool:
	return i<3 or host.rivals.owns(i-3)

func label(i:int)->String:
	return COLOURS[pilot*3+i] if i<3 else host.rivals.NAMES[i-3]

func _preview()->int:
	return finish if mode=="paint" and finish>=3 else -1

func _coat():
	var colour:=Aircraft.material_id(2 if compare else finish,pilot)
	Aircraft.set_livery(jet,colour)
	Aircraft.set_livery(reflection,colour)

func _commit():
	host.plane=plane
	host.pilot=pilot
	card=plane
	host.save()

func _open(screen):
	if mode=="crew" and screen!="crew":
		crew_view=aim
	mode=screen
	entered=elapsed
	spin=false
	hidden=false
	dragging=false
	compare=false
	lens=0
	pan=Vector2.ZERO
	if mode!="pair": _select(host.plane,host.pilot)
	match mode:
		"crew": aim=crew_view
		"paint":
			lights=0
			aim=ZOOMS[0]
		"show": aim=LENSES[0]
		"pair": aim=Vector3(-.025,.046,1.)
		"seat": flying=last=="crew"
	_scene()
	lock_time=.49

func _scene():
	var outside=mode=="pair" or mode=="paint" and lights!=0 or mode=="seat" and flying
	stage.choose(outside,mode=="pair" and twin_falls)
	Aircraft.park(jet,not outside)
	reflection.visible=not outside
	jet.visible=mode!="seat" and not (mode=="pair" and solo)
	for i in 2:
		pair[i].visible=mode=="pair" and (not solo or pilot==i) or mode=="crew" and i==pilot
		if pair[i].broom: pair[i].broom.visible=mode=="pair"

func _back():
	if mode=="paint" and compare:
		compare=false
		_coat()
	elif mode=="seat": _open(last)
	elif mode in ["show","paint"]: _open("crew")
	else: host.title()

func _fly(trial):
	if mode=="crew": _select(host.plane,host.pilot)
	_commit()
	host.title()
	if trial:
		host.mission=2
		if mode=="crew" and host.has_method("go"):
			host.go("spaces",host.airspace)
		else:
			host.airspace=0
			host.launch()
	else:
		if host.mission==2:host.mission=0
		host.briefing()

func _confirm():
	match mode:
		"crew":
			if card<6:
				var pos=card
				_commit()
				card=pos
				_message("编队已保存")
			elif card==6: _difficulty(1)
			else: _fly(false)
		"paint":
			if compare:
				compare=false
				_coat()
			elif not unlocked(finish):
				_message("接受挑战并亲自击落 "+host.rivals.IDS[finish-3]+"，即可装备这款涂装")
			else:
				if host.livery.size()<8:
					var pairs:=[]
					for i in 8:pairs.append(Aircraft.finish(host.livery,i>>1,i%2)%3)
					host.livery=pairs
				host.livery[plane*2+pilot]=finish
				_commit()
				_message("已装备   "+label(finish))
				_open("crew")
		"seat":
			host.cockpit=true
			_commit()
			_open("crew")
		"show": spin=not spin
		"pair": hidden=not hidden

func _difficulty(dir):
	host.difficulty=posmod(host.difficulty+dir,3)
	host.save()

func _focus(index):
	if index<0 or index>7:return
	card=index
	_select(card if card<4 else host.plane,card-4 if card in [4,5] else host.pilot)
	_scene()

func _view(num):
	lens=posmod(num,5 if mode=="paint" else 4)
	spin=false
	aim=ZOOMS[lens] if mode=="paint" else LENSES[lens]
	lock_time=.61

func _step(dx,dy):
	match mode:
		"crew":
			if card==6 and dx: _difficulty(dx)
			elif dy: _focus(posmod(card+dy,8))
			elif dx: _focus(posmod(card+dx,4) if card<4 else 4+posmod(card-4+dx,2) if card<6 else 0)
		"pair":
			if dx: _select(plane,1-pilot)
			if dy: twin_falls=not twin_falls
			_scene()
			lock_time=.71
		"paint":
			_select(plane+dy,pilot,posmod(finish+dx,Aircraft.SWATCHES) if dx else _preview())
			_scene()
		"show","seat":
			if dx:
				_select(plane+dx,pilot)
				_commit()
				_scene()
			if dy and mode=="show": _view(lens+dy)

func _command(cmd):
	if not host or is_queued_for_deletion() or capturing:return
	host.audio.play("ok" if cmd in ["accept","save","fly"] else "move",-12.)
	match cmd:
		"back": _back()
		"accept": _confirm()
		"fly": _fly(true)
		"brief": _fly(false)
		"sp":
			var mode_id:int=host.Rack.next(plane,host.sp_for(plane))
			host.sp_rack.select(plane,mode_id)
			equipment.equip(mode_id)
			mirror_equipment.equip(mode_id)
			host.save()
			_message(host.sp_name(plane)+"    /    "+host.Rack.description(mode_id,plane))
		"show","paint": _open(cmd)
		"seat":
			last=mode
			_open("seat")
		"altitude":
			flying=not flying
			_scene()
			pan=Vector2.ZERO
			entered=elapsed
		"cloud","falls":
			twin_falls=cmd=="falls"
			_scene()
		"solo":
			solo=not solo
			_scene()
			lock_time=.63
		"other":
			_select(plane,1-pilot,_preview())
			_scene()
		"compare":
			compare=not compare
			_coat()
		"save": pending=true
		"folder":
			if stored_path!="": OS.shell_open(stored_path)
		"spin": spin=not spin
		"hide": hidden=not hidden
		"weather":
			if mode=="paint":
				lights=posmod(lights+1,4)
				_scene()
			else:
				moon=not moon
				if not photoset:
					host.night=moon
					host.save()
			lock_time=.88
		"up": _step(0,-1)
		"down": _step(0,1)
		"left": _step(-1,0)
		"right": _step(1,0)
		"reset":
			aim=Vector3(-.025,.046,1.) if mode=="pair" else crew_view if mode=="crew" else LENSES[0]
			spin=false
			lens=0
		_:
			var index=cmd.get_slice("/",1).to_int()
			if cmd.begins_with("card/"):
				_focus(index)
				_confirm()
			elif cmd.begins_with("lens/"): _view(index)
			elif cmd.begins_with("swatch/"):
				finish=posmod(index,Aircraft.SWATCHES)
				compare=false
				_coat()
			elif cmd.begins_with("plane/"):
				_select(index,pilot,_preview())
				_scene()
			elif cmd.begins_with("person/"):
				_select(plane,index)
				_scene()

func _key(key,pad):
	var keys={KEY_ESCAPE:"back",KEY_BACKSPACE:"back",KEY_ENTER:"accept",KEY_KP_ENTER:"accept",KEY_UP:"up",KEY_DOWN:"down",KEY_LEFT:"left",KEY_RIGHT:"right",KEY_L:"weather"}
	var buttons={JOY_BUTTON_B:"back",JOY_BUTTON_A:"accept",JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_LEFT_SHOULDER:"weather"}
	match mode:
		"crew":
			keys.merge({KEY_W:"up",KEY_S:"down",KEY_A:"left",KEY_D:"right",KEY_H:"show",KEY_C:"paint",KEY_N:"seat",KEY_F:"fly",KEY_G:"sp"})
			buttons.merge({JOY_BUTTON_BACK:"show",JOY_BUTTON_X:"paint",JOY_BUTTON_RIGHT_STICK:"seat",JOY_BUTTON_START:"fly",JOY_BUTTON_Y:"sp"})
		"show":
			keys.merge({KEY_H:"back",KEY_N:"seat",KEY_SPACE:"spin",KEY_TAB:"hide",KEY_S:"save",KEY_R:"reset"})
			buttons.merge({JOY_BUTTON_BACK:"back",JOY_BUTTON_X:"hide",JOY_BUTTON_Y:"save",JOY_BUTTON_RIGHT_STICK:"seat"})
		"paint":
			keys.merge({KEY_TAB:"other",KEY_SPACE:"compare",KEY_P:"save",KEY_R:"spin",KEY_Q:"lens/"+str(lens-1),KEY_E:"lens/"+str(lens+1),KEY_H:"hide"})
			buttons.merge({JOY_BUTTON_Y:"other",JOY_BUTTON_X:"compare",JOY_BUTTON_RIGHT_STICK:"save",JOY_BUTTON_LEFT_STICK:"spin",JOY_BUTTON_LEFT_SHOULDER:"lens/"+str(lens-1),JOY_BUTTON_RIGHT_SHOULDER:"lens/"+str(lens+1),JOY_BUTTON_BACK:"weather"},true)
		"pair":
			keys.merge({KEY_C:"solo",KEY_X:"save",KEY_H:"back",KEY_SPACE:"hide",KEY_R:"reset"})
			buttons.merge({JOY_BUTTON_RIGHT_SHOULDER:"solo",JOY_BUTTON_X:"save",JOY_BUTTON_Y:"hide",JOY_BUTTON_BACK:"back"})
		"seat":
			keys.merge({KEY_N:"back",KEY_E:"altitude",KEY_F:"fly",KEY_S:"save",KEY_TAB:"hide"})
			buttons.merge({JOY_BUTTON_RIGHT_SHOULDER:"altitude",JOY_BUTTON_START:"fly",JOY_BUTTON_Y:"save",JOY_BUTTON_RIGHT_STICK:"back",JOY_BUTTON_X:"hide"})
	if not pad and key==KEY_O and mode!="seat" and stored_path!="":return "folder"
	if not pad and mode in ["paint","show"] and key>=KEY_1 and key<=(KEY_5 if mode=="paint" else KEY_4):
		return "lens/"+str(key-KEY_1)
	return (buttons if pad else keys).get(key,"")

func _input(event):
	if not host or is_queued_for_deletion() or elapsed<.1 or capturing:return
	if event is InputEventKey and event.pressed and not event.echo:
		var cmd=_key(event.keycode,false)
		if cmd!="": _command(cmd)
	elif event is InputEventJoypadButton and event.pressed:
		var cmd=_key(event.button_index,true)
		if cmd!="": _command(cmd)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(-.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .1)
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		if event.pressed:
			for hit in hits:
				if hit[0].has_point(event.position):
					_command(hit[1])
					return
			if mode=="crew" and event.double_click:_command("show");return
			dragging=true
			travelled=0.
			press_point=event.position
		else:
			if dragging and travelled<5 and mode=="pair":_command("hide")
			dragging=false
	elif event is InputEventMouseMotion:
		if dragging:
			travelled+=event.relative.length()
			_drag(event.relative*.0051)
		elif mode=="crew":
			for hit in hits:
				if hit[0].has_point(event.position) and hit[1].begins_with("card/"):
					var index=hit[1].get_slice("/",1).to_int()
					if index!=card:_focus(index)
					break

func _drag(d):
	spin=false
	if mode=="seat":
		pan+=d
		return
	aim.x=wrapf(aim.x+d.x,-PI,PI)
	aim.y=clampf(aim.y+d.y,-.53 if stage.outdoor else .059,1.539)
	lock_time=.15

func _zoom(delta):
	if mode=="seat":return
	spin=false
	aim.z=clampf(aim.z*exp(delta),.21 if mode!="pair" else .46,2.65 if mode=="paint" else 2.1)
	lock_time=.17

func _motion(dt):
	var d=host.device
	var right=Vector2.ZERO
	var left=Vector2.ZERO
	var zoom=float(Input.is_key_pressed(KEY_MINUS))-float(Input.is_key_pressed(KEY_EQUAL))
	if d>=0:
		left=Vector2(Input.get_joy_axis(d,JOY_AXIS_LEFT_X),Input.get_joy_axis(d,JOY_AXIS_LEFT_Y))
		right=Vector2(Input.get_joy_axis(d,JOY_AXIS_RIGHT_X),Input.get_joy_axis(d,JOY_AXIS_RIGHT_Y))
		zoom+=Input.get_joy_axis(d,JOY_AXIS_TRIGGER_LEFT)-Input.get_joy_axis(d,JOY_AXIS_TRIGGER_RIGHT)
		if mode=="show":
			zoom+=right.y if absf(right.y)>.15 else 0.
			right=left
		elif mode=="crew":
			stick_delay-=dt
			if left.length()<.3:stick_delay=0
			elif stick_delay<.001 and left.length()>.58:
				_command(("right" if left.x>0 else "left") if absf(left.x)>absf(left.y) else ("down" if left.y>0 else "up"))
				stick_delay=.25
	if mode=="seat":
		if not dragging:
			var look=Vector2(float(Input.is_key_pressed(KEY_O))-float(Input.is_key_pressed(KEY_U)),float(Input.is_key_pressed(KEY_K))-float(Input.is_key_pressed(KEY_I)))
			if right.length()>.13:look=right
			pan=pan.lerp(look*Vector2(2.34,.88),1.-exp(-9.*dt))
		pan=pan.clamp(Vector2(-2.52,-.82),Vector2(2.52,.82))
		return
	if right.length()>.14:_drag(right*dt*1.85)
	if absf(zoom)>.13:_zoom(zoom*dt*.78)

func _message(text):
	toast=text
	notice=3.25

func _capture():
	capturing=true
	pending=false
	var vp=get_viewport()
	var render=SubViewport.new()
	render.world_3d=vp.world_3d
	var size=Vector2(vp.get_visible_rect().size)
	if mode=="show":size=Vector2(DisplayServer.window_get_size())
	if mode=="paint":
		size=Vector2(2560,1440)
	elif mode=="pair":
		size*=2560./maxf(size.x,size.y)
	render.size=Vector2i(size)
	render.msaa_3d=Viewport.MSAA_4X
	render.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(render)
	var camera=Camera3D.new()
	render.add_child(camera)
	camera.global_transform=cam.global_transform
	camera.fov=cam.fov
	camera.near=cam.near
	camera.far=cam.far
	camera.current=true
	if mode=="seat" and host.hud:
		var panel=host.hud.get_script().new()
		render.add_child(panel)
		panel.scale=size/Vector2(1600,900)
		panel.draw.connect(func():gui.seat(panel,self))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img=render.get_texture().get_image()
	render.queue_free()
	var folder=ProjectSettings.globalize_path(host.album.photo_folder if host.album else "user://photos")
	DirAccess.make_dir_recursive_absolute(folder)
	var desc=NAMES[plane].replace("/","-")+"_"+PILOTS[pilot]
	if mode=="paint":desc+="_"+label(2 if compare else finish)+"_"+LIGHTS[lights]+"_"+CAMERAS[lens]
	elif mode=="pair":desc+="_"+("特写" if solo else "双人合影")+"_"+("双瀑" if twin_falls else "云海")
	var stamp=Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_msec()%10000)
	var path=folder.path_join(desc+"_"+stamp+".png")
	if img and img.save_png(path)==OK:
		stored_path=folder
		_message("已保存图片   /   O  打开照片文件夹" if mode!="seat" else "已保存座舱照片")
		host.audio.play("ok")
	else: _message("图片保存失败")
	capturing=false

func _airframe(dt):
	var outside=stage.outdoor
	var spin_angle=sin(elapsed*.61)
	if mode=="pair":
		jet.position=group_origin+Vector3((1.2 if pilot==0 else -1.2)+sin(elapsed*.38),-1.32+spin_angle*.53,27.)
		jet.rotation=Vector3(-.09,.62 if pilot==0 else -.62,.32+.164*spin_angle)
		Aircraft.animate_unit(jet,dt,.1,true)
	else:
		jet.position=group_origin+Vector3.UP*easing*.39
		jet.rotation=Vector3(.028*spin_angle if outside else .0,.0,.06*spin_angle if outside else .0)
		Aircraft.animate_unit(jet,dt,0.,false)
	stand.visible=not stage.outdoor and mode!="seat"
	reflection.visible=stand.visible
	reflection.position=jet.position*Vector3(1,-1,1)
	reflection.basis=Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.BACK)*jet.basis

func _camera(dt):
	cam.v_offset=0.
	var point=group_origin
	var fov=36.
	var d=[26.,22.9,24.1,19.45][plane]
	var close=Vector3.ZERO
	if mode=="pair":
		fov=34.
		d=3.93 if solo else 4.86
		point.y+=.024
	elif mode=="paint":
		if lens==1: close=Vector3(0.,0.,-.18)
		elif lens==2:close=Vector3([2.24,1.62,1.69,.0][plane],Aircraft._CRESTS[plane].y,Aircraft._CRESTS[plane].x)
		elif lens==4:close=Vector3(.0,.917,[-5.43,-4.36,-4.79,-3.68][plane])
		fov=33.
	elif mode=="crew":
		d*=1.34
		close.y=.94
	elif mode=="seat":
		cam.fov=76.
		cam.position=group_origin+Vector3(0,1.21,-4.7)
		cam.basis=Basis(Vector3.UP,PI-pan.x)*Basis(Vector3.RIGHT,-pan.y)*Basis(Vector3.BACK,-.094*sin(elapsed*.48) if flying else 0.)
		return
	near_point=near_point.lerp(close,1. if dt<=0. else 1.-exp(-10.*dt))
	point+=near_point
	var radius=d*orbit.z
	if mode=="paint":
		# Frame the selected aircraft in the free space above the swatches.
		if lens in [0,1]:
			radius*=maxf(1.,1.53/get_viewport().get_visible_rect().size.aspect())
		if not hidden:cam.v_offset=-radius*.046
	if mode=="pair" and not solo: radius*=maxf(1.,1.66/get_viewport().get_visible_rect().size.aspect())
	cam.position=point+Vector3(sin(orbit.x)*cos(orbit.y),sin(orbit.y),-cos(orbit.x)*cos(orbit.y))*radius
	if not stage.outdoor: cam.position.y=maxf(.48,cam.position.y)
	cam.fov=fov
	cam.look_at(point,Vector3.UP)

func _actors(dt):
	for i in 2:
		var actor=pair[i]
		if not actor.visible:continue
		actor.context={"night":moon,"studio":mode=="crew","pair":false,"active":mode=="pair","duet":mode=="pair","rest":float(mode!="pair")}
		Aircraft.animate_unit(actor,dt,.061*sin(elapsed*.97+i),false)
		if mode=="crew":
			actor.position=cam.global_transform*Vector3(1.859,.093,-5.13)
			actor.basis=cam.basis*Basis(Vector3.UP,PI+.186)
		else:
			var side=1. if pilot==i else -1.
			var formation=Vector3(side*(.818 if i==0 else .915),.04*side,-.156*side)
			var start=maxf(0.,1.-elapsed/.84)
			var target=group_origin+formation*(.0 if solo else 1.)+Vector3(side*start*start,0.,1.35*start*start)
			if dt<=0.:actor.position=target
			else:actor.position=actor.position.lerp(target,1.-exp(-6.*dt))
			actor.rotation=Vector3(.025*sin(elapsed*1.9),side*.136+.081*sin(elapsed*.71+i),.048*sin(elapsed*1.3+i))

func tick(dt):
	if not host or capturing or is_queued_for_deletion():return
	elapsed+=dt
	notice-=dt
	lock_time-=dt
	easing=maxf(.0,easing-dt)
	if elapsed>.12:_motion(dt)
	if spin:aim.x+=dt*.275
	var k=1.-exp(-11.*dt)
	orbit.x=lerp_angle(orbit.x,aim.x,k)
	orbit.y=lerpf(orbit.y,aim.y,k)
	orbit.z=lerpf(orbit.z,aim.z,k)
	stage.update(dt,lights==3 if mode=="paint" else moon,mode=="paint" and lights==2)
	_camera(dt)
	_airframe(dt)
	_actors(dt)
	if pending and lock_time<=0. and elapsed>.86:_capture()

func draw_ui(ui):
	hits.clear()
	gui.draw(ui,self)
