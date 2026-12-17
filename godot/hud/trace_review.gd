extends RefCounted
const Frame=preload("res://hud/wing_review.gd")
const Track=preload("res://hud/trace_track.gd")
const PLOT:=Track.PLOT
const VIEW:=Track.VIEW
const WHITE:=Frame.WHITE
const ICE:=Frame.ICE
const RIM:=Frame.RIM
const SOFT:=Frame.SOFT
const UNITS:=["m","km/h","°","°","°/s","m/s"]
const STILL:=Rect2(931,200,100,33)
const WIDE:=Rect2(1040,200,100,33)
const BALL:=Vector2(1355,318)
const INK:=Color("04111d")
static var _track:=Track.new()
static var _board:GradientTexture2D
static var _sky:Gradient
static var _glass:GradientTexture2D

static func _metric(i:int)->Rect2:
	return Rect2(1200+(i%2)*166,469+(i>>1)*73,146,71)

static func click(b,p:Vector2)->bool:
	if b.follow==1 and (STILL.has_point(p) or WIDE.has_point(p)):
		b._handle(KEY_X if STILL.has_point(p) else KEY_H)
		return true
	for i in 6:
		if _metric(i).has_point(p):
			b.chart=i
			return true
	for i in Frame.ACTIONS.size():
		var cmd=Frame.ACTIONS[i]
		if not cmd[0].has_point(p):continue
		if i==2 and b.game.mission==2:return false
		b._handle(KEY_TAB if i==9 else cmd[1])
		return true
	return false

static func _setup(ui):
	Frame._init_draw(ui)
	if _board:return
	_board=GradientTexture2D.new()
	_board.width=384
	_board.height=200
	_board.fill=GradientTexture2D.FILL_RADIAL
	_board.fill_from=Vector2(.5,.5)
	_board.fill_to=Vector2(1.,1.)
	_board.gradient=Gradient.new()
	_board.gradient.offsets=PackedFloat32Array([0.,.68,1.])
	_board.gradient.colors=PackedColorArray([Color("113854"),Color("081d34"),Color("071629")])
	_glass=GradientTexture2D.new()
	_glass.width=360
	_glass.height=360
	_glass.fill=GradientTexture2D.FILL_RADIAL
	_glass.fill_from=Vector2(.5,.5)
	_glass.fill_to=Vector2(1.,.5)
	_glass.gradient=Gradient.new()
	_glass.gradient.offsets=PackedFloat32Array([0.,.38,.62,.84,.99,1.])
	_glass.gradient.colors=PackedColorArray([Color("02122000"),Color("02122000"),Color("0316280d"),Color("020f2136"),Color("000a19a8"),Color("000a1900")])
	_sky=Gradient.new()
	_sky.offsets=PackedFloat32Array([0.,.22,.405,.4999,.5001,.61,.83,1.])
	_sky.colors=PackedColorArray([Color("0b365e"),Color("104573"),Color("187fa5"),Color("50b5ca"),Color("c69659"),Color("9b6b3e"),Color("67432e"),Color("4c322a")])

static func _title(ui,b,k):
	var g=b.game
	var title:String
	if g.mission==2:title="%02d　自由试飞 · %s"%[b.host.airspace+1,b.host.SPACES[b.host.airspace]]
	elif g.mission==1:title="02　山脊突袭"
	elif g.training_active():title="DRILL　"+g.drill.task()
	else:
		var i:=clampi(k.section,0,g.OBJECTIVE.size()-1)
		title=("DRILL" if b.host.practice else Frame.SECTIONS[i])+"　"+g.OBJECTIVE[i]
	ui.txt(86,160,title,20,WHITE,true)
	if b.follow!=1:
		ui.box(743,150,21,3.5,Track.JET)
		ui.txt(772,159,"战机",17,SOFT,true)
		ui.box(833,150,21,3.5,Track.SPELL)
		ui.txt(862,159,"魔理沙" if b.host.pilot else "灵梦",17,SOFT,true)
	for i in [3,4,5,6]:
		var box=Frame.ACTIONS[i][0]
		Frame._button(ui,b,box)
		var near:=("前侧跟拍" if b.detail else "后侧跟拍") if b.follow==1 else ("查看全程" if b.detail else "查看近景")
		if i<5:ui.txt(box.get_center().x,159,near if i==3 else "复位",16,WHITE,true,1)
		else:Frame._chevron(ui,box.get_center().x,680,-1 if i==5 else 1,WHITE)
	var event:=[]
	for mark in b.events:
		if mark[0]<=b.cursor+.0001 and (not event or mark[0]>=event[0]):event=mark
	if event:
		var color:=Track.tint(event) if event[2] or "脱离" in event[1] or "归机" in event[1] else WHITE
		ui.txt(470,685,"事件",15,SOFT,true)
		Frame._number(ui,518,686,Frame._stamp(event[0]),17,ICE)
		var size:=clampi(floori(17.*165./maxf(1.,ui.heavy.get_string_size(event[1],0,-1,17).x)),12,17)
		ui.draw_string(ui.heavy,Vector2(587,686),event[1],HORIZONTAL_ALIGNMENT_LEFT,170,size,color)

static func _pose(ui,angle:=0.,offset:=Vector2.ZERO):
	ui.draw_set_transform(BALL+offset*1.19,angle,Vector2.ONE*1.19)

static func _tag(ui,start:float,finish:float,half:float,col:Color):
	var arrow:=[Vector2(-half,start),Vector2(half,start),Vector2(0,finish)]
	ui.draw_polyline(arrow+[arrow[0]],INK,2.,true)
	ui.draw_colored_polygon(arrow,col)

static func _dial(ui,k):
	var bank:float=-deg_to_rad(k.stats[2])
	var pitch:float=k.stats[3]
	var col:=Color("ffc6d5") if k.human else Color("84efff")
	var o:=Vector2.ZERO
	_pose(ui)
	ui.draw_circle(o,119.,Color("557994"),true,-1.,true)
	ui.draw_circle(o,117.3,INK,true,-1.,true)
	ui.draw_circle(o,115.45,Color("10273a"),true,-1.,true)
	for i in range(-175,181,5):
		var angle:=absi(i)
		var major:=i%30==0
		var mid:=i%10==0 or i%45==0
		if angle>90 and not mid:continue
		var a:=deg_to_rad(i)
		_pose(ui,a)
		if i==0:
			_tag(ui,-110,-96,5.2,WHITE)
			continue
		var color:=Color(WHITE if major else Color("c0dce9") if mid else Color("7798ad"),.63 if angle>90 else 1.)
		ui.bar(Vector2(0,-95.6),Vector2(0,-100.4 if angle==90 else -102.7 if major else -101. if mid else -98.9),color,1.8 if major else 1.2 if mid else .85)
		if major:
			_pose(ui,0. if angle==90 else a+PI if angle>90 else a,Vector2.UP.rotated(a)*108.8)
			Frame._number(ui,0,4,str(angle),11,color,1)
	_pose(ui)
	ui.draw_circle(o,95.,Color("020e1b"),true,-1.,true)
	ui.draw_arc(o,94.7,0.,TAU,120,Color("819eb35c"),.8,true)
	if absf(bank)>.008:ui.draw_arc(o,93.5,-PI*.5+minf(0.,bank),-PI*.5+maxf(bank,0.),64,col,1.35,true)
	_pose(ui,bank)
	var horizon:=2.79*pitch
	# Horizontal strips clip the moving ramp to the circular aperture, even
	# beyond the pitch limits where the horizon is entirely off the ball.
	for i in range(-92,92):
		var dy:=i+.5-horizon
		var width:=sqrt(92.*92.-(i+.5)**2)
		var tone:=_sky.sample(clampf(.5+dy/270.,0.,1.))
		if absf(dy)<1.12:tone=WHITE
		elif absf(dy)<2.:tone=tone.darkened(.42)
		ui.box(-width,i,width*2.,1.07,tone)
	var center:=roundi(pitch/5.)
	for i in range(center-5,center+6):
		if i==0 or absi(i)>18:continue
		var y:=2.79*(pitch-i*5.)
		var visibility:=clampf((78.-absf(y))/12.,0.,1.)
		if visibility<=0.:continue
		_pose(ui,bank)
		if i%2:
			ui.bar(Vector2(-9,y),Vector2(9,y),Color(WHITE,.86*visibility),1.)
			continue
		for side in [-1.,1.]:
			var p:=Vector2(39.5*side,y).rotated(bank)
			_pose(ui,bank)
			var c:=Color(WHITE,visibility)
			if i<0:ui.bar(Vector2(4.*side,y),Vector2(11.*side,y),c,1.6)
			ui.draw_polyline([Vector2((14. if i<0 else 4.)*side,y),Vector2(22.*side,y),Vector2(22.*side,y+signi(i)*4.)],c,1.58,true)
			var alpha:=clampf((absf(p.y)-8.)/7.,0.,1.)*clampf((72.-absf(y))/10.,0.,1.)
			if alpha>0.:
				_pose(ui,bank+PI if cos(bank)<0. else bank,p)
				Frame._number(ui,0,5,str(i*5),14,Color(WHITE,alpha),1)
	_pose(ui)
	ui.draw_texture_rect(_glass,Rect2(-92,-92,184,184),false)
	ui.draw_arc(o,92.,0.,TAU,110,Color("bddcf655"),.8,true)
	_pose(ui,bank)
	_tag(ui,-79.6,-91.3,6.1,col)
	_pose(ui)
	for side in [-1.,1.]:
		var wing:=[Vector2(64*side,-2.7),Vector2(19*side,-2.7),Vector2(19*side,8.3),Vector2(24*side,8.3),Vector2(24*side,2.7),Vector2(64*side,2.7)]
		ui.draw_polyline(wing+[wing[0]],INK,3.7,true)
		ui.draw_colored_polygon(wing,Color("ffca3b"))
		ui.bar(wing[0],wing[1],Color("fff6c7"),.95)
	ui.draw_circle(o,6.,INK,true,-1.,true)
	ui.draw_circle(o,4.1,Color("ffe273"),true,-1.,true)
	ui.draw_set_transform(Vector2.ZERO)

static func _format(i:int,x:float)->String:
	if i<2:return str(roundi(x))
	if i in [2,4]:
		if absf(x)<(.5 if i==2 else .05):return "0"
		return ("右 " if x>0. else "左 ")+("%.0f" if i==2 else "%.1f")%absf(x)
	return "0.0" if absf(x)<.05 else "%+.1f"%x

static func _instruments(ui,b,k):
	var side:=Rect2(1175,119,361,590)
	Frame._wash(ui,side,"112b43ba","07192b",Vector2(.48,1.))
	ui.draw_rect(side,RIM,false,1.4)
	ui.txt(1200,160,b.host.PARTNERS[b.host.pilot] if k.human else b.host.PLANES[b.host.plane],24,Track.SPELL if k.human else Track.JET,true)
	ui.txt(1510,157,"角色模式" if k.human else "HIGH G" if k.high>.45 else "战机模式",16,SOFT,true,2)
	_dial(ui,k)
	for i in 6:
		var box:=_metric(i)
		var p:=box.position
		var active:bool=b.chart==i or (not b.host.pad and box.has_point(ui.get_local_mouse_position()))
		ui.box(p.x,p.y,box.size.x,1.1,RIM)
		ui.txt(p.x,p.y+26,b.CHARTS[i],16,ICE if active else SOFT,true)
		if b.chart==i:ui.box(p.x,p.y+31,16.*b.CHARTS[i].length(),1.6,ICE)
		var msg:=_format(i,k.stats[i])
		var w:float=Frame._digits.get_string_size(msg,0,-1,26).x
		Frame._number(ui,p.x,p.y+58,msg,26,WHITE)
		ui.txt(p.x+w+7,p.y+58,UNITS[i],14,Color("99b6cf"))

static func _time(t:float,film:bool):
	if not film:return Frame._stamp(t)
	var n:=roundi(t*100.)
	return "%02d:%02d.%02d"%[n/6000,n/100%60,n%100]

static func _bar(ui,b,k):
	var film:bool=b.follow==1
	var band:=Rect2(64,724,1472,91)
	ui.draw_rect(band,Color("0a2139"))
	ui.draw_rect(band,RIM,false,1.4)
	Frame._button(ui,b,Frame.ACTIONS[7][0],ICE,ICE)
	if b.running:
		for x in [100,109]:ui.box(x,761,5,16,Color("021323"))
	else:ui.draw_colored_polygon([Vector2(102,761),Vector2(115,769),Vector2(102,777)],Color("021323"))
	Frame._button(ui,b,Frame.ACTIONS[8][0],Color("122d49"))
	Frame._number(ui,177,776,str(b.RATES[b.rate]).trim_suffix(".0")+"×",20,WHITE,1)
	Frame._number(ui,233,780,_time(b.cursor,film),27 if film else 28)
	ui.txt(341,776,"/",19,Color("7195b0"))
	Frame._number(ui,361,777,_time(b.history.back().t,film),18,SOFT)
	ui.box(444,759,1.5,21,RIM)
	var hot:bool=not b.host.pad and Frame.ACTIONS[9][0].has_point(ui.get_local_mouse_position())
	ui.txt(480,776,b.CHARTS[b.chart],16,ICE if hot else SOFT,true,1)
	ui.draw_polyline([Vector2(511,768),Vector2(516,773),Vector2(521,768)],SOFT,1.5,true)
	_track.chart(ui,b,k)

static func show(ui,b,film:Texture2D=null):
	_setup(ui)
	var k:=Track.at(b,b.cursor)
	if b.hidden:
		if film:ui.draw_texture_rect(film,Rect2(0,0,1600,900),false)
		else:
			ui.draw_texture_rect(_board,Rect2(0,0,1600,900),false)
			_track.show(ui,b,k,true)
		return
	Frame._header(ui,b,false)
	var board:=Rect2(64,119,1091,590)
	ui.draw_texture_rect(_board,board,false)
	ui.draw_rect(board,RIM,false,1.4)
	ui.box(65,120,1089,68,Color("0513237a"))
	ui.box(65,187,1089,1,RIM)
	if film:
		ui.draw_texture_rect(film,VIEW,false)
		for rect in [STILL,WIDE]:
			Frame._button(ui,b,rect,Color("071628cc"))
			var key:=("R3" if b.host.pad else "X") if rect==STILL else ("LT" if b.host.pad else "H")
			ui.txt(rect.get_center().x,rect.position.y+23,key+("  保存" if rect==STILL else "  全屏"),16,ICE,true,1)
	else:_track.show(ui,b,k,false)
	_title(ui,b,k)
	_instruments(ui,b,k)
	_bar(ui,b,k)
	Frame._footer(ui,b,false)
