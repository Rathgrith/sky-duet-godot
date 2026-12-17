extends RefCounted
## All measurements are in the 1280 x 720 reference layout. The canvas
## receives mouse events in the game's 1600 x 900 virtual resolution.
const SCALE:=1.25
const FRAME:=Rect2(0,0,1280,720)
const TITLES:=["CLOUD SEA","CLOUD PASS","SCARLET DUSK","STORM FRONT","GOLDEN HOUR","MISTY LAKE","MAPLE GORGE","MIRAI BAY"]
const ALT:=[4530,2800,5420,4790,4450,1960,1820,1680]
const LOW:=[0,0,6,6,6,806,741,6]
const DAY:=[
	"压低一侧机翼再松杆，感受逐渐稳定的转弯。","加速穿过云墙，回头找找落在云上的机影。",
	"迎着晚霞缓缓滚转，看绯红的云带绕过座舱。","从座舱望向云墙，看闪电照亮雨幕。",
	"背对夕阳转弯，看金色余晖掠过机翼。","对准第一座鸟居，跟着钟声穿过湖上的花雨。",
	"飞过红叶掩映的灯桥，从侧窗望向双瀑。","沿着海峡下降，穿过跨海大桥，向西绕过电视塔。"]
const NIGHT:=[
	"向右轻转，迎着月亮飞过银蓝色云海。","从云隙间俯瞰岸边的灯火。",
	"向上拉起机头，看绯红极光掠过座舱。","跟着闪电的亮光，看看暴雨中的云墙。",
	"掠过云顶，向上看紫色云带与极光。","贴近鸟居，穿过月光下的樱花雨。",
	"沿着灯笼向前飞，看月光照亮双瀑。","沿海岸的灯带转向，在摩天轮旁看城市倒影。"]
const WATER:=[
	[],[],
	["沿西岸掠过灯塔，在下一座岛前拉起。","让灯塔留在右舷，在下一座岛前拉起。"],
	["贴着浪尖穿过雨幕，看闪电照亮海面。","留意浪尖，闪电会在海上铺开一条光路。"],
	["沿东岸的开阔水道直飞，灯塔在左舷。","从灯塔右侧通过，看看水面上的灯影。"],
	["掠过湖上的落花，从悬浮的鸟居下方穿过。","贴近湖面，从月光下的浮岛底部飞过。"],
	["从铁路桥下穿过，接近河岸时拉起。","循着桥灯穿过铁路桥，接近河岸时拉起。"],
	["贴近海面飞向跨海大桥，从桥下穿过。","沿着桥灯飞向海峡，从跨海大桥下穿过。"]]
const WHITE:=Color("fffdf8")
const DIM:=Color("d0deee")
const ICE:=Color("a5eeff")
const GOLD:=Color("ffda89")
const INK:=Color("0e1f36")
const RECT_BACK:=Rect2(1129,29,82,49)
const LIGHT:=Rect2(72,93,184,40)
const BELL:=Rect2(631,324,189,33)
const WATER_X:=[0,0,316,311,309,292,305,283]

static func _card(i:int)->Rect2:
	return Rect2(71.7+i*143.6,497.4,131.45,106.2)

static func _select(a,p:Vector2)->int:
	for i in 8:
		if _card(i).has_point(p):
			if a.choice!=i:
				a.choice=i
				a.audio.play("move")
			return i
	return -1

static func hover(a,mouse:Vector2)->bool:
	var p:=mouse/SCALE
	a.hud.set_meta("af_cursor",p)
	return _select(a,p)>=0

static func _source(a,p:Vector2)->String:
	var i:int=a.choice
	if i==6 and BELL.has_point(p):return "bells"
	if i>=2 and Rect2(WATER_X[i],324,174,33).has_point(p):return "skim"
	if i>=2 and Rect2(WATER_X[i]+191,324,119,33).has_point(p) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):return "peek"
	return ""

static func click(a,mouse:Vector2)->bool:
	var p:=mouse/SCALE
	var cross:float=1083.-a.PARTNERS[a.pilot].length()*16.-17.
	var start:float=cross-17.-a.hud.heavy.get_string_size(a.PLANES[a.plane],0,-1,16).x
	if _select(a,p)>=0:
		a.launch_airfield(a.airfield_route())
		return true
	var mode:=_source(a,p)
	if mode:
		a.hud.set_meta("af_cursor",p)
		if mode!="peek":a.launch_airfield(mode)
		return true
	if RECT_BACK.has_point(p):a.back()
	elif LIGHT.has_point(p):a.night=not a.night if p.x>217 else p.x>=146
	elif Rect2(start-90,20,84,64).has_point(p) or Rect2(cross,25,1104-cross,52).has_point(p):a.pilot=1-a.pilot
	elif Rect2(start-6,25,cross-start+6,52).has_point(p):a.plane=(a.plane+1)%4
	elif Rect2(1124,673,40,38).has_point(p):
		if a.volume>0:
			a.hud.set_meta("af_volume",a.volume)
			a.volume=0
		else:a.volume=a.hud.get_meta("af_volume",8)
		a.configure()
	elif Rect2(1170,673,42,38).has_point(p):a.fullscreen()
	else:return false
	a.audio.play("move")
	return true

static func _photo(ui,key:String)->Texture2D:
	var path:="airspace/"+key
	if not ui.images.has(path):ui.images[path]=load("res://assets/ui/"+path+".webp")
	return ui.images[path]

static func _ramp(ui,key:String,offsets:Array,colors:Array,start:Vector2,finish:Vector2,radial:=false)->Texture2D:
	if ui.images.has(key):return ui.images[key]
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array(offsets)
	gradient.colors=PackedColorArray(colors)
	var tex:=GradientTexture2D.new()
	tex.width=256 if radial else 96
	tex.height=256
	tex.gradient=gradient
	tex.fill_from=start
	tex.fill_to=finish
	if radial:tex.fill=GradientTexture2D.FILL_RADIAL
	ui.images[key]=tex
	return tex

static func _scene(ui,a,mode:String):
	var i:int=a.choice
	var key:String=("moon-" if a.night else "")+("bells" if mode=="bells" else "skim-"+str(i) if mode=="skim" else a.RANGE[i])
	var state:Dictionary=ui.get_meta("af_scene",{})
	if not state or a.page_time<state.time:
		state={key=key,old=key,at=-1.,time=a.page_time}
		ui.set_meta("af_scene",state)
	if state.key!=key:
		state.old=state.key
		state.key=key
		state.at=a.page_time
	state.time=a.page_time
	var f:=1.-pow(1.-clampf((a.page_time-state.at)/.235,0.,1.),3)
	ui.draw_rect(FRAME,Color("031022"))
	for layer in ([state.old,key] if f<1 else [key]):
		var rect:=FRAME
		if "skim" in layer and not "skim-5" in layer:rect.position.y=-86.4
		ui.draw_texture_rect(_photo(ui,layer),rect,false,Color(1,1,1,f if layer==key else 1.))
	ui.draw_texture_rect(_ramp(ui,"af_left",[0.,1.],[Color("04132d44"),Color("03182f00")],Vector2.ZERO,Vector2(.66,.13)),FRAME,false)
	ui.draw_texture_rect(_ramp(ui,"af_halo",[0.,.61,.99],[Color("05142cb8"),Color("06132940"),Color("05142c00")],Vector2(.06,.6),Vector2(.62,.6),true),FRAME,false)
	ui.draw_texture_rect(_ramp(ui,"af_edge",[0.,.13,.31,.55,.72,1.],[Color("031022"),Color("031022e0"),Color("07193370"),Color("0a1a2d00"),Color("03122d00"),Color("061326ce")],Vector2.DOWN,Vector2.ZERO),FRAME,false)
	if mode=="skim":
		ui.draw_texture_rect(_ramp(ui,"af_low",[0.,.57],[Color("03102200"),Color("031022")],Vector2.ZERO,Vector2.DOWN),Rect2(0,518,1280,202),false,Color(1,1,1,f))

static func _font(ui,gap:int)->FontVariation:
	var key:="af_font"+str(gap)
	if not ui.has_meta(key):
		var f:=FontVariation.new()
		f.base_font=ui.BASE
		f.variation_opentype={0x77676874:720}
		f.spacing_glyph=gap
		ui.set_meta(key,f)
	return ui.get_meta(key)

static func _label(ui,x,y,text,px:int,gap:int,col:=WHITE):
	var font:=_font(ui,gap)
	ui.draw_string(font,Vector2(x+1,y+2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("03162a51"))
	ui.draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

static func _key(ui,x,y,w,word:String,fill:=Color("47759930"),ink:=WHITE):
	var rect:=Rect2(x,y,w,22)
	ui.draw_rect(rect,fill)
	ui.draw_rect(rect,Color("bce6f58c"),false,1.)
	ui.txt(x+w*.5,y+15.5,word,12,ink,true,1)

static func _head(ui,a,accent:Color):
	ui.box(72,34,33,2,accent)
	_label(ui,115,39,"FREE FLIGHT",12,2,Color("dbf6ff"))
	_label(ui,72,72,"选择试飞空域",27,3)
	var pilot:String=a.PARTNERS[a.pilot]
	var plane:String=a.PLANES[a.plane]
	var cross:float=1083.-pilot.length()*16.-17.
	var start:float=cross-17.-ui.heavy.get_string_size(plane,0,-1,16).x
	ui.emblem(start-82.,51,70.)
	ui.txt(start,57,plane,16,WHITE,true)
	ui.txt(cross,57,"×",16,accent,true,1)
	_label(ui,cross+16,57,pilot,15,1)
	ui.box(1109,30,1,43,Color("bfdcfa66"))
	ui.draw_colored_polygon([Vector2(1153,53),Vector2(1159,47),Vector2(1159,51),Vector2(1167,51),Vector2(1167,55),Vector2(1159,55),Vector2(1159,59)],WHITE)
	_label(ui,1176,59,"返回",14,1)
	ui.draw_rect(LIGHT,Color("04132acd"))
	ui.draw_rect(LIGHT,Color("aecce85e"),false,1.)
	ui.box(146 if a.night else 75,96,71,34,Color("c4deff") if a.night else Color("ffefd0"))
	var day:=DIM if a.night else INK
	var night:=INK if a.night else DIM
	var sun:=Vector2(93,113)
	ui.draw_circle(sun,3.5,day)
	for i in 8:
		var ray:=Vector2.from_angle(PI*i*.25)
		ui.bar(sun+ray*5.,sun+ray*7.5,day,1.4)
	ui.draw_circle(Vector2(164,113),7.,night)
	ui.draw_circle(Vector2(167,110),5.8,Color("c4deff") if a.night else Color("102039"))
	ui.txt(108,118,"原景",14,day,true)
	ui.txt(179,118,"月夜",14,night,true)
	_key(ui,222,102,27,"RS" if a.pad else "L")

static func _wave(ui,x,y,c:Color):
	var p:=Vector2(x,y)
	ui.draw_polyline([p+Vector2(-5,-6),p+Vector2(0,-4),p+Vector2(5,-6)],c,1.45,true)
	for row in [0,5]:
		var points:=PackedVector2Array()
		for i in 17:points.append(p+Vector2(i-8,row-sin(i*PI*.25)*1.1))
		ui.draw_polyline(points,c,1.4,true)

static func _bell(ui,p:Vector2,c:Color):
	ui.draw_arc(p-Vector2(0,19),15.,1.05,2.09,17,c,1.4,true)
	ui.draw_arc(p+Vector2(0,2),5.,0,TAU,25,c,1.35,true)
	ui.bar(p+Vector2(-6,3),p+Vector2(6,3),c,1.3)
	ui.bar(p+Vector2(0,3),p+Vector2(0,8),c,1.3)

static func _button(ui,r:Rect2,key:String,bells:bool,active:bool):
	var c:=GOLD if bells else ICE
	var ink:=Color("281613") if bells else Color("021c2c")
	var x:=r.position.x
	ui.draw_rect(r,c if active else Color("281613e8") if bells else Color("021c2ce8"))
	ui.draw_rect(r,Color(c,.75),false,1.)
	_key(ui,x+6,329,23,key,ink if active else c,WHITE if active else ink)
	ui.txt(x+37,345,"穿铃飞行" if bells else "贴水起飞",14,ink if active else WHITE,true)
	ui.box(x+103,332,1,16,Color(c,.5))
	if bells:_bell(ui,Vector2(x+123,340),ink if active else c)
	else:_wave(ui,x+123,340,ink if active else c)
	ui.txt(x+137,345,"938 m" if bells else "6 m",14,ink if active else c,true)

static func _preview(ui,a,mode:String,accent:Color,ink:Color):
	var i:int=a.choice
	var bells:=mode=="bells"
	var low:=mode=="skim"
	ui.draw_colored_polygon([Vector2(78,329),Vector2(143,329),Vector2(137,351),Vector2(72,351)],accent if a.pilot else Color("c81637"))
	ui.txt(107,345,"0%d / 08"%(i+1),13,ink,true,1)
	_label(ui,159,345,TITLES[i],14,3)
	if i>=2:
		var x:int=WATER_X[i]
		_button(ui,Rect2(x,324,174,33),"X",false,false)
		x+=191
		var rect:=Rect2(x,324,119,33)
		ui.draw_rect(rect,Color("06324de8") if low else Color("061a329c"))
		ui.draw_rect(rect,ICE if low else Color("bce6f58c"),false,1.)
		_key(ui,x+8,329,40,"RT" if a.pad else "Shift",ICE if low else Color("47759930"),INK if low else WHITE)
		ui.txt(x+56,345,"按住预览",13,ICE if low else WHITE,true)
		if i==6:_button(ui,BELL,"Y" if a.pad else "C",true,bells)
	_label(ui,72,422,a.SPACES[i],60,4)
	var color:=GOLD if bells else ICE if low else WHITE
	ui.bar(Vector2(354,378),Vector2(344,425),Color(color,.8 if mode else .57),1.)
	_label(ui,371,388,"穿铃海拔" if bells else "贴水海拔" if low else "常规起飞" if i>=2 else "起始高度",12,1,color)
	var number:=str(938 if bells else LOW[i] if low else ALT[i])
	ui.txt(371,420,number,28,color,true)
	ui.txt(375+ui.heavy.get_string_size(number,0,-1,28).x,420,"m",14,WHITE,true)
	var note:String="平飞穿过注连绳，听七枚铜铃沿山谷依次响起。" if bells else WATER[i][int(a.night)] if low else NIGHT[i] if a.night else DAY[i]
	_label(ui,72,460,note,15,1)

static func _cards(ui,a,accent:Color,ink:Color,low:bool):
	var shade:=_ramp(ui,"af_strip",[0.,.4,.72],[Color("021124f2"),Color("03132b73"),Color("03132b00")],Vector2.DOWN,Vector2.ZERO)
	var corner:=_ramp(ui,"af_corner",[0.,1.],[Color("06152c9c"),Color("06152c00")],Vector2.ZERO,Vector2(.41,.41))
	for i in 8:
		var r:=_card(i)
		var on:bool=i==a.choice
		var x:=r.position.x
		var tex:=_photo(ui,("moon-" if a.night else "")+a.RANGE[i])
		var size:=r.size*(tex.get_height()/r.size.y)/(1.08 if on else 1.)
		ui.draw_rect(r,Color("07172b"))
		ui.draw_texture_rect_region(tex,r,Rect2((tex.get_size()-size)*.5,size),Color(1,1,1,1. if on else .76))
		ui.draw_texture_rect(shade,r,false)
		ui.draw_texture_rect(corner,r,false)
		ui.draw_rect(r,Color("e3f9ff4f"),false,1.)
		_label(ui,x+11,519,"0%d"%(i+1),14,0)
		_label(ui,x+12,586,a.SPACES[i],16,1)
		if i>=2:_wave(ui,x+109,580,WHITE if on and low else ICE)
		if on:
			ui.draw_rect(r.grow(2.5),accent,false,2.)
			ui.draw_colored_polygon([Vector2(x+102,497),Vector2(x+131.4,497),Vector2(x+131.4,526),Vector2(x+94,526)],accent)
			var shape:=PackedVector2Array()
			for v in [Vector2(0,-9),Vector2(2,-6),Vector2(2,-2),Vector2(8,3),Vector2(8,5),Vector2(2,2),Vector2(1,6),Vector2(3,8),Vector2(0,7),Vector2(-3,8),Vector2(-1,6),Vector2(-2,2),Vector2(-8,5),Vector2(-8,3),Vector2(-2,-2),Vector2(-2,-6)]:
				shape.append(Vector2(x+115,512)+v.rotated(.7))
			ui.draw_colored_polygon(shape,ink)
	ui.draw_rect(Rect2(933,621,13,9),ICE,false,1.)
	ui.draw_arc(Vector2(939.5,625.5),2.5,0.,TAU,15,ICE,1.,true)
	ui.box(938,619,4,2,ICE)
	_label(ui,957,630,"飞行中可暂停拍照",12,1,Color("c4dcef"))
	ui.box(1075,619,1,12,Color("b8e0ff63"))
	_label(ui,1089,630,"试飞不影响任务存档",12,1,Color("c4dcef"))

static func _footer(ui,a):
	ui.box(0,662,1280,1,Color("a8d9ff42"))
	ui.box(0,663,1280,57,Color("030d1e72"))
	var x:=72.
	for item in ([["✛","选择",28],["A","起飞",24],["B","返回",24],["LB / RB","机体",55],["View","搭档",42]] if a.pad else [["↑ ↓ ← →","选择",62],["Enter","起飞",44],["Esc","返回",34],["Q / E","机体",44],["Tab","搭档",34]]):
		_key(ui,x,680,item[2],item[0])
		x+=item[2]+8.
		ui.txt(x,696,item[1],12,WHITE,true)
		x+=47.
	if a.choice>=2:
		var text:String=("RT" if a.pad else "Shift")+" + "+("A" if a.pad else "Enter")+"  贴水"
		if a.choice==6:text+="      "+("Y + A" if a.pad else "C + Enter")+"  穿铃"
		ui.txt(x+4,696,text,12,ICE,true)
	_label(ui,976,696,"SKY DUET   /   DEMO",11,1,Color("95aec6"))
	ui.draw_colored_polygon([Vector2(1136,689),Vector2(1140,689),Vector2(1144,685),Vector2(1144,698),Vector2(1140,694),Vector2(1136,694)],WHITE)
	if a.volume:
		for radius in [5.,8.]:ui.draw_arc(Vector2(1142,691),radius,-.77,.77,12,WHITE,1.4,true)
	else:
		for s in [-1,1]:ui.bar(Vector2(1147,691-2*s),Vector2(1151,691+2*s),WHITE,1.4)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var p:=Vector2(1190,692)+Vector2(sx,sy)*7.
			ui.draw_polyline([p-Vector2(4*sx,0),p,p-Vector2(0,4*sy)],WHITE,1.5,true)

static func show(ui,a):
	var mode:String=a.airfield_route()
	if not mode and not a.pad:
		var hover_mode:=_source(a,ui.get_meta("af_cursor",Vector2(-1,-1)))
		if hover_mode:mode="skim" if hover_mode=="peek" else hover_mode
	if (mode=="skim" and a.choice<2) or (mode=="bells" and a.choice!=6):mode=""
	var accent:=Color("ffcd63") if a.pilot else Color("ff465e")
	var ink:=Color("151f2e") if a.pilot else WHITE
	ui.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*SCALE)
	_scene(ui,a,mode)
	_head(ui,a,accent)
	_preview(ui,a,mode,accent,ink)
	_cards(ui,a,accent,ink,mode=="skim")
	_footer(ui,a)
	ui.draw_set_transform(Vector2.ZERO)
