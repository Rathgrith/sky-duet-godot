extends RefCounted
const Index=preload("res://intel/index.gd")
const Studio=preload("res://intel/studio.gd")
const ARRIVAL={
	"KESTREL":["rivalFind0","rivalDuel0"],"VESPER":["rivalFind1","rivalDuel1"],
	"PETREL":["rivalFind2","rivalDuel2"],"HELIOS":["rivalFind3","rivalDuel3"],
	"BREAKWING":["crownCover","crownLink"],"CROWN":["aceLaunch","two"],"RAIJU":["stormTrace","stormHello"],
	"IBIS":["ibisTrace","ibisDawn"],"OWL":["owlTrace","owlNight"],
	"SHRIKE":["railStart","railDart"],"MAGPIE":["railGuide","railChain"],
	"OSPREY":["osTrace","osHello"],
	"RAIDER":["craneSplit","craneBlock"],"SHUTTER":["glassRush","glassBlock"],"SUZAKU":["phoenixTrace","phoenixWheel"],
	"AURORA":["iceTrace","iceHello"],"CORONA":["sunTrace","sunHello"]}
const Ink=Color("071423")
const Paper=Color("f2f7ff")
const Pale=Color("becfe2")
const SHADE=Color("041424d6")
var flight:=preload("res://intel/flight.gd").new()
var records:={}
var sector:=0
var row:=0
var studio
var stored:={}
var image:Texture2D
var delay:=.0
var level:=1
var preview:=false

func stop_preview(a):
	if preview:a.audio.silence()
	preview=false

func play_arrival(a):
	if not ARRIVAL.has(role()):return
	if preview:
		stop_preview(a)
		return
	preview=true
	a.audio.say(" ".join(ARRIVAL[role()]),true)

func transmission(h,a,tone:Color):
	var sound=a.audio
	if not sound.words:return
	var incoming:bool=role()=="BREAKWING" or sound.current==ARRIVAL[role()][1] and role() not in ["RAIDER","SHUTTER","SUZAKU"]
	var tint:=Color("ff8875") if incoming else tone
	h.box(637,535,744,73,Color("041023ed"))
	h.box(637,535,4,73,tint)
	h.txt(663,561,sound.speaker,17,tint,true)
	h.txt(663,590,sound.words,20,Paper,true)
	for i in 16:
		var y:=clampf(sound.signal_bin(i)*11.,1.,9.)
		h.box(1234+i*8,555-y,4,2.*y,tint)


func read(data):
	if not data is Dictionary:return
	for key in Index.FILES:
		for d in 3:
			var id:String=key+str(d)
			var line=data.get(id)
			if line is Array and line.size()==2 and line[0] in ["S","A","B"] and line[1] is float and line[1]>=0. and is_finite(line[1]):
				records[id]=line.duplicate()

func role()->String:
	return Index.ROSTER[sector][row]

func record(level:int,grade:String,elapsed:float)->bool:
	var id:=role()+str(level)
	var old:Array=records.get(id,[])
	if old:
		var gain:=["S","A","B"].find(old[0])-["S","A","B"].find(grade)
		if gain<0 or gain==0 and elapsed>=old[1]:return false
	records[id]=[grade,elapsed]
	return true

func launch(a):
	stop_preview(a)
	if studio:
		studio.queue_free()
		studio=null
	a.difficulty=level
	flight.launch(a,role())

func open(a):
	if a.game and not flight.active:return
	if not flight.active:
		level=a.difficulty
		stored={"difficulty":level,"page":a.page,"choice":a.choice,"mission":a.mission,"practice":a.practice,"assault":a.assault,"start_at":a.start_at,"training":a.training,"immediate":a.immediate,"route":a.route.duplicate()}
		if a.page=="campaign" and a.choice<4:
			sector=a.choice
			row=0
	else:
		a.release_sortie()
		flight.active=false
		a.cards.loan=-1
		flight.marked.clear()
		flight.breakwing=null
		for k in stored:
			if k not in ["page","choice"]:a.set(k,stored[k])
	a.go("intel")
	studio=Studio.new()
	a.add_child(studio)
	change(a,sector,row,false)
	delay=.3

func _back(a):
	if flight.active:
		open(a)
		return
	stop_preview(a)
	if studio:studio.queue_free()
	studio=null
	a.go(stored.page,stored.choice)

func change(a,new_sector:int,idx:int,sound:=true):
	stop_preview(a)
	sector=posmod(new_sector,4)
	row=posmod(idx,Index.ROSTER[sector].size())
	image=load("res://campaign/0%d.webp"%(sector+1))
	studio.exhibit(a,role())
	if sound:a.audio.play("move")

func next_level(a):
	level=(level+1)%3
	a.audio.play("move")

func toggle():
	studio.still=not studio.still

func _controls(a,index:int):
	if index==0:
		if a.page=="trial_pause":a.resume()
		else:launch(a)
	elif index==1:
		if a.page=="trial_pause":launch(a)
		elif a.cards.loan>=0:
			open(a)
			launch(a)
		elif a.game.cards.won>=0:
			open(a)
			a.cards.open(a)
		else:
			var next:=row+1
			var section:=sector
			if next==Index.ROSTER[sector].size():
				next=0
				section=(sector+1)%4
			open(a)
			change(a,section,next)
	else:_back(a)

func menu(a,dt:float):
	if a.page=="intel":
		studio.tick(a,dt)
		if preview and not a.audio.current and not a.audio.spoken:preview=false
	if a.page_time<.17:return
	var inspect:bool=a.page=="intel"
	if Input.is_action_just_pressed("cancel"):
		if a.page=="trial_pause" and Input.is_action_just_pressed("pause_game"):a.resume()
		else:_back(a)
		return
	if Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("direct") and a.pad:
		if inspect:launch(a)
		else:_controls(a,a.choice)
		return
	if inspect:
		if Input.is_action_just_pressed("open_trophies"):
			a.cards.open(a)
			return
		if Input.is_action_just_pressed("ace_call"):play_arrival(a)
		if Input.is_action_just_pressed("cycle") or Input.is_action_just_pressed("deploy"):next_level(a)
		if Input.is_action_just_pressed("select_enemy"):toggle()
		if Input.is_action_just_pressed("look_at_enemy"):studio.reset_view()
	elif Input.is_action_just_pressed("lesson_restart"):
		launch(a)
		return
	var dx:=int(Input.is_action_just_pressed("nav_right"))-int(Input.is_action_just_pressed("nav_left"))
	var dy:=int(Input.is_action_just_pressed("nav_down"))-int(Input.is_action_just_pressed("nav_up"))
	if inspect:dx+=int(Input.is_action_just_pressed("surface_rb"))-int(Input.is_action_just_pressed("surface_lb"))
	delay-=dt
	if a.pad and a.device>=0:
		var stick:=Vector2(Input.get_joy_axis(a.device,JOY_AXIS_LEFT_X),Input.get_joy_axis(a.device,JOY_AXIS_LEFT_Y))
		if stick.length()<.46:delay=0.
		elif delay<=0.:
			if absf(stick.x)>absf(stick.y):dx=signi(roundi(stick.x))
			else:dy=signi(roundi(stick.y))
	if dx or dy:
		delay=.26
		if not inspect:
			a.choice=posmod(a.choice+(dy if dy else dx),3)
			a.audio.play("move")
		elif dx:change(a,sector+dx,0)
		else:change(a,sector,row+dy)

func _button(h,a,rect:Rect2,label:String,action:Callable,solid:=false):
	var focus:bool=not a.pad and rect.has_point(h.get_local_mouse_position())
	var ink:Color=Index.TONES[sector]
	h.draw_rect(rect,Paper if focus else ink if solid else SHADE)
	if not solid and not focus:h.draw_rect(rect,Color(Pale,.32),false,1.)
	var p:=rect.get_center()
	h.txt(p.x,p.y+7.,label,20,Ink if focus or solid else Paper,true,1)
	a.clicks.append([rect,action])

func link(h,a,rect:Rect2):
	if a.game:return
	var hovered:bool=not a.pad and rect.has_point(h.get_local_mouse_position())
	if hovered:h.draw_rect(rect,SHADE)
	var mid:=rect.get_center()
	h.shadowed=true
	h.txt(mid.x,mid.y+7.,"敌机演练    "+("Y" if a.pad else "F"),18,Paper if hovered else Color("8de6fa"),true,1)
	h.shadowed=false
	a.clicks.append([rect,open.bind(a)])

func show(h,a):
	var id:=role()
	var info:Array=Index.FILES[id]
	var tone:Color=Index.TONES[sector]
	var full:=Rect2(0,0,1600,900)
	h.draw_rect(full,Ink)
	h.draw_texture_rect(image,full,false,Color(.7,.8,.96,.58))
	h.box(0,0,1600,900,Color("030f21a8"))
	h.box(0,0,461,900,Color("030d1dcc"))
	h.accent(63,64,"DUET   /   THREAT LIBRARY",tone)
	h.txt(61,134,"敌机演练",44,Paper,true)
	var count:=0
	for item in Index.FILES:
		if records.has(item+str(level)):count+=1
	h.txt(397,128,"%02d   /   %02d"%[count,Index.FILES.size()],19,tone,true,2)
	for j in 4:
		var rect:=Rect2(508.+258.*j,57.,235.,59.)
		var selected:=j==sector
		var focus:bool=not a.pad and rect.has_point(h.get_local_mouse_position())
		if focus:h.draw_rect(rect,Color(Paper,.09))
		h.txt(rect.position.x+10.,94,"0%d    %s"%[j+1,Index.NAMES[j]],21,Paper if selected else Pale,true)
		h.box(rect.position.x,114,235,3 if selected else 1,tone if selected else Color(Pale,.3))
		a.clicks.append([rect,change.bind(a,j,0)])
	var count_here:int=Index.ROSTER[sector].size()
	var stride:=mini(87,528/count_here)
	var compact:=count_here>=10
	for n in count_here:
		var which:String=Index.ROSTER[sector][n]
		var item:Array=Index.FILES[which]
		var line:=Rect2(56,189+n*stride,350,stride-(5 if compact else 8))
		var picked:bool=n==row
		var color:=Ink if picked else Paper
		if picked:
			h.draw_rect(line,Paper)
			h.box(50,line.position.y,5,line.size.y,tone)
		elif not a.pad and line.has_point(h.get_local_mouse_position()):h.draw_rect(line,Color(Pale,.14))
		h.txt(74,line.position.y+line.size.y*.43,item[1],18 if compact else 20 if stride<63 else 22,color,true)
		h.txt(75,line.position.y+line.size.y*.78,item[0],14 if stride<63 else 16,Ink if picked else Pale,true)
		if which in Index.SPECIAL:
			var won:bool=a.rivals.owns(sector)
			h.txt(322,line.get_center().y+6.,"已取得涂装" if won else "特殊涂装",15,Ink if picked else tone,true,2)
		elif which=="SUZAKU":
			h.txt(322,line.get_center().y+6.,"穿环反制",15,Ink if picked else tone,true,2)
		elif which=="BREAKWING":
			h.txt(322,line.get_center().y+6.,"切换搭档",15,Ink if picked else tone,true,2)
		elif which in Index.FAIRIES:
			h.txt(322,line.get_center().y+6.,"离机施法",15,Ink if picked else tone,true,2)
		elif which in ["RAIDER","SHUTTER"]:
			h.txt(322,line.get_center().y+6.,"护航截击" if which=="RAIDER" else "光流换道",15,Ink if picked else tone,true,2)
		var best:Array=records.get(which+str(level),[])
		h.txt(380,line.get_center().y+9.,best[0] if best else "›" if picked else "·",26,color if picked else tone,true,2)
		a.clicks.append([line,change.bind(a,sector,n)])
	var mid:=Studio.FRAME.get_center()
	for r in [183.,225.]:
		h.draw_arc(mid,r,0.,TAU,110,Color(tone,.125),1.2,true)
	for j in 64:
		var v:=Vector2.from_angle(j*TAU/64.)
		h.bar(mid+v*225.,mid+v*(215. if j%4 else 205.),Color(tone,.35),1.)
	var unknown:bool=preview and not a.audio.spoken.is_empty()
	var sweep:=.45+.55*absf(sin(a.clock*3.7))
	if unknown:
		h.draw_arc(mid,150.+72.*sweep,0.,TAU,110,Color(tone,.24),2.,true)
	h.draw_texture_rect(studio.get_texture(),Studio.FRAME,false,Color(.11,.21,.32,sweep) if unknown else Color.WHITE)
	h.accent(514,173,"UNKNOWN" if unknown else info[0],tone)
	if preview:transmission(h,a,tone)
	h.txt(1496,174,"定格" if studio.still else "动态展示",17,Pale,true,2)
	h.box(511,626,1002,1,Color(tone,.57))
	h.txt(512,667,info[2],22,Paper,true)
	h.txt(512,706,info[3],21,tone,true)
	var objective:String="双目标演练    /    "+info[4] if id in Index.FAIRIES or id=="BREAKWING" else "单机演练    /    "+info[4]
	h.txt(512,765,("战役击落可获涂装" if id in Index.SPECIAL else objective),20,Paper,true)
	h.txt(512,799,"S  无伤    ·    %d 秒内"%info[5],17,Pale,true)
	_button(h,a,Rect2(945,742,247,50),a.RANKS[level]+"难度    "+("X" if a.pad else "Tab"),next_level.bind(a))
	var best:Array=records.get(id+str(level),[])
	if best:h.txt(1489,662,"最佳    %s    %.1f s"%best,18,tone,true,2)
	_button(h,a,Rect2(1235,734,277,65),"出击   "+("A" if a.pad else "Enter")+"    ›",launch.bind(a),true)
	if id in ARRIVAL:
		var caption:=("停止播放" if preview else "登场通话")+"    "+("LS" if a.pad else "R")
		_button(h,a,Rect2(56,719,350,47),caption,play_arrival.bind(a))
	h.txt(1496,204,a.PLANES[a.plane]+"    ×    "+a.PARTNERS[a.pilot],16,Pale,true,2)
	_button(h,a,Rect2(56,772,350,47),"王牌符卡    %d/4     "%a.cards.collected.size()+("View" if a.pad else "C"),a.cards.open.bind(a))
	h.box(59,825,1454,1,Color(Pale,.25))
	h.txt(61,868,"← →   切换关卡       ↑ ↓   选择敌机",17,Pale,true)
	h.txt(529,868,"右摇杆  旋转      LT / RT  缩放      Y  定格      RS  复位" if a.pad else "拖动或 U I O Y  旋转      滚轮  缩放      T  定格      L  复位",17,Pale,true)
	_button(h,a,Rect2(1372,841,140,43),"返回   "+("B" if a.pad else "Esc"),_back.bind(a))

func panel(h,a):
	var pause:bool=a.page=="trial_pause"
	var fg:Color=Index.TONES[sector]
	var file:Array=Index.FILES[role()]
	h.box(0,0,1600,900,Color("041122b9"))
	h.box(409,130,782,629,Color("051325ef"))
	h.box(409,130,782,4,fg)
	h.accent(477,202,"ENCOUNTER    /    "+file[0],fg)
	var trial:bool=a.cards.loan>=0
	if not pause and a.game.cards.won>=0:a.cards.award(h,a.game.cards.won,Vector2(212.,410.),a.page_time,.95)
	h.txt(476,280,"暂停演练" if pause else "试用结果" if trial else "演练完成" if flight.grade!="D" else "演练中止",46,Paper,true)
	if not pause and not trial:h.txt(1113,287,flight.grade,83,fg,true,2)
	var objective:String=flight.breakwing.hint(a.game,a.pad) if flight.breakwing else file[4]
	h.txt(478,339,objective if pause else flight.summary,23,Paper,true)
	var tag:="       刷新纪录" if flight.improved else ""
	if trial:
		h.txt(478,392,"试用    /    "+a.cards.Atlas.LABEL[a.cards.loan]+"     ·     本次不计入演练成绩",18,fg,true)
	else:h.txt(478,392,"%.1f 秒      /      受击 %d 次     ·     S  无伤 %d 秒内"%[flight.clock,flight.hits,file[5]]+tag,18,fg,true)
	var caption:String=file[3]
	var duel:int=a.game.cards.duel
	if trial:caption=a.game.cards.coaching(a.pad)
	elif a.game.cards.won>=0:caption="取得王牌符卡    /    "+a.cards.Atlas.LABEL[duel]+("    ·    已装备" if a.cards.equipped==duel else "")
	elif duel>=0 and not a.cards.owns(duel):caption="夺取条件    /    "+a.cards.Atlas.STEAL[duel]+"，再击落王牌"
	h.txt(478,431,caption,18,fg if duel>=0 else Pale,true)
	for i in 3:
		var label:String=(["继续练习","重新开始","返回档案"] if pause else ["再来一次","查看下一架","返回档案"])[i]
		if i==1 and not pause:
			if trial:label="挑战"+a.cards.Atlas.OWNER[duel]
			elif a.game.cards.won>=0:label="查看王牌符卡"
			elif role() in Index.FAIRIES or role() in ["CROWN","BREAKWING"]:label="查看下一项"
		_button(h,a,Rect2(478,484+71*i,644,59),label,_controls.bind(a,i),a.choice==i)
	h.center(727,"Y  重新开始      B  返回档案" if a.pad else "R  重新开始      Esc  返回",16,Pale,true)

func _firepath(h,g):
	var s=g.ridge.phoenix
	if not s.casting():return
	var delta:Vector3=s.hub-g.pos
	var ahead:float=g.front.dot(delta)
	var miss:Vector3=delta-g.front*ahead
	var pad:bool=g.host.pad
	var clean:=Color("8ffff1")
	var tone:=Color("ffd28f")
	var prompt:String
	if ahead<0.:
		prompt="蓝环在后方    /    回转再试"
	elif miss.length()<s.Halo.EYE*.83:
		tone=clean
		prompt="已对准    /    松开方向，保持航向"
	elif absf(miss.y)>miss.length()*.72:
		prompt=("拉升" if miss.y>0. else "俯冲")+"    /    对准蓝环"
	elif g.hero.basis.x.dot(miss)>0.:
		prompt=("RB" if pad else "E")+"    /    向右偏航"
	else:
		prompt=("LB" if pad else "Q")+"    /    向左偏航"
	if s.phase==s.Phase.SIGN:
		prompt="火翼展开  %.1f s      "%maxf(.0,s.WARNING-s.age)+prompt
	var w:float=h.heavy.get_string_size(prompt,0,-1,17).x+36.
	h.box(800.-w*.5,224.,w,31.,Color("071724d9"))
	h.center(246,prompt,17,tone,true)
	if s.phase==s.Phase.SIGN:h.box(800.-w*.5,254.,w*s.age/s.WARNING,2.,tone)

func clock_face(h,g):
	if g.cut or g.down or g.hide_hud or g.map_open:return
	if role()=="SUZAKU":_firepath(h,g)
	var left:=maxf(0.,flight.limit-flight.clock)
	var p:Array=Index.FILES[role()]
	var tone:Color=Index.TONES[sector]
	h.box(31,13,323,62,Color("06172ab8"))
	h.box(31,13,3,62,tone)
	var call:String=("CROWN 01" if flight.breakwing.cut else "CROWN 02") if flight.breakwing else p[0]
	h.txt(48,37,call,16,tone,true)
	h.txt(341,37,"%.1f s"%left,18,Color("ff7664") if left<10. else Paper,true,2)
	h.txt(48,62,flight.breakwing.hint(g,h.host.pad) if flight.breakwing else p[4],18,Paper,true)
	if not g.cards.sample and flight.hits==0 and flight.clock<=p[5]:h.txt(341,62,"S   %.1f"%(p[5]-flight.clock),15,tone,true,2)
