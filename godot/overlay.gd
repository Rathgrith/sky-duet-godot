extends Control

const WHITE = Color("f2f8ff")
const MIST = Color("abc4d9")
const GOLD = Color("ffda89")
const MINT = Color("88f8df")
const RED = Color("ff786b")
const CYAN = Color("6fe3ff")
const DARK = Color("092036")
const BASE = preload("res://assets/ui/CJK.ttf")
const DAWN = preload("res://assets/ui/dawn.webp")
const NIGHT = preload("res://assets/ui/night-watch.webp")
const CREST = [preload("res://assets/ui/reimu.png"),preload("res://assets/ui/marisa.png")]
var host
var heavy = FontVariation.new()
var normal = FontVariation.new()
var fade = GradientTexture2D.new()
var shadowed = false
var trial_hud=preload("res://hud/trial.gd").new(self)
var wing_display=preload("res://hud/wing_display.gd").new(self)
var air_chart=preload("res://hud/valley.gd").new(self)
var launch_feed=preload("res://hud/launch_feed.gd").new(self)
var radio_bounds:=Rect2()

# Campaign counters and hints reserve the same side lane as radio portraits.
func below_radio(box_:Rect2)->float:
	if radio_bounds.has_area() and radio_bounds.grow(9.).intersects(box_):
		return radio_bounds.end.y+10.
	return box_.position.y
var transmission=preload("res://hud/transmission.gd").new(self)
var escort_hud=preload("res://hud/escort.gd").new(self)
var edge_guide=preload("res://hud/edge_guide.gd").new(self)
var watch_hud=preload("res://hud/monitor.gd").new(self)
var verdict_hud=preload("res://hud/verdict_display.gd").new(self)
var target_hud=preload("res://hud/relay_target.gd").new(self)
var relay_hud=preload("res://hud/relay.gd").new(self)
var duet_hud=preload("res://hud/formation.gd").new(self)
const Express=preload("res://express/ribbon.gd")
var ground_ui=preload("res://hud/ridge.gd").new(self)
var minimal=preload("res://hud/minimal.gd").new(self)
var flight_strip=preload("res://hud/flight_strip.gd").new(self)
var air_data=preload("res://hud/airdata.gd").new(self)
var finale=preload("res://hud/finale.gd").new(self)
var pass_strip=preload("res://flyby/strip.gd").new(self)
var chant=preload("res://hud/chant.gd").new()
var alerts=preload("res://hud/alerts.gd").new(self)

func _ready():
	add_child(chant)
	heavy.base_font = BASE
	heavy.variation_opentype = {0x77676874:820}
	normal.base_font = BASE
	normal.variation_opentype = {0x77676874:470}
	var g = Gradient.new()
	g.offsets = PackedFloat32Array([0,.28,.58,1])
	g.colors = PackedColorArray([Color("04122cef"),Color("081c38df"),Color("091b3841"),Color("07132b00")])
	fade.gradient = g
	fade.width = 512
	fade.fill_to = Vector2(1,0)
	g.offsets = PackedFloat32Array([0,.22,.37,.54])
	g.colors = PackedColorArray([Color("031129e8"),Color("0a2040c4"),Color("12274969"),Color("07132b00")])
	var edge = Gradient.new()
	edge.offsets = PackedFloat32Array([0,.16,.4])
	edge.colors = PackedColorArray([Color("030e25ed"),Color("08193487"),Color("08193400")])
	low.gradient = edge
	low.fill_from = Vector2(0,1)
	low.fill_to = Vector2(0,0)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func bar(a,b,col,w=1.0):
	draw_line(a,b,col,w,true)

func txt(x,y,msg,px=21,col=WHITE,bold=false,align=0):
	var f = heavy if bold else normal
	var s = str(msg)
	var p = Vector2(x,y)
	if align:
		p.x -= f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*align*.5
	if shadowed:
		draw_string_outline(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("031627b5"))
	draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func center(y,s,px=21,c=WHITE,b=false):
	txt(800,y,s,px,c,b,1)

func accent(x,y,s,c=CYAN):
	box(x,y-11,29,3,c)
	txt(x+43,y,s,16,c,true)

func option(i,x,y,w,label,value="",hotkey=""):
	var active = host.choice==i
	var c = DARK if active else WHITE
	box(x,y,w,58,WHITE if active else Color("091a35aa"))
	if active:
		box(x-9,y,5,58,GOLD)
	elif hotkey:
		box(x,y,2,58,Color("d6f3ff52"))
	if hotkey:
		txt(x+21,y+36,hotkey,15,DARK if active else MIST,true)
	txt(x+(88 if hotkey else 21),y+39,label,24,c,active)
	txt(x+w-22,y+37,value,18,DARK if active else MIST,true,2)
	host.clicks.append([Rect2(x,y,w,58),i])

func footer(s):
	box(0,822,1600,78,Color("05142cea"))
	bar(Vector2(84,822),Vector2(1516,822),Color("b7d2eb42"))
	txt(84,871,s,19,WHITE)
	txt(1516,871,"SKY DUET    /    01",16,MIST,true,2)

func backdrop(dim=false):
	var img = NIGHT if host.pilot==1 else DAWN
	var zoom = sin(host.clock*.12)*10+14
	draw_texture_rect(img,Rect2(-zoom,-zoom*.5625,1600+2*zoom,900+1.125*zoom),false)
	draw_texture_rect(fade,Rect2(0,0,1600,900),false)
	if dim: box(0,0,1600,900,Color("061530c5"))

func emblem(x,y,w):
	var image = CREST[host.pilot]
	var h = w*image.get_height()/float(image.get_width())
	draw_texture_rect(image,Rect2(x,y-h*.5,w,h),false)

const BRUSH = preload("res://assets/ui/brush.ttf")
const FACES = preload("res://assets/ui/airwaves.webp")
const RELIEF = preload("res://assets/ui/sector-relief.webp")
const MENU = {"retry":"继续行动","start":"01    云上截击","ground":"02    群山总攻","ferry":"03    极夜渡航","solstice":"04    日蚀追猎","hangar":"搭档编队","drills":"专项演练","guide":"飞行手册","settings":"系统设置"}
const NOTES = {"retry":"从最近检查点出击","start":"对空     ·     拦截与护航","ground":"对地     ·     山脊积分战","ferry":"极地     ·     船队护航","solstice":"沙海     ·     高速追猎","hangar":"07 号机库     ·     涂装工坊","drills":"自由试飞     ·     重点演练","guide":"飞行操控     ·     无线电","settings":"画面     ·     声音与操作"}
var images = {}
var low = GradientTexture2D.new()

func picture(key,x,y,w,h):
	if key not in images:
		images[key] = load("res://assets/ui/"+key+".webp")
	var tex = images[key]
	if tex: draw_texture_rect(tex,Rect2(x,y,w,h),false)

func button_(x,y,w,s,command,active=false):
	box(x,y,w,44,Color("ffe3a0") if active else Color("071a36b9"))
	draw_rect(Rect2(x,y,w,44),Color("b6d8fe88"),false,1.3)
	txt(x+w*.5,y+29,s,17,DARK if active else WHITE,true,1)
	host.clicks.append([Rect2(x,y,w,44),command])

func sky_button(x,y):
	button_(x,y,98,"☀  原景",func():host.night=false,not host.night)
	button_(x+99,y,106,"☾  月夜   L",func():host.night=true,host.night)

func title():
	var a = host
	draw_texture_rect(fade,Rect2(0,0,1600,900),false)
	draw_texture_rect(low,Rect2(0,0,1600,900),false)
	var accent_ = GOLD if a.pilot else Color("ff485a")
	var mid = 366
	emblem(mid-150,149,300)
	var w = BRUSH.get_string_size("东方云隙战线",HORIZONTAL_ALIGNMENT_LEFT,-1,80).x
	draw_set_transform_matrix(Transform2D(Vector2(1,0),Vector2(-.118,1),Vector2(mid-w*.5,338)))
	draw_string_outline(BRUSH,Vector2.ZERO,"东方云隙战线",0,-1,80,7,Color("03112978"))
	draw_string(BRUSH,Vector2.ZERO,"东方云隙战线",0,-1,80,WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	txt(mid,378,"S K Y    D U E T",18,WHITE,true,1)
	if not a.simple_ui:
		for sign_ in [-1,1]:
			bar(Vector2(mid+sign_*99,371),Vector2(mid+sign_*188,371),Color("ffffff8c"),1)
			box(mid+sign_*91,369,4,4,accent_)
	for i in a.count():
		var y = (406 if a.count()>7 else 426)+i*(44 if a.count()>7 else 47)
		var id = "retry" if a.checkpoint and i==0 else a.ITEMS[i-int(not a.checkpoint.is_empty())]
		var active = i==a.choice
		if active:
			draw_colored_polygon([Vector2(222,y),Vector2(528,y),Vector2(516,y+44),Vector2(210,y+44)],WHITE)
			bar(Vector2(216,y),Vector2(204,y+44),accent_,5)
			txt(488,y+32,"›",30,DARK,true)
		shadowed = not active
		var label:String="01    短程演练" if id=="start" and a.short_option else MENU[id]
		if a.simple_ui and id=="drills":label="试飞与演练"
		txt(mid,y+31,label,23,DARK if active else WHITE,true,1)
		host.clicks.append([Rect2(205,y,325,44),i])
	shadowed = false
	var shortcut:=Rect2(592,838,244,44)
	var hovered_campaign:bool=not a.pad and shortcut.has_point(get_local_mouse_position())
	if hovered_campaign:draw_rect(shortcut,Color("071a36ac"))
	shadowed=true
	txt(714,867,("四关战役     %d / 4     "%a.campaign.cleared())+("X" if a.pad else "R"),18,GOLD if not hovered_campaign else WHITE,true,1)
	shadowed=false
	a.clicks.append([shortcut,func():a.campaign.open(a)])
	a.intel.link(self,a,Rect2(843,838,193,44))
	if a.simple_ui:
		# Keep the existing menu and mouse targets. The footer carries
		# secondary destinations, leaving the illustration unobstructed.
		var shortcuts=[
			[Rect2(1378,36,156,44),"双人合影   View" if a.pad else "双人合影   H",func():host.showcase(true)],
			[Rect2(897,718,44,44),"‹",func():a.change(-1)],
			[Rect2(1254,718,44,44),"›",func():a.change(1)],
			[Rect2(1060,838,160,44),"飞行档案   RS" if a.pad else "飞行档案   G",func():a.open_archive("records")],
			[Rect2(1233,838,98,44),"原景",func():host.night=false],
			[Rect2(1332,838,106,44),"月夜" if a.pad else "月夜   L",func():host.night=true],
			[Rect2(1450,838,98,44),"全屏" if a.pad else "全屏   F11",a.fullscreen]]
		shadowed=true
		txt(1098,749,a.PARTNERS[a.pilot]+"    /    "+a.PLANES[a.plane],24,WHITE,true,1)
		for j in shortcuts.size():
			var r:Rect2=shortcuts[j][0]
			var c:=r.get_center()
			var sky:=j==4 or j==5
			var selected:bool=sky and (j==5)==a.night
			var arrow:=j==1 or j==2
			var hovered:bool=not a.pad and r.has_point(get_local_mouse_position())
			if selected:box(c.x-22,c.y+18,44,3,GOLD)
			if hovered:draw_rect(r,Color("06152e61"))
			var ink:=GOLD if selected else CYAN if hovered else MIST if sky else WHITE
			txt(c.x,c.y+(10 if arrow else 6),shortcuts[j][1],32 if arrow else 17,ink,true,1)
			a.clicks.append([r,shortcuts[j][2]])
		shadowed=false
		txt(66,867,"↑ ↓  选择      ← →  搭档      A  确认" if a.pad else "↑ ↓  选择      ← →  搭档      Enter  确认",17,WHITE)
		return
	txt(mid,818 if a.checkpoint else 785,"对空     ·     短程演练" if a.title_item()=="start" and a.short_option else NOTES[a.title_item()],17,WHITE,true,1)
	button_(1378,36,156,"双人合影    H",func():host.showcase(true))
	txt(966,748,a.PARTNERS[a.pilot],23,WHITE,true)
	txt(1110,748,"◆",14,accent_)
	txt(1150,748,a.PLANES[a.plane],23,WHITE,true)
	txt(1012,771,"M A R I S A" if a.pilot else "R E I M U",12,WHITE,true,1)
	txt(1193,771,"D U E T   0 7",12,WHITE,true,1)
	button_(897,718,44,"‹",func():a.change(-1))
	button_(1254,718,44,"›",func():a.change(1))
	txt(56,870,"十字键   选择与搭档      A   确认      View   双人合影" if a.pad else "↑ ↓   选择      ← →   搭档      Enter   确认      Esc   退出",17)
	button_(1060,838,160,"飞行档案    RS" if a.pad else "飞行档案    G",func():a.open_archive("records"))
	sky_button(1233,838)
	button_(1450,838,98,"全屏  F11",a.fullscreen)

const SITE_XZ=[Vector2(-500,1050),Vector2(4050,-540),Vector2(-3610,-3100),Vector2(530,-6990)]
const SUMMIT_LAYOUT=preload("res://ground/layout.gd")

func summit_point(v):
	return Vector2(1276.5,139.)+Vector2(v.x,9850.+v.y)*(421./15400.)

func corners(x,y,w,h):
	for i in [-1,1]:
		for j in [-1,1]:
			var p=Vector2(x+(w if i==1 else 0),y+(h if j==1 else 0))
			draw_polyline([p-Vector2(i*19,0),p,p-Vector2(0,j*19)],Color("bbecffcc"),2,true)

func site_map(idx,plan):
	var a=host
	var fast=a.assault==2
	box(1038,139,477,421,Color("071827"))
	picture("summit-relief",1066,139,421,421)
	for side in [-1,1]:
		for i in 14:
			box((1066+i*3 if side<0 else 1484-i*3),139,3,421,Color(.027,.094,.153,1.-float(i)/14))
	for i in 12:
		box(1038,139+i*4,477,4,Color(.008,.055,.12,.84-.07*i))
		box(1038,556-i*4,477,4,Color(.008,.055,.12,.61-.05*i))
	var origin=Vector2(a.game.pos.x,a.game.pos.z) if plan else Vector2(0,4510)
	var start=summit_point(origin).clamp(Vector2(1048,172),Vector2(1504,542))
	var last=start
	var gain=0
	var km=0.
	var names=[]
	for entry in a.route:
		var next=summit_point(SITE_XZ[entry])
		bar(last,next,Color("001524f0"),5)
		bar(last,next,MINT,2.3)
		names.append("WEMS"[entry])
		gain+=2800 if entry==3 else 2400
		km+=origin.distance_to(SITE_XZ[entry])*.001
		origin=SITE_XZ[entry]
		last=next
	if idx not in a.route: draw_dashed_line(last,summit_point(SITE_XZ[idx]),GOLD,1.7,7)
	draw_colored_polygon([start+Vector2(0,-14),start+Vector2(3,-3),start+Vector2(10,3),start+Vector2(2,2),start+Vector2(4,9),start+Vector2(-4,9),start+Vector2(-2,2),start+Vector2(-10,3),start+Vector2(-3,-3)],MINT)
	if not fast:
		for row in SUMMIT_LAYOUT.DEPOTS:
			var at=summit_point(Vector2(row[1],row[2]))
			var live=not plan or a.game.enemies.any(func(u):return u.kind=="HANGAR" and u.yard==row[9])
			if not live: continue
			draw_circle(at,13,Color("331c54ac"))
			draw_polyline([at+Vector2(-7,6),at+Vector2(-7,-3),at+Vector2(0,-9),at+Vector2(7,-3),at+Vector2(7,6),at+Vector2(2,6),at+Vector2(2,0),at+Vector2(-2,0),at+Vector2(-2,6),at+Vector2(-7,6)],Color("edbaff"),1.7,true)
		txt(1051,543,"■  存活车库" if plan else "■  车库 × 8    每座最高 +2730" if a.assault==0 else "■  车库 × 8    每座 +1050",15,Color("edbaff"),true)
	for i in 4:
		var q=summit_point(SITE_XZ[i])
		var col=GOLD if i==idx else CYAN
		var diamond=[q-Vector2(0,24),q+Vector2(24,0),q+Vector2(0,24),q-Vector2(24,0)]
		var side=-1 if i==0 else 1
		if i==idx: draw_circle(q,32,Color(col,.26))
		draw_colored_polygon(diamond,col if i==idx else DARK)
		draw_polyline(diamond+[diamond[0]],col,1.7,true)
		txt(q.x,q.y+7,"WEMS"[i],19,DARK if i==idx else WHITE,true,1)
		box(q.x+(27 if side>0 else -72),q.y-12,45,25,Color("03121dc7"))
		txt(q.x+49*side,q.y+6,["双瀑","东港","山腰","雪山"][i],15,col,true,1)
		if plan and not a.game.scramble.towers[i].alive:
			bar(q-Vector2(16,16),q+Vector2(16,16),RED,4)
		elif i in a.route:
			draw_circle(q-Vector2(19,18),11,MINT)
			txt(q.x-19,q.y-13,str(a.route.find(i)+1),14,DARK,true,1)
		var pick = func():
			if plan: a.choice = i
			else: a.survey(i)
		a.clicks.append([Rect2(q-Vector2(28 if side>0 else 72,25),Vector2(102,50)),pick])
	txt(1052,164,"独立炮台  %d     舰艇  %d"%([36,10] if fast else [112,28]),15,WHITE,true)
	txt(1495,164,"开场海陆目标  %d"%(66 if fast else 312),15,WHITE,true,2)
	txt(1483,531,"1 KM",13,WHITE,true,1)
	bar(Vector2(1469,537),Vector2(1497,537),WHITE,2)
	corners(1038,139,477,421)
	box(1038,562,477,79,Color("0c273e"))
	var quota=a.QUOTA[a.assault]
	var need=maxi(0,quota-gain)
	var mode="自由选点" if not gain else "预计达标" if not need else "可继续选点" if fast else "车库、中继另计"
	var right=("还差 %d 分"%need if need else "目标 %d 分"%quota) if gain else ("目标 7200 分" if fast else "四核连爆  10000 分")
	var note="   ›   ".join(names)+"     %.1f km    核心连爆  %d 分"%[km,gain] if gain else ("破坏核心，引爆相连设施" if fast else "早拆车库得分高，每车位仅前两次增援计分" if a.assault==0 else "车库单独计分，摧毁即停援")
	if plan:
		mode="当前战果"
		right="%d  /  %d 分"%[a.game.ridge.points,quota]
		note="   ›   ".join(names)+"      %.1f km"%km if names else "自由选点"
	txt(1059,593,mode,16,MIST,true)
	txt(1487,593,right,18,CYAN,true,2)
	txt(1059,620,note,16,WHITE,true)
	meter(1040,637,473,float(a.game.score if plan else gain)/quota,MINT)

func sortie_bar(ground):
	var a=host
	box(0,822,1600,78,Color("061525fa"))
	bar(Vector2(84,822),Vector2(1516,822),Color("9bcae849"))
	txt(84,869,"B   返回" if a.pad else "Esc   返回",18)
	button_(230,838,197,"LS    操控试飞" if a.pad else "T    操控试飞",a.start_lesson)
	var msg="↑ ↓  规模     ← →  据点     Q / E  机型     Tab  难度" if ground else "↑ ↓  选择项目      ← →  调整       Q / E  机型"
	if a.pad: msg="十字键  规模和据点      LB / RB  机型      X  航线" if ground else "十字键  选择与调整       LB / RB  机型"
	txt(470,869,msg,17,MIST,true)
	button_(1030,836,218,"Start    直接出击" if a.pad else "X    直接出击",a.direct)
	var x=1270
	box(x,833,245,52,Color("ee364f"))
	txt(x+122,867,"A     编队起飞    ›" if a.pad else "Enter     编队起飞    ›",21,WHITE,true,1)
	a.clicks.append([Rect2(x,833,245,52),func():
		if not ground: a.choice=0
		a.activate()])


func ground_brief(plan=false):
	var a = host
	var idx = a.choice if plan else a.recon_site
	var name_ = a.REGIONS[idx]
	box(0,0,1600,900,Color("061727"))
	box(0,0,1600,136,Color("0c263c"))
	draw_colored_polygon([Vector2(86,49),Vector2(92,38),Vector2(107,38),Vector2(101,49)],Color("ff4054"))
	txt(122,49,"M I S S I O N   0 2    /    S U M M I T   S I E G E",15,CYAN,true)
	txt(82,109,"航线规划" if plan else "群山总攻",46,WHITE,true)
	txt(303,107,"按顺序选点" if plan else "得分达标即撤离",19,MIST)
	sky_button(666,51)
	txt(1190,59,"对地     /     "+a.RANKS[a.difficulty],16,MIST,true,2)
	txt(1190,107,a.PLANES[a.plane]+"  ×  "+a.PARTNERS[a.pilot],29,WHITE,true,2)
	emblem(1220,76,116)
	button_(1366,51,148,"切换搭档  C",func():a.pilot=1-a.pilot)
	picture("recon/"+("night-" if a.night else "")+["west","east","mid","summit"][idx],84,139,932,421)
	box(105,157,224,34,Color("041729e0"))
	txt(116,180,"●   RECON    /    "+("NIGHT" if a.night else "DAY")+"    /    "+"WEMS"[idx]+"   0%d"%(idx+1),14,WHITE,true)
	box(550,236,202,78,Color("031425ee"))
	txt(567,269,(["西侧红塔","东侧红塔","山腰红塔","山顶金核"][idx]+("    +1600" if idx==3 else "    +1200")),19,GOLD,true)
	txt(567,298,"含连爆    "+("2800" if idx==3 else "2400")+" 分",15)
	box(84,462,932,98,Color("04172a9c"))
	button_(110,500,46,"‹",func():a.change(-1))
	txt(172,535,name_,28,WHITE,true)
	button_(304,500,46,"›",func():a.change(1))
	button_(820,500,169,("移出航线  " if idx in a.route else "加入航线  ")+("X" if a.pad else "R"),func():
		if plan: a.mark()
		elif idx in a.route: a.route.erase(idx)
		else: a.route.append(idx))
	if a.assault!=2:
		txt(393,508,"可选护送    /    白鹭号",16,CYAN,true)
		txt(393,536,"%s  前往西桥口"%("View + →" if a.pad else "7"),18,WHITE,true)
	corners(84,139,932,421)
	site_map(idx,plan)
	box(84,563,932,78,Color("0d2a41"))
	var line=a.audio.lines[a.SURVEY_CALLS[idx]]
	var k={"control":0,"falcon":1,"night":2}.get(line[0],0)
	portrait(87,564,77,k)
	txt(178,593,["苍穹","隼一","隼二"][k],14,MIST,true)
	txt(178,620,["SKYLINE","FALCON 01","FALCON 02"][k],17,CYAN,true)
	box(326,578,1,49,Color("6c97b966"))
	txt(347,609,line[1],19,WHITE,true)
	if not plan: button_(952,578,48,"↻",func():a.survey(idx,0.))
	if plan:
		center(729,"下一目标    /    "+name_,29,GOLD,true)
		footer("← →  据点     A  加入 / 移出     B  返回" if a.pad else "← →  据点     Enter  加入 / 移出     Esc  返回")
		return
	for i in 3:
		var x = 84+482*i
		var chosen = a.choice==i
		var c = DARK if chosen else WHITE
		box(x,660,465,117,Color("d9efff") if chosen else Color("122d45"))
		if chosen: box(x,660,6,117,RED)
		txt(x+25,709,"0%d     "%(i+1)+["总攻   SIEGE","标准   ASSAULT","速攻   SPRINT"][i],23,c,true)
		txt(x+435,713,str(a.QUOTA[i])+" 分",24,c,true,2)
		txt(x+86,753,["车库持续增援  ·  约 10 分钟","每库增援上限 8 辆","无中继、车库、车队"][i],16,c)
		a.clicks.append([Rect2(x,660,465,117),func():a.choice=i;a.assault=i])
	sortie_bar(true)

func portrait(x,y,size,index):
	draw_texture_rect_region(FACES,Rect2(x,y,size,size),Rect2(627*(index%2),627*int(index/2),627,627))

func nav():
	var a = host
	backdrop(true)
	accent(89,79,"F A L C O N     /     D U E T   0 7")
	var labels = []
	var name_ = ""
	var sub = ""
	var preview_ = ""
	match a.page:
		"drills":
			name_ = "专项演练"
			labels = ["自由试飞","山脊突袭","空中堡垒","黑冠一号","群山总攻"]
			if a.choice==0: preview_="airspace/"+("moon-" if a.night else "")+"cloud"
			elif a.choice==4: preview_="recon/"+("night-" if a.night else "")+"summit"
			else: preview_="drills/"+("moon-" if a.night else "")+["","ridge","ship","crown"][a.choice]
			sub = ["八处空域   /   选择试飞地点","速攻    /    7200 分","破坏枢纽，击沉要塞","击破长机，注意金翼共鸣","总攻    /    77400 分"][a.choice]
		"guide":
			name_ = "飞行手册"
			labels = ["基础飞行","搭档与交接","任务与弱点","僚机指令","手柄操作"]
			var tips = [
				["W 压头，S 抬头，A / D 滚转，Q / E 偏航。","按住 Z 改平，按 C 切换标准自动追踪。","Shift 加速，空格减速，同时按住进入高 G。","J 开火，F 发射。G 在简报换装，飞行时使用 SP。","短按 T 切换目标，长按跟拍，B 选择任务目标。","N 座舱，U / O 侧视，I 抬头，Y 仪表，K 摄影，8 掠影。"],
				["近距离 SCAN 满时按 V，标记目标 4.5 秒内伤害 ×1.4。","WASD 平移，方向键升降，Q / E 转向。","按住 Shift / RT 推进，耗尽后须冷却回满。J 连射，F 施放符卡。","灵梦追踪，魔理沙的极限火花会贯穿目标。","受击一次强制归机。主动归机可用灵力修复机体。","归机 4 秒内按 Shift 突进，角色 SYNC 满按 X 共鸣。"],
				["青色机械架势由战机击破，切换搭档追击本体。","破坏要塞枢纽可以打断蓄力与同侧防空火力。","黑冠金翼连线时，先破护卫的机械架势。","群山总攻中每座据点的核心与中继各自独立。","3 规划航线，1 展开地图，9 / 0 选炮台与舰艇。","View 加 LB / RB 选炮台与舰艇。展开后按 Y 规划。"],
				["4 自主接战。僚机会选择附近敌人。","5 伴随飞行。僚机回到机翼两侧。","6 集中攻击。全队优先追击当前目标。","僚机求救时按 7 或 View 加十字键右，选中追兵。"],
				["左摇杆俯仰与滚转，双肩键偏航，同时按下改平。","RT 加速，LT 减速，A 连射，B 导弹或符卡。","X 切换搭档，短按 Y 换目标，长按跟拍。","十字键右 SP，上干扰，下共鸣，左任务目标。","View 加左、下、上分别下达三种僚机指令。","按左摇杆摄影，右摇杆追踪，View 加右摇杆掠影。"]]
			for i in tips[a.choice].size(): txt(667,279+i*65,tips[a.choice][i],22)
	txt(87,168,name_,48,WHITE,true)
	for i in labels.size(): option(i,90,221+i*69,456,labels[i],"›","0%d"%(i+1))
	if preview_:
		picture(preview_,641,215,848,449)
		txt(648,724,sub,23,GOLD,true)
		sky_button(1284,103)
	footer("↑ ↓  选择      Enter  确认      Esc  返回      L  昼夜")

var air_brief=preload("res://airbrief/board.gd").new()

var polar_ui=preload("res://ferry/chart.gd").new()
var solar_ui=preload("res://solstice/chart.gd").new()
func brief():
	if host.mission==4:
		solar_ui.brief(self,host)
		return
	if host.mission==3:
		polar_ui.brief(self,host)
		return
	if host.mission==0:
		air_brief.draw(self,host)
		return
	if host.mission==1:
		ground_brief()
		return
	var a = host
	backdrop(true)
	accent(88,80,"M I S S I O N    B R I E F I N G")
	txt(86,172,"0%d   %s"%[a.mission+1,a.MISSIONS[a.mission]],52,WHITE,true)
	txt(88,237,["截击拒绝回应的不明机群，掩护侦察机。","自由选择攻击路线，累计取得 7,200 分。","自由练习飞行、近距机动和搭档切换。"][a.mission],24)
	txt(88,282,["追查入侵者的来路，摧毁敌方空中要塞。","击破核心引爆周边中继，独立炮台仍会反击。","没有时间限制，按暂停键可随时返航。"][a.mission],20,MIST)
	var labels = ["开始出击","机体","搭档","难度"]
	var values = ["SORTIE    →",a.PLANES[a.plane],a.PARTNERS[a.pilot],a.RANKS[a.difficulty]]
	for i in 4:
		option(i,89,356+i*71,510,labels[i],values[i])
	txt(90,677,"SP    /    "+a.sp_name()+"      ·      "+["梦想封印","极限火花"][a.pilot],20,GOLD,true)
	var center_ = Vector2(1126,365)
	box(772,68,722,595,Color("071e34c2"))
	for i in 13:
		bar(Vector2(792+i*55,94),Vector2(792+i*55,631),Color("599ece35"))
	for i in 11:
		bar(Vector2(792,94+i*53),Vector2(1452,94+i*53),Color("599ece35"))
	for i in 4:
		draw_arc(center_,(i+1)*67,0,TAU,100,Color("7caecc75"),1,true)
	txt(800,115,"N   ↑     AREA   0"+str(a.mission+1),16,MIST,true)
	if a.mission==1:
		var points = [Vector2(-88,71),Vector2(123,0),Vector2(-198,-88),Vector2(28,-197),Vector2(264,-181)]
		for i in 5:
			var p = center_+points[i]
			draw_circle(p,35,Color("ff807329"))
			draw_arc(p,26,0,TAU,32,RED,1.5,true)
			draw_circle(p,5,RED)
			txt(p.x+17,p.y-14,["WEST","PORT","PASS","SUMMIT","EAST"][i],15,WHITE,true)
	else:
		for i in 3:
			var p = center_+Vector2((i-1)*135,-90-abs(i-1)*50)
			for j in 3:
				var q = p+Vector2((j-1)*24,-abs(j-1)*18)
				if a.mission==0: draw_colored_polygon([q+Vector2(0,8),q+Vector2(7,-7),q+Vector2(-7,-7)],RED)
		draw_dashed_line(center_+Vector2(0,193),center_-Vector2(0,40),CYAN,2,9)
	var here = center_+Vector2(0,211)
	draw_colored_polygon([here+Vector2(0,-14),here+Vector2(-12,11),here,here+Vector2(12,11)],MINT)
	txt(here.x+24,here.y+6,"FALCON",16,MINT,true)
	draw_arc(here,10+fmod(a.clock*38,67),0,TAU,50,Color(MINT,.6),1,true)
	txt(1486,701,"BEST   %06d"%a.best[a.mission],18,GOLD,true,2) if a.mission<2 else emblem(1320,700,145)
	sortie_bar(false)
	radio(772)

func radio(y):
	var a = host.audio
	if a.words:
		box(407,y-58,786,78,Color("04132bd9"))
		center(y-31,a.speaker,17,RED if "CROWN" in a.speaker else CYAN,true)
		center(y+3,"‹    "+a.words+"    ›",22)

func menu():
	var a = host
	if a.game==null:
		backdrop(true)
	else:
		box(0,0,1600,900,Color("041329bc"))
	var opts = []
	var values = []
	accent(110,104,"S K Y   D U E T    /    F A L C O N")
	if a.page=="settings":
		txt(110,207,"系统设置",52,WHITE,true)
		opts = ["飞行操控","默认视角","画面质量","总音量","窗口模式","动态画质","击破特写","镜头震动","配乐","通话","滚转响应","对空行动","无线电头像","界面显示","返回"]
		values = ["专家" if a.expert else "标准 · 自动追踪","座舱" if a.cockpit else "尾追",["流畅","均衡","精细"][a.quality],str(a.volume*10)+"%","切换全屏","开启" if a.auto_quality else "关闭","开启" if a.highlights else "关闭","开启" if a.hud_shake else "关闭",str(a.bgm*10)+"%",str(a.radio_level*10)+"%",["平稳","均衡","灵敏"][a.roll_preset],"短程演练" if a.short_option else "完整行动",["动态特写","静态立绘","仅字幕"][a.radio_face],"精简" if a.simple_ui else "完整","←"]
	var offset=clampi(a.choice-4,0,maxi(0,opts.size()-9))
	for i in range(offset,mini(offset+9,opts.size())):
		option(i,110,236+(i-offset)*64,465,opts[i],values[i])
	if a.choice==8:
		a.library.draw(self,a)
	elif a.choice==12:
		transmission.example(a)
	else:
		var notes:=[
			"专家模式手动滚转。标准模式辅助追踪目标。",
			"选择起飞后的默认视角。",
			"画质越高，远处云层和地表的细节越丰富。",
			"同时调整音乐、通话和战斗音效。",
			"在全屏和窗口模式间切换。",
			"帧率下降时，自动降低画面分辨率。",
			"击破重要目标后，短暂切换到特写镜头。",
			"控制机动和受击时的镜头晃动。",
			"单独调整背景音乐音量。",
			"单独调整无线电语音音量。",
			"如果容易滚转过头，可以试试平稳。",
			"选择完整任务或较短的练习流程。",
			"",
			"精简模式只在需要时显示按键和次要状态。" if a.simple_ui else "完整模式常驻显示僚机、装备和飞行数据。",
			"保存设置并返回。"]
		txt(770,399,opts[a.choice],33,WHITE,true)
		txt(770,459,notes[a.choice],21,MIST)
		if a.choice==13:
			txt(770,513,"按住 View 查看战术地图和详细状态。" if a.pad else "按住 1 查看战术地图和详细状态。",18,MINT,true)
		elif a.choice<12:
			button_(770,523,209,"界面显示     "+("精简" if a.simple_ui else "完整"),func():a.choice=13)
	bar(Vector2(110,820),Vector2(1490,820),Color("ffffff42"))
	txt(110,867,"十字键上下选择    左右调整" if a.pad else "↑ ↓  选择      ← →  调整",18,MIST)
	button_(1304,836,186,"B    返回" if a.pad else "Esc    返回",a.back)

var hold=preload("res://hud/hold.gd").new(self)
var campaign_page=preload("res://campaign/chapter.gd").new(self)
var debrief=preload("res://hud/debrief.gd").new(self)
func _input(event:InputEvent):
	if host and host.page=="result" and host.game and host.page_time>.1:
		debrief._input_panel(host,event)

var jet_heat:ColorRect
func _draw():
	chant.visible=false
	chant.reserved.clear()
	if jet_heat:jet_heat.visible=false
	if not host: return
	if scope_panel: scope_panel.visible=false
	if seat_glass:seat_glass.visible=false
	host.clicks.clear()
	match host.page:
		"title": title()
		"hangar","duet": host.hangar.draw_ui(self)
		"pause": hold.show(host)
		"result": debrief.show(host)
		"trophies":host.cards.show(self,host)
		"intel":host.intel.show(self,host)
		"trial_pause","trial_result":host.intel.panel(self,host)
		"campaign":
			campaign_page.show(host)
			host.intel.link(self,host,Rect2(682,829,234,52))
		"records": host.book.show(self,host)
		"airwaves": host.waves.show(self,host)
		"photo","trace","prints": host.album.draw_ui(self)
		"spaces": host.Airfields.show(self,host)
		"drills","guide":
			nav()
			if host.page=="drills":host.intel.link(self,host,Rect2(88,604,274,50))
		"lesson": host.lesson.draw(self,host.game)
		"plan": ground_brief(true)
		"brief": brief()
		"loading":
			backdrop(true)
			center(435,"S O R T I E    /    0%d"%(host.mission if host.mission>=3 else host.mission+1),23,GOLD,true)
			center(494,"正在整备飞行编队",29,WHITE,true)
		"play":
			shadowed = true
			combat(host.game)
			if host.intel.flight.active:host.intel.clock_face(self,host.game)
			host.game.cards.hud(self,host.game)
			host.game.rival.hud(self,host.game)
			if host.game.mission==1:Express.hud(self,host.game)
			if host.game.mission==0:preload("res://vault/strip.gd").hud(self,host.game)
			shadowed = false
		_: menu()
	if host.page=="drills" or host.page=="brief" and (host.mission==1 or not air_brief.pair.viewport):
		host.sp_menu.draw(self,host)


func brackets(p,d,c):
	for x in [-1,1]:
		for y in [-1,1]:
			var q = p+Vector2(x,y)*d
			bar(q,q-Vector2(x*d*.48,0),c,2.3)
			bar(q,q-Vector2(0,y*d*.48),c,2.3)

var tags=[]
func air_tag(g,u,screen:Vector2,d:float,active:bool):
	var color=GOLD if active else Color("97ffb3")
	var radius=clampf((22. if active else 13.)+u.radius*324./maxf(380.,d),16.,54.)
	var name_=short_call(u)
	if active: name_=("ACE  " if u.important and u.air else "TGT  " if g.objective(u) else "OPT  ")+name_
	var w=heavy.get_string_size(name_,0,-1,18 if active else 15).x
	var label=Rect2(screen.x-w*.5-5,screen.y-radius-34,w+10.,28.)
	var free=active or not tags.any(func(area):return area.intersects(label))
	if free:
		tags.append(label)
		txt(screen.x,label.position.y+21,name_,18 if active else 15,color,true,1)
	for x in [-1,1]:
		for y in [-1,1]:
			var q=screen+Vector2(x,y)*radius
			var points=[q-Vector2(x*radius*.48,0),q,q-Vector2(0,y*radius*.48)]
			draw_polyline(points,Color("041323cf"),4.3 if active else 3.8,true)
			draw_polyline(points,color,2.4 if active else 1.85,true)
	if not active: return
	if g.lock>0. and g.lock<1.:
		draw_arc(screen,radius*.88,-PI/2,TAU*g.lock-PI/2,52,color,2.2,true)
	var info="遮挡" if not g.terrain_seen else "射程外" if d>g.lock_range else "LINK" if g.duo.ready else "LOCK" if g.lock>=1. else "TGT"
	var tint=MINT if info=="LINK" else color
	var y=screen.y+radius+9.
	var x=screen.x-56
	box(x-3,y-2,119,25,Color("02142baa"))
	box(x,y,48,21,tint)
	shadowed=false
	txt(x+24,y+16,info,14 if info!="射程外" else 12,DARK,true,1)
	shadowed=true
	txt(x+112,y+16,"%d m"%roundi(d),16,tint,true,2)
	if u.hp<u.health or u.important:
		meter(x,y+25,112,u.hp/u.health,RED)
		if u.armor>0.: meter(x,y+31,112,u.guard/u.armor,CYAN)

func marker(g,u):
	if not u.alive or finale.active and u.offline: return
	var cam = g.cam
	var v = g.aim(u)
	var active = u==g.target
	var required = u.kind=="RECON" or not u.friend and g.objective(u)
	var d = g.pos.distance_to(v)
	if not active:
		if u.retreat: return
		if d<36 or d>(10500 if required or finale.active and not u.friend else 2950): return
		if g.human and not u.friend and u.air and d>g.duo.RANGE[host.pilot]*1.13: return
		if g.mission==1 and not u.air and (d>1550 or not required and d>720): return
	var offset = cam.to_local(v)
	var screen = cam.unproject_position(v)
	var c = CYAN if u.friend else GOLD if required else MINT
	if active:
		c=RED if g.lock>=1 or g.human and d<g.lock_range else GOLD if required else WHITE
	if active and edge_guide.active:return
	if active and u==g.selection.pinned and offset.z<0:
		var pulse:=clampf(1.-(g.time-g.selection.switched)/.24,0.,1.)
		if pulse>0.:brackets(screen,33.+pulse*pulse*32.,Color(c,pulse*.9))
	if not active and (offset.z>=0 or not Rect2(41,125,1518,625).has_point(screen)):return
	if active:chant.reserve(Rect2(screen-Vector2(62,87),Vector2(126,152)))
	if minimal.active(g) and not active and not u.friend and u.air and not u.important and u.kind not in ["CROWN","FORTRESS","SEAL","GATE"]:
		minimal.contact(screen,u in g.ready_sp)
		return
	if finale.active and not u.friend and u.kind in ["FORTRESS","SEAL","AA","CIWS","CROWN"]:
		finale.contact(g,u,screen,d,active)
		return
	if g.mission==0 and not u.friend and (u.air or active and u.kind in ["GATE","FORTRESS","SEAL"]):
		if not active and not finale.active and tags.any(func(area):return area.intersects(Rect2(screen-Vector2(15,15),Vector2(30,30)))):return
		if active and u.air and not finale.active:target_hud.target(g,u,screen,d)
		elif g.human or g.duo.recall: duet_hud.target(g,u,screen,d,active)
		else: air_tag(g,u,screen,d,active)
		return
	if active:
		var radius=clampf(24+u.radius*390/maxf(300,d),26,75)
		brackets(screen,radius,c)
		if g.lock>0: draw_arc(screen,radius*.88,-PI/2,TAU*g.lock-PI/2,64,c,2.2,true)
		var side=1 if screen.x<1120 else -1
		var q=screen+Vector2((radius+60)*side,-radius-46)
		q.y=clampf(q.y,182.,684.)
		bar(screen+Vector2(radius*side,0),q,Color(c,.84),1.4)
		var x=q.x-212 if side<0 else q.x
		box(x,q.y-26,212,54,Color("04162de0"))
		box(x,q.y-26,3,54,c)
		txt(x+10,q.y-6,u.name_,17,WHITE,true)
		var info="遮挡" if not g.terrain_seen else "射程外" if d>g.lock_range else "LINK" if g.duo.ready else "LOCK" if g.lock>=1 else "TGT"
		var tint=MINT if info in ["TGT","LINK"] else RED if info=="LOCK" else GOLD
		box(x+8,q.y+3,72,21,tint)
		shadowed=false
		txt(x+44,q.y+19,info,14,DARK,true,1)
		shadowed=true
		txt(x+200,q.y+20,"%d m"%roundi(d),16,tint,true,2)
		meter(x,q.y+28,212,u.hp/u.health,RED)
		if u.armor>0: meter(x,q.y+34,212,u.guard/u.armor,CYAN)
	elif u.friend:
		if not required and (d>800 or u.site>1 and d>160.): return
		var shift=clampf(950./d,9.,24.)
		var mark=screen-Vector2(0,shift)
		draw_polyline([mark+Vector2(-9,4),mark+Vector2(0,-2),mark+Vector2(9,4)],DARK,4,true)
		draw_polyline([mark+Vector2(-9,4),mark+Vector2(0,-2),mark+Vector2(9,4)],CYAN,2,true)
		if d<125 or required or u.hp<=50: txt(mark.x,mark.y-12,u.name_,15,RED if u.hp<=50 else CYAN,true,1)
	else:
		var r = 10 if required else 6
		draw_polyline([screen+Vector2(0,-r),screen+Vector2(r,0),screen+Vector2(0,r),screen+Vector2(-r,0),screen+Vector2(0,-r)],c,1.6,true)
		if d<1250 and u.important: txt(screen.x,screen.y-18,u.name_,14,c,true,1)

var seat_projection=preload("res://cockpit/projection.gd").new()
var seat_glass:ColorRect
var scope_panel
var scope_id=0

func relief(g,p,r,limit,f):
	if not scope_panel:
		scope_panel=preload("res://hud/scope_chart.gd").new()
		add_child(scope_panel)
	scope_panel.update_scope(g,p,r,limit,f,host.hud_shake)

func short_call(u):
	if ground_ui.active: return ground_ui.Chart.name_of(u,true)
	if finale.active: return finale.label(u)
	if u.kind=="CORE": return ["TOWER W","TOWER E","TOWER M","SUMMIT"][u.site]
	return u.name_.replace("BLACK CROWN","CROWN")

func radar(g):
	air_chart.show(g)

func calls(g):
	# Share the radio portrait, speaker waveform and wide subtitle layout
	# with the fortress. The opening title retains the centre line.
	finale.transmit(g)

func readout(g):
	if finale.active:
		finale.flight(g)
		radar(g)
		systems(g)
		finale.extras(g)
		return
	var c = Color("98ffcb")
	if g.mission==0:
		if not host.intel.flight.active:duet_hud.air_report(g)
	elif not g.gates and not host.intel.flight.active:
		txt(40,39,"TIME",15,c,true)
		txt(120,39,"%02d:%02d"%[int(g.time)/60,int(g.time)%60],16,WHITE,true)
		txt(186,39,"TOTAL" if g.mission==1 else "SCORE",15,c,true)
		txt(350,39,"%07d"%(g.score+g.bonus),18,WHITE,true,2)
		txt(40,68,"TGT",18,c,true)
		var task="山脊得分" if g.mission==1 else g.stage_name()
		txt(95,68,task,mini(19,floori(192./maxi(1,task.length()))),WHITE,true)
	if g.mission==1 and not host.intel.flight.active: txt(350,68,"%d / %d"%[g.score,g.quota],22,GOLD,true,2)
	if g.recon and g.recon.alive:
		escort_hud.report(g)
	elif g.mission!=0 and g.target and g.target.alive:
		box(40,79,309,49,Color("061a2fb6"))
		if g.target.kind=="CORE":
			box(43,83,36,19,GOLD)
			shadowed=false
			txt(61,98,"核心",13,DARK,true,1)
			shadowed=true
		txt(85 if g.target.kind=="CORE" else 49,99,g.target.name_,16,WHITE,true)
		txt(339,99,("遮挡" if not g.terrain_seen else ("SPELL  " if g.human else "MSL  ")+"≤ %d m"%g.lock_range),14,GOLD if g.mission==1 else CYAN,true,2)
		if g.target.armor>0:
			var magic_guard=g.target.kind=="GATE" or g.target.kind=="SEAL" and g.target.site>0
			var mode = "魔法架势" if magic_guard else "机械架势"
			txt(49,121,mode if g.target.guard>0 else "BREAK    %.1f s"%maxf(0,g.target.armor_time),15,MINT if g.target.guard else GOLD,true)
			txt(339,121,"搭档攻击" if magic_guard==(g.target.guard>0) else "战机攻击",15,c,true,2)
		else:
			var chained = g.enemies.filter(func(u):return u.owner_==g.target)
			var amount = g.points(g.target)
			for unit in chained: amount += unit.value
			txt(49,120,"可连爆 %d 座"%chained.size() if chained else "RANGE   %d m"%g.pos.distance_to(g.target.pos),14,WHITE,true)
			txt(338,120,("打断 +%d" if g.target.kind=="FAIRY" else "+%d PTS")%amount,14,GOLD,true,2)
	if g.human or g.duo.recall: duet_hud.compass(g)
	if g.boss and g.boss.alive:
		var b = g.boss
		center(94,b.name_,19,WHITE,true)
		for i in 10:
			box(511+i*28,103,25,7,CYAN if (i+1)*b.armor<=b.guard*10.0+.01 else Color("06253b99"))
		box(809,103,280,7,Color("06253b99"))
		box(809,103,280*b.hp/b.health,7,RED)
	if g.human: duet_hud.dials(g)
	elif g.duo.recall:
		duet_hud.rendezvous(g)
		air_data.tape(g,1.)
	radar(g)
	systems(g)
	calls(g)

func meter(x,y,w,fraction,col):
	box(x,y,w,5,Color("60748582"))
	box(x,y,w*clampf(fraction,0.,1.),5,col)

func systems(g):
	if minimal.active(g):minimal.status(g)
	else:duet_hud.systems(g)
	if ground_ui.active and g.map_open: return
	if not g.map_open and (not host.simple_ui or g.time-g.order_at<2.14 or g.rescue.active):wing_display.show(g)
	if not host.simple_ui and g.mission==1 and g.time>=g.wing_until and not g.human and g.time<6.5 and not g.incoming and not g.inbound and not g.lock_warning and not host.route and not g.ridge.pulse and (g.message_time<=0 or "ENGAGE" in g.message) and not g.ridge.chain_log:
		box(610,815,380,40,Color("041629cd"))
		center(841,"[3]   规划航线        [1]  展开地图" if not host.pad else "按住 VIEW 展开地图　＋ Y 规划",17,WHITE,true)


func trial_height(g,seat:bool):
	var floor_y:float=g.sky.height_at(g.pos.x,g.pos.z)
	var distance:float=g.pos.y-floor_y
	if distance<0. or distance>=175. or g.clearance.alert:return
	var wet:=absf(floor_y-g.sky.water_level)<.01
	var active:bool=wet and g.wake.count>1 and g.wake.last>=0.
	var tone:Color=CYAN if active else MIST if wet else MINT
	var x:=1531 if seat else 1504
	var y:=89 if seat else 369
	box(x-52,y-14,106,28,Color("021722ad"))
	if wet:
		for k in [-2,2]:
			draw_polyline([Vector2(x-45,y+k),Vector2(x-42,y+k-2),Vector2(x-39,y+k),Vector2(x-36,y+k-2),Vector2(x-33,y+k)],tone,1.4,true)
	txt(x-29,y+4,"掠水" if active else "离水" if wet else "AGL",13,tone,true)
	txt(x+31,y+5,"%.1f"%distance if wet and distance<36. else str(roundi(distance)),16,WHITE,true,2)
	txt(x+35,y+5,"m",13,tone,true)

func combat(g):
	transmission.reset()
	if not g or g.hide_hud or g.cut or g.pass_cam.active or g.down:edge_guide.clear()
	if g and g.plumes:g.plumes.heat_screen(self,g)
	if not g or g.hide_hud: return
	if g.pass_cam.active:
		pass_strip.show(g)
		box(1538,12,52,52,Color("00102099"))
		for x in [1557,1567]:box(x,30,4,16,WHITE)
		return
	ground_ui.active=g.mission==1
	if ground_ui.active and g.cut=="kill" and g.ridge.kill_unit:
		ground_ui.kill(g)
		return
	finale.active=g.mission==0 and g.phase in [6,7]
	if (finale.active or g.ace_fall.active or g.bastion.lost) and finale.special(g): return
	if g.cut:
		if g.mission==0 and g.air.vault and (g.cut=="vault" or g.cut=="kill" and g.air.vault.shattered):
			preload("res://vault/strip.gd").intro(self,g)
			return
		if g.cut=="heron":
			Express.intro(self,g)
			return
		if g.cut=="rival":
			g.rival.reel.strip(self,g)
			return
		if g.mission==1 and g.cut=="raiju":
			g.ridge.storm.title(self,g)
			return
		if g.mission==4 and solar_ui.scene(self,g):return
		if g.mission==3 and polar_ui.scene(self,g):return
		if g.cinema_rig.draw(self,g): return
		if g.cut=="takeoff" and g.departure:
			g.departure.draw_ui(self,g)
			return
		box(0,0,1600,92,Color("020914"))
		box(0,808,1600,92,Color("020914"))
		accent(78,59,"S K Y   D U E T     /     0%d"%(g.mission if g.mission>=3 else g.mission+1),GOLD)
		txt(1515,59,"A    跳过" if host.pad else "ENTER    跳过",17,MIST,true,2)
		if g.crest and g.cut=="entry":
			var p = Vector2(270,421)
			draw_arc(p,84,0,TAU,72,GOLD,3,true)
			draw_arc(p,74,0,TAU,72,GOLD,1,true)
			draw_colored_polygon([p+Vector2(-59,-34),p+Vector2(-25,-9),p+Vector2(0,-52),p+Vector2(25,-9),p+Vector2(59,-34),p+Vector2(43,32),p+Vector2(-43,32)],GOLD)
		txt(78,755,g.caption,34,WHITE,true)
		radio(870)
		return
	var seat = g.seat.active and not g.pass_cam.active
	if seat and g.mission!=2 and g.map_open: seat=false
	if not seat and not g.map_open and not g.pass_cam.active and g.seat.glass>.001:
		preload("res://cockpit.gd").draw_seat(self,g)
	tags.clear()
	if seat:
		ground_ui.active=false
		finale.active=false
		preload("res://cockpit.gd").draw_seat(self,g)
	edge_guide.prepare(g,seat)
	transmission.prepare(g,seat)
	if not ground_ui.active:edge_guide.reserve()
	if seat:
		seat_projection.show(self,g)
		if g.mission==2:
			tags.clear()
			trial_hud.show(g,true)
			return

	var center_ = Vector2(800,450)
	var c = MINT
	var reticle = g.cam.unproject_position(g.pos+g.front*1800)
	if not g.lock_cam and reticle.distance_to(center_)<320 and g.human:
		var sight=GOLD if g.target and g.target.alive and g.pos.distance_to(g.aim(g.target))>g.lock_range else CYAN
		draw_circle(reticle,1.9,sight)
		for i in 2:
			var a=PI*(.5+i)
			draw_arc(reticle,10.,a-.96,a+.96,18,DARK,2.6,true)
			draw_arc(reticle,10.,a-.96,a+.96,18,sight,1.15,true)
		for side in [-1,1]:
			var points=[reticle+Vector2(side*6,0),reticle+Vector2(side*12,0),reticle+Vector2(side*18,-6),reticle+Vector2(side*39,-6)]
			draw_polyline(points,DARK,2.8,true)
			draw_polyline(points,sight,1.4,true)
	elif not seat and not g.lock_cam and reticle.distance_to(center_)<320 and not g.duo.recall:
		draw_arc(reticle,10,0,TAU,48,Color("032534bc"),3.,true)
		draw_arc(reticle,10,0,TAU,48,c,1.15,true)
		draw_circle(reticle,1.9,c)
		for s in [-1,1]:
			var path=[reticle+Vector2(s*9,0),reticle+Vector2(s*16,-6),reticle+Vector2(s*40,-6)]
			draw_polyline(path,Color("032534bc"),3.,true)
			draw_polyline(path,c,1.25,true)
	if not seat:
		box(1543,19,35,35,Color("071c31ad"))
		for i in 2: box(1553+9*i,28,4,16,WHITE)
	if g.mission==2:
		trial_hud.show(g,false)
		return
	relay_hud.observe(g)
	if ground_ui.active:
		ground_ui.show(g)
		relay_hud.graze_row(g)
		systems(g)
	elif not seat:
		if finale.active: finale.begin(g)
		if g.map_open:tags.append(Rect2(18,510,493,379))
		for u in g.friends:
			if not u.air: marker(g,u)
		if g.target and not finale.active: marker(g,g.target)
		escort_hud.guide(g)
		for u in g.enemies:
			if u!=g.target: marker(g,u)
		if g.target and finale.active: marker(g,g.target)
		relay_hud.graze_row(g)
		if not finale.active:verdict_hud.feed(g)
		chant.present(self,g)
		if not finale.active: duet_hud.formation(g)
		readout(g)
	if not seat and not g.human and not g.duo.recall:flight_strip.show(g)
	if seat or ground_ui.active:chant.present(self,g)
	if seat:
		escort_hud.guide(g,true)
		escort_hud.formation(g,true)
	edge_guide.show(g)
	watch_hud.show(g)
	launch_feed.show(g)
	if not seat:relay_hud.slip_readout(g)
	if not alerts.show(g,seat):
		minimal.warn(g)
	if g.sigil.active:
		var cue=g.sigil.hud_text()
		if cue:
			var px=heavy.get_string_size(cue,0,-1,18).x+42.
			var color=g.sigil.active.color
			box(800-px*.5,257,px,34,Color("081725de"))
			box(800-px*.5,289,px*(1.-clampf(g.sigil.active.age/g.sigil.active.windup,0.,1.)),2,color)
			center(281,cue,18,color,true)
	if g.mission==3 and not g.rival.practice:polar_ui.play(self,g,seat)
	if g.mission==4 and not g.rival.practice:solar_ui.play(self,g,seat)
	if g.mission==0 and g.phase==4:g.air.escort.diversion.warning(self,g)
	if g.fairies.active():g.fairies.warning(self,g)
	if g.special_attack.live:g.special_attack.warning(self,g)
	if g.foreshadow.sector>=0:g.foreshadow.draw(self,g)
	if g.mission==0 and g.air.rivals.live:g.air.rivals.warning(self,g)
	if g.mission==1:
		if g.ridge.phoenix.live() and not g.ridge.tandem.next:g.ridge.phoenix.warning(self,g)
		else:g.ridge.tandem.warning(self,g)
	if g.mission==1 and g.ridge.lark.active:g.ridge.lark.hud(self,g)
	if g.mission==1 and g.ridge.storm.guiding:g.ridge.storm.hud(self,g)
	if not finale.active and not ground_ui.active:verdict_hud.show(g)
	if g.message_time>0 and ground_ui.active and not "ENGAGE" in g.message:
		ground_ui.notice(g)
	elif g.message_time>0 and not (seat and "ENGAGE" in g.message) and not (finale.active and "BREAK" in g.message) and not (g.boss and g.boss.alive and "ENGAGE" in g.message):
		if "ENGAGE" in g.message:
			for side in [-1,1]:
				bar(Vector2(800+side*113,99),Vector2(800+side*185,99),MINT,1.5)
				bar(Vector2(800+side*116,103),Vector2(800+side*160,103),MINT,1)
			center(105,["MISSION 01  /  INTERCEPT","MISSION 02  /  SUMMIT SIEGE","FREE FLIGHT","MISSION 03  /  NIGHT FERRY","MISSION 04  /  ECLIPSE RUN"][g.mission],17,MINT,true)
			var stage:String=g.stage_name()
			if g.mission==0 and g.phase==0:stage="云上截击  ·  "+stage
			center(141,stage+("    ·    累计 %d 分"%g.quota if g.mission==1 else ""),24,WHITE,true)
		else: center(174,g.message,19,GOLD,true)
	if g.recovery>0: center(753,"POD    /    %.1f"%g.recovery,17,RED,true)

	if seat and g.mission==0 and g.phase==6: finale.cabin(g)
	if seat and (g.time-g.order_at<2.14 or g.rescue.active):wing_display.show(g)
	var alert:bool=not seat and (g.incoming or g.inbound or g.lock_warning)
	if alert:draw_set_transform(Vector2(0,-77))
	var order_notice:bool=wing_display.notice(g)
	if not order_notice and not g.map_open:g.rescue.draw(self,g)
	if alert:draw_set_transform(Vector2.ZERO)
	if not seat and not order_notice and not g.map_open:
		if not relay_hud.prompt(g) and not launch_feed.occupied and not g.rescue.active and g.time>=g.rescue.notice_end:chant.prompt(self,g)
