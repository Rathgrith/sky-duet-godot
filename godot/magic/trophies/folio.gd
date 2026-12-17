extends RefCounted
const Atlas=preload("res://magic/trophies/atlas.gd")
const Ink=Color("071424")
const White=Color("f3f8ff")
const Pale=Color("c0cede")
var collected:=[]
var equipped:=-1
var loan:=-1
var slot:=0
var clock:=0.
var repeat:=0.

func owns(i:int)->bool:
	return i>=0 and i<4 and Atlas.ID[i] in collected

func read(cfg):
	collected.clear()
	var names=cfg.get_value("archive","spells",[])
	if names is Array:
		for id in Atlas.ID:
			if id in names:collected.append(id)
	var choice=cfg.get_value("archive","spell","")
	equipped=Atlas.ID.find(choice) if choice in collected else -1

func write(cfg):
	cfg.set_value("archive","spells",collected)
	cfg.set_value("archive","spell",Atlas.ID[equipped] if owns(equipped) else "")

func earn(a,i:int):
	if i<0 or i>3 or owns(i) or loan>=0:return
	var first:=not collected
	collected.append(Atlas.ID[i])
	if first:equipped=i
	a.save()

func open(a):
	if a.page!="intel" or not a.intel.studio:return
	a.intel.stop_preview(a)
	a.intel.studio.render_target_update_mode=SubViewport.UPDATE_DISABLED
	slot=a.intel.sector
	clock=0.
	repeat=.28
	a.go("trophies")
	a.audio.play("ok")

func pick(a,i:int):
	slot=posmod(i,4)
	a.audio.play("move")

func back(a):
	a.intel.studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	a.go("intel")
	a.audio.play("move")

func equip(a):
	if not owns(slot):
		a.audio.play("move",-12.,.6)
		return
	equipped=-1 if equipped==slot else slot
	a.audio.play("ok")
	a.save()

func battle(a,preview:bool):
	loan=slot if preview else -1
	a.intel.change(a,slot,a.intel.Index.ROSTER[slot].find(Atlas.ID[slot]),false)
	a.intel.launch(a)

func menu(a,dt:float):
	clock+=dt
	if a.page_time<.18:return
	if Input.is_action_just_pressed("cancel") or Input.is_action_just_pressed("open_trophies"):back(a)
	elif Input.is_action_just_pressed("select_enemy"):battle(a,true)
	elif Input.is_action_just_pressed("cycle") or Input.is_action_just_pressed("deploy"):equip(a)
	elif Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("direct") and a.pad:battle(a,false)
	else:
		var forward:=Input.is_action_just_pressed("nav_right") or Input.is_action_just_pressed("surface_rb") or Input.is_action_just_pressed("nav_down")
		var prev:=Input.is_action_just_pressed("nav_left") or Input.is_action_just_pressed("surface_lb") or Input.is_action_just_pressed("nav_up")
		var dx:=int(forward)-int(prev)
		repeat=maxf(0.,repeat-dt)
		if a.pad and a.device>=0 and not dx:
			var x:=Input.get_joy_axis(a.device,JOY_AXIS_LEFT_X)
			if absf(x)<.4:repeat=.0
			elif absf(x)>.57 and repeat<=0.:dx=signi(roundi(x))
		if dx:
			pick(a,slot+dx)
			repeat=.27

func _gem(h,p:Vector2,v:Vector2,w:float,tint:Color):
	var side:=v.normalized().orthogonal()*w
	h.draw_colored_polygon([p,p+v*.39+side,p+v,p+v*.39-side],tint)
	h.draw_colored_polygon([p,p+v*.39+side,p+v],Color(White,.35))

func crest(h,p:Vector2,i:int,t:float):
	var c:Color=Atlas.INK[i]
	for k in 6:
		h.draw_circle(p,106.-12.*k,Color(c,.028))
	for k in 48:
		var ray:=Vector2.from_angle(TAU*k/48.+t*.066)
		h.bar(p+ray*(105. if k%4 else 98.),p+ray*109.,Color(c,.54),1.5)
	h.draw_arc(p,92.,0.,TAU,96,Color(c,.4),1.1,true)
	for k in 4:
		h.draw_arc(p,116.,k*PI/2.+t*.16,k*PI/2.+t*.16+.52,27,Color(c,.67),2.,true)
	var lift:=sin(t*1.65)
	match i:
		0:
			for sign_ in [-1.,1.]:
				for n in 3:
					var q:=p+Vector2(sign_*(7.+n*7.),53.-n*3.)
					_gem(h,q,Vector2(sign_*(27.+16.*n),-113.+32.*n+lift*3.),8.5,c)
			_gem(h,p+Vector2.UP*76.,Vector2.DOWN*97.,14.,White)
			h.draw_arc(p,65.,.9,PI-.9,28,c,3.,true)
		1:
			for n in 7:
				var at:=p+Vector2.from_angle(n*TAU/7.+t*.27)*71.
				h.draw_arc(at,11.,.0,TAU,24,c,2.,true)
				h.draw_circle(at,4.,c)
			var pts:PackedVector2Array=[Vector2(24,-58),Vector2(-37,9),Vector2(-4,9),Vector2(-29,60),Vector2(35,-9),Vector2(5,-9)]
			for k in pts.size():pts[k]+=p
			h.draw_colored_polygon(pts,c)
			h.bar(p-Vector2(28,2),p+Vector2(22,-21),White,2.)
		2:
			for s in [-1.,0.,1.]:
				var at:=p+Vector2(32.*s,6.*absf(s))
				var dir:=Vector2.UP.rotated(s*(.42+.07*lift))
				_gem(h,at-dir*57.,dir*131.,15.,White if not s else c)
			for n in 3:h.draw_arc(p+Vector2.UP*11.,71.+n*8.,.49,PI-.49,56,c,1.6,true)
		3:
			for n in 8:
				var dir:=Vector2.from_angle(n*TAU/8.+lift*.08)
				_gem(h,p+dir*30.,dir*(55. if n%2 else 30.),8.5,c)
			h.draw_arc(p,26.,.0,TAU,44,White,3.,true)
			for s in [-1.,1.]:h.bar(p+Vector2(-54.,s*54.),p+Vector2(54.,-s*54.),White,1.5)
	h.draw_circle(p,4.2,White)

func award(h,i:int,center:Vector2,t:float,factor:float):
	var col:Color=Atlas.INK[i]
	var size:=factor*(1.+.12*exp(-6.*t)*sin(17.*t))
	var p:=center+Vector2(0.,32.*exp(-15.*t))
	h.draw_set_transform(p,0.,Vector2.ONE*size)
	h.box(-154.,-177.,308.,393.,Color("021021e8"))
	h.box(-154.,-177.,308.,393.,Color(col,.075))
	h.draw_rect(Rect2(-154.,-177.,308.,393.),Color(col,.83),false,1.4)
	h.box(-154.,-177.,308.,4.,col)
	h.txt(0,-143,"SPELL   /   CAPTURE",17,col,true,1)
	crest(h,Vector2.ZERO,i,t*1.41)
	for k in 20:
		var v:=Vector2.from_angle(TAU*k/20.+.17*t)
		var span:=1.-smoothstep(.0,1.,t)
		if span>0.:h.bar(v*(119.-span*38.),v*126.,Color(col,span),2.)
	h.txt(0,159,Atlas.LABEL[i],26,White,true,1)
	h.txt(0,194,"王牌符卡    ·    已取得",17,col,true,1)
	h.draw_set_transform(Vector2.ZERO)

func _button(h,a,r:Rect2,text:String,action,hot:=false,enabled:=true):
	var focus:bool=not a.pad and r.has_point(h.get_local_mouse_position()) and enabled
	var color:Color=Atlas.INK[slot]
	h.draw_rect(r,White if focus else color if hot else Color("0e233a"))
	if not hot and not focus:h.draw_rect(r,Color(Pale,.25),false,1.)
	h.txt(r.get_center().x,r.get_center().y+7.,text,19,Ink if focus or hot else White if enabled else Color("8090a7"),true,1)
	if enabled:a.clicks.append([r,action])

func show(h,a):
	var tone:Color=Atlas.INK[slot]
	h.box(0,0,1600,900,Ink)
	h.draw_texture_rect(a.intel.image,Rect2(0,0,1600,900),false,Color(.44,.57,.78,.21))
	h.accent(79,58,"SKY DUET    /    ACE SPELLS",tone)
	h.txt(77,123,"王牌符卡",42,White,true)
	h.txt(315,116,"%d / 4   已取得"%collected.size(),18,Pale,true)
	h.txt(1520,82,"当前装备    "+(Atlas.LABEL[equipped] if equipped>=0 else "无"),22,tone,true,2)
	h.txt(1520,119,"搭档模式    "+("十字键右" if a.pad else "G")+"    /    消耗 45 同步    ·    冷却 9 秒",18,Pale,true,2)
	for i in 4:
		var ink:Color=Atlas.INK[i]
		var sel:=slot==i
		var x:=79.+366.*i
		var r:=Rect2(x,165.,343.,380.)
		var hover:bool=not a.pad and r.has_point(h.get_local_mouse_position())
		h.draw_rect(r,Color("061525e8"))
		h.draw_rect(r,Color(ink,.135 if sel else .078 if hover else .023))
		h.draw_rect(r,ink if sel else Color(ink,.42 if hover else .21),false,2. if sel else 1.)
		h.box(x,165.,343.,5. if sel else 1.,ink)
		h.txt(x+22.,205,"0%d    /    %s"%[i+1,Atlas.OWNER[i]],18,ink,true)
		h.txt(x+319.,205,"装备中" if equipped==i else "已取得" if owns(i) else "未取得",16,White if owns(i) else Pale,true,2)
		crest(h,Vector2(x+171.,331.),i,clock if sel else .0)
		h.txt(x+171.,483,Atlas.LABEL[i],28,White,true,1)
		h.txt(x+171.,519,Atlas.LATIN[i],16,ink,true,1)
		a.clicks.append([r,pick.bind(a,i)])
	h.txt(80,598,"反制后击落"+Atlas.OWNER[slot],22,tone,true)
	h.txt(804,598,Atlas.TAG[slot]+"    /    %d m"%Atlas.DIST[slot],22,tone,true)
	for j in 2:
		var text_:String=Atlas.METHOD[slot] if not j else Atlas.CAST[slot]
		var lines:=text_.split("\n")
		for row in lines.size():
			h.txt(80+j*724,638+32*row,lines[row],20,White,true)
	h.box(80,708,1441,1,Color(Pale,.27))
	h.txt(80,754,"可在战役或演练中取得。首张自动装备。",18,White,true)
	h.txt(80,789,"试用时同步全满，不结算评级或符卡。",17,Pale,true)
	_button(h,a,Rect2(690,739,218,61),("卸下" if equipped==slot else "装备" if owns(slot) else "尚未取得")+("    X" if a.pad else "    Tab"),equip.bind(a),false,owns(slot))
	_button(h,a,Rect2(926,739,233,61),"试用    "+("Y" if a.pad else "T"),battle.bind(a,true))
	_button(h,a,Rect2(1177,739,345,61),"挑战"+Atlas.OWNER[slot]+"    "+("A" if a.pad else "Enter")+"   ›",battle.bind(a,false),true)
	h.txt(80,862,"← →    选择符卡          "+a.RANKS[a.intel.level]+"难度",17,Pale,true)
	_button(h,a,Rect2(1366,830,156,45),"返回    "+("B" if a.pad else "Esc"),back.bind(a))
