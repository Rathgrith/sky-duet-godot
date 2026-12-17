extends RefCounted

const PANEL=Color("06172dec")
const DARK=Color("082039")
const MILK=Color("f1f8ff")
const GOLD=Color("ffda89")
const AIR=Color("76e6ff")
const GRAY=Color("adcbdf")
const GREEN=Color("72fde2")
const CORAL=Color("ff9778")
const METRICS=[[378,138,5100],[350,129,5940],[436,109,5500],[365,157,4720]]
const CHIPS=[["eeece2","cb122f","2a3349","f3c56b"],["192139","9a173d","ff8b9f","ffe1c5"],["96a7b6","546276","334258","ced4da"],["16172e","7657b8","fca62b","fff2c7"],["e9f7fa","234484","38d5df","f6cb72"],["fff7dd","e73815","1e2d44","ffbe56"],["202350","43458f","ef895b","ffe6bf"],["c6f4fa","19c6cb","064865","83eacc"],["13121e","bf1330","ffc05c","35273e"]]

func hit(h,x,y,w,k,cmd):
	h.hits.append([Rect2(x,y,w,k),cmd])

func button(ui,h,x,y,w,label,cmd,lit=false):
	ui.box(x,y,w,47,MILK if lit else PANEL)
	ui.box(x,y,3,47,GOLD if lit else Color("859fba91"))
	ui.txt(x+w*.5,y+31,label,18,DARK if lit else MILK,lit,1)
	hit(h,x,y,w,47,cmd)

func draw(ui,h):
	if h.mode=="seat":seat(ui,h)
	if not h.hidden:
		match h.mode:
			"crew":crew(ui,h)
			"show":showroom(ui,h)
			"paint":paint(ui,h)
			"pair":portrait(ui,h)
			"seat":seats(ui,h)
	if h.notice>0 and not h.hidden:
		ui.box(360,119,880,49,PANEL)
		ui.center(152,h.toast,18,GREEN,true)
	if h.pending or h.capturing:
		ui.box(592,732,416,46,PANEL)
		ui.center(762,"正在保存照片",18,GOLD,true)

func header(ui,h,cn,en):
	ui.box(0,0,1600,92,PANEL)
	ui.box(65,28,5,38,GOLD)
	ui.txt(86,59,cn,31,MILK,true)
	ui.txt(352,56,en,15,AIR,true)
	button(ui,h,1375,24,165,("B" if h.host.pad else "Esc")+"    返回","back")

func light_button(ui,h,x):
	var caption="月夜" if h.moon else "原景"
	button(ui,h,x,24,133,("LB" if h.host.pad else "L")+"   "+caption,"weather",h.moon)

func crew(ui,h):
	var pad=h.host.pad
	header(ui,h,"搭档编队","FORMATION    /    BAY  07")
	button(ui,h,690,24,164,("View" if pad else "H")+"   整机展示","show")
	button(ui,h,866,24,164,("X" if pad else "C")+"   涂装工坊","paint")
	button(ui,h,1042,24,164,("RS" if pad else "N")+"   座舱预览","seat")
	light_button(ui,h,1218)
	ui.box(43,124,326,673,Color("06172dda"))
	ui.accent(68,163,"01   /   机型选择")
	for i in 8:
		var y=184+i*65+int(i>=4)*52+int(i>=6)*13
		var active=h.card==i
		var applied=i==h.host.plane or i==h.host.pilot+4
		var ink=DARK if active else MILK
		var label=""
		var info=""
		var tag=""
		if i<4:
			label=h.NAMES[i]
			info=["制空","支援","截击","敏捷"][i]
			tag="0"+str(i+1)
		elif i<6:
			label=h.PILOTS[i-4]
			info=["追踪","贯穿"][i-4]
			tag="R" if i==4 else "M"
		elif i==6:
			label="任务难度"
			info=["巡游","标准","极限"][h.host.difficulty]
			tag="±"
		else:
			label="进入简报"
			tag="▶"
		ui.box(58,y,296,56,MILK if active else Color("173857de"))
		if active:ui.box(49,y,4,56,GOLD)
		ui.txt(74,y+35,tag,16,DARK if active else GRAY,true)
		ui.txt(114,y+36,label,21,ink,true)
		ui.txt(321,y+35,info,17,DARK if active else GRAY,false,2)
		if applied:ui.draw_circle(Vector2(339,y+28),4.5,Color("158378") if active else GREEN)
		hit(h,58,y,296,56,"card/"+str(i))
	ui.accent(68,478,"02   /   飞行搭档")
	var x=405
	ui.box(x,642,686,150,Color("06172de0"))
	ui.box(x,642,4,150,AIR)
	ui.txt(x+24,677,h.NAMES[h.plane]+"   /   "+h.LABELS[h.plane],23,MILK,true)
	ui.txt(x+659,676,("Y" if pad else "G")+"    SP    "+h.host.sp_name(h.plane)+"    ›",18,GOLD,true,2)
	hit(h,x+441,647,226,46,"sp")
	for i in 3:
		var left=x+24+218*i
		var n=METRICS[h.plane][i]
		var old=METRICS[h.host.plane][i]
		var ink=MILK if n==old else GREEN if n>old else CORAL
		ui.txt(left,719,["速度","机动","索敌"][i],16,GRAY)
		ui.txt(left+184,719,["%d m/s"%n,"%.2f"%(n*.01),"%d m"%n][i],18,ink,true,2)
		ui.box(left,739,184,4,Color("506476"))
		var ratio=184./[465.,179.,6600.][i]
		ui.box(left,739,ratio*n,4,ink)
		if n!=old:ui.box(left+ratio*old,735,2,12,GOLD)
		ui.txt(left,770,["AIR SPEED","MOBILITY","RADAR"][i],13,GRAY,true)
	ui.box(1138,674,403,117,PANEL)
	ui.txt(1160,714,h.PILOTS[h.pilot],26,MILK,true)
	ui.txt(1160,751,"REIMU    /    博丽灵札" if h.pilot==0 else "MARISA    /    星屑连射",17,AIR,true)
	ui.txt(1518,714,h.label(h.finish),18,GOLD,true,2)
	ui.footer("十字键  预览     A  确认编队     右摇杆  环绕     LT / RT  缩放     Menu  试飞" if pad else "方向键  预览     Enter  确认编队     拖动  环绕     滚轮  缩放     F  试飞     双击  整机展示")

func showroom(ui,h):
	var pad=h.host.pad
	header(ui,h,"整机展示","AIRFRAME    /    BAY  07")
	button(ui,h,686,24,63,"◀","left")
	ui.txt(907,56,h.NAMES[h.plane]+"    "+h.LABELS[h.plane],21,MILK,true,1)
	button(ui,h,1062,24,63,"▶","right")
	light_button(ui,h,1218)
	for i in 4:button(ui,h,61+i*139,746,129,str(i+1)+"   "+h.SHOTS[i],"lens/"+str(i),i==h.lens and not h.spin)
	button(ui,h,634,746,172,("A" if pad else "空格")+("   停止" if h.spin else "   自动环绕"),"spin",h.spin)
	button(ui,h,819,746,165,("X" if pad else "Tab")+"   隐藏","hide")
	button(ui,h,996,746,173,("Y" if pad else "S")+"   保存照片","save")
	button(ui,h,1347,746,194,("RS" if pad else "N")+"   坐入座舱","seat")
	ui.footer("左右  换机     上下  切换视角     左摇杆  环绕     右摇杆  缩放" if pad else "左右  换机     上下  切换视角     拖动  环绕     滚轮或加减键  缩放     R  复位")

func paint(ui,h):
	var pad=h.host.pad
	header(ui,h,"涂装工坊","LIVERY    /    "+h.NAMES[h.plane])
	button(ui,h,668,24,215,("Y" if pad else "Tab")+"   "+h.PILOTS[h.pilot],"other")
	button(ui,h,898,24,145,("View" if pad else "L")+"   "+h.LIGHTS[h.lights],"weather")
	button(ui,h,1057,24,145,("X" if pad else "空格")+("   预览" if h.compare else "   原厂"),"compare",h.compare)
	button(ui,h,1218,24,144,("RS" if pad else "P")+"   保存","save")
	for i in 5:
		button(ui,h,50,159+56*i,143,str(i+1)+"    "+h.CAMERAS[i],"lens/"+str(i),i==h.lens and not h.spin)
	for i in 4:
		button(ui,h,1371,159+56*i,174,h.NAMES[i],"plane/"+str(i),h.plane==i)
	var worn:int=h.worn()
	var lock:bool=not h.unlocked(h.finish)
	if h.finish>=3 and not h.compare:
		var slot:int=h.finish-3
		var style:Color=h.host.rivals.COLORS[slot]
		ui.box(50,648,1500,45,PANEL)
		ui.box(50,648,4,45,style)
		ui.txt(70,678,h.host.rivals.IDS[slot],18,style,true)
		if lock:
			ui.txt(221,678,h.RIVAL_HINTS[slot],18,MILK,true)
			ui.txt(1526,678,("View + Y" if pad else "2")+"   接受挑战，亲自击落"+h.label(h.finish)+"后解锁",17,style,true,2)
		else:ui.txt(1526,678,"已取得    /    全机型可用",17,style,true,2)
	for i in h.Aircraft.SWATCHES:
		var x=50+i*185
		var n:int=2 if i==2 else 2+i if i>2 else h.pilot*3+i
		var chosen=h.finish==i and not h.compare
		ui.box(x,705,175,80,MILK if chosen else PANEL)
		ui.txt(x+13,740,h.label(i),20,DARK if chosen else MILK,true)
		if worn==i:ui.txt(x+162,740,"装备中",16,Color("116351") if chosen else GREEN,true,2)
		elif not h.unlocked(i):ui.txt(x+162,740,"未取得",15,Color("4b617a") if chosen else GRAY,false,2)
		for k in 4:ui.box(x+13+k*37,757,37,10,Color(CHIPS[n][k]))
		hit(h,x,705,175,80,"swatch/"+str(i))
	var action:="返回预览" if h.compare else "取得条件" if lock else "装备涂装"
	button(ui,h,1345,720,205,("A" if pad else "Enter")+"   "+action,"accept",not lock or h.compare)
	ui.footer("左右  涂装     上下  换机     LB / RB  镜头     LS  环绕     LT / RT  缩放" if pad else "左右  涂装     上下  换机     Q / E  镜头     R  环绕     滚轮  缩放     H  隐藏界面")

func portrait(ui,h):
	var pad=h.host.pad
	header(ui,h,"单人特写" if h.solo else "双人合影","PORTRAITS    /    "+("TWIN FALLS" if h.twin_falls else "CLOUD SEA"))
	button(ui,h,685,24,183,("RB" if pad else "C")+("   双人合影" if h.solo else "   单人特写"),"solo")
	button(ui,h,882,24,147,("Y" if pad else "空格")+"   隐藏","hide")
	button(ui,h,1042,24,164,"X   保存壁纸","save")
	light_button(ui,h,1218)
	ui.box(54,733,345,59,PANEL)
	ui.txt(75,771,"领飞   /   "+h.PILOTS[h.pilot],20,MILK,true)
	ui.txt(376,770,h.NAMES[h.plane],16,GOLD,true,2)
	button(ui,h,1203,741,159,"云海","cloud",not h.twin_falls)
	button(ui,h,1375,741,159,"双瀑","falls",h.twin_falls)
	ui.footer("左右  更换领飞     上下  切换场景     右摇杆  环绕     LT / RT  缩放" if pad else "左右  更换领飞     上下  切换场景     拖动  环绕     滚轮  缩放     R  复位")

func seat(ui,h):
	var start=clampf((h.elapsed-h.entered)*.87,0.,1.)
	var ink=Color("69ffbd")
	var x=-h.pan.x*546.
	var y=-h.pan.y*441.
	ui.draw_set_transform(Vector2(x,y))
	ui.draw_arc(Vector2(800,654),725.,PI+.036,TAU-.036,97,Color("12202e"),48,true)
	ui.draw_arc(Vector2(800,654),701.,PI+.036,TAU-.036,97,Color("678097"),4,true)
	var contour=PackedVector2Array([Vector2(-342,1010),Vector2(-342,785),Vector2(405,628),Vector2(620,567),Vector2(980,567),Vector2(1195,628),Vector2(1942,785),Vector2(1942,1010)])
	ui.draw_colored_polygon(contour,Color("0e1822"))
	ui.draw_polyline(contour,Color("526473"),10,true)
	ui.box(594,552,412,30,Color("223345"))
	ui.box(613,292,374,269,Color("41cecb1a"))
	for k in 2:
		var cx=474+652*k
		ui.box(cx-119,679,238,206,Color("26374a"))
		ui.box(cx-101,693,202,185,Color("071c26"))
		for i in 4:ui.draw_arc(Vector2(cx,785),19*(i+1),0,TAU*start,58,Color("235462"),1.4,true)
		ui.bar(Vector2(cx,785),Vector2(cx+67*cos(h.elapsed*2),785+67*sin(h.elapsed*2)),ink,1.5)
		ui.txt(cx-77,723,"NAV  /  07" if k==0 else "SYSTEM",16,ink,true)
	for j in 3:
		var cx=688+112*j
		ui.draw_circle(Vector2(cx,708),52.,Color("263846"))
		ui.draw_circle(Vector2(cx,708),46.,Color("0a1118"))
		ui.draw_arc(Vector2(cx,708),37.,PI*.75,PI*(.75+1.46*start),34,ink,3,true)
		ui.txt(cx,714,str(int([187,2350,98][j]*start)) if h.flying else ["0","0","98"][j],18,MILK,true,1)
	if start>.2:
		ui.center(328,h.NAMES[h.plane]+"   /   "+("AIR" if h.flying else "PARK"),17,ink,true)
		ui.center(428,"−   ◇   −",27,ink,true)
		ui.center(520,"CHECK   "+str(int(100*start))+" %" if start<1 else "READY",19,ink,true)
	ui.draw_set_transform(Vector2.ZERO)

func seats(ui,h):
	var pad=h.host.pad
	header(ui,h,"座舱预览","COCKPIT    /    "+h.NAMES[h.plane])
	button(ui,h,705,24,176,("RB" if pad else "E")+("   停机" if h.flying else "   空中"),"altitude")
	button(ui,h,896,24,152,("Menu" if pad else "F")+"   试飞","fly")
	button(ui,h,1060,24,142,("A" if pad else "Enter")+"   应用","accept")
	light_button(ui,h,1218)
	ui.footer("右摇杆  转头     左右  切换机型     X  隐藏界面" if pad else "U / O  侧看     I / K  俯仰     左右  切换机型     Tab  隐藏界面")
