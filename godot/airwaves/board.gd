extends RefCounted
const TRACK=Rect2(104,633,541,71)
const WHITE=Color("f2f8ff")
const GRAY=Color("b1c8df")
const RULE=Color("c2e3ff36")
const DARK=Color("04162c")
const ROWS=6
var first=0
var thumb=Rect2()
var mouse=Vector2(-1,-1)
var areas={}
var flash=1.
var shade=GradientTexture2D.new()
var night=GradientTexture2D.new()
var selected=GradientTexture2D.new()
var ink=WHITE

func _init():
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.,.24,.48,1.])
	shade.gradient.colors=PackedColorArray([Color("06152855"),Color("06152800"),Color("030d1e00"),Color("030d1edd")])
	shade.fill_to=Vector2(0,1)
	shade.height=256
	night.gradient=Gradient.new()
	night.fill=GradientTexture2D.FILL_RADIAL
	night.fill_from=Vector2(.19,.10)
	night.fill_to=Vector2(.96,.57)
	night.width=512
	night.height=288
	selected.gradient=Gradient.new()
	selected.fill_to=Vector2(1,.16)

func reset():
	areas.clear()
	first=0
	mouse=Vector2(-1,-1)

func hit():
	for k in areas:
		if areas[k].has_point(mouse): return k
	return ""

func scroll(w,step):
	first=clampi(first+step,0,maxi(0,w.ordered.size()-ROWS))

func slide(w,y):
	first=roundi(clampf((y-194.)/(600.-thumb.size.y),0.,1.)*(w.ordered.size()-ROWS))

func reveal(w):
	var i=w.ordered.find(w.chosen)
	first=clampi(first,i-ROWS+1,i) if i>=0 else 0
	scroll(w,0)

func area(h,k,r):
	areas[k]=r
	if r.has_point(mouse) and k!="scrub":
		h.draw_rect(r,Color("86ccff15"))
		return true
	return false

func wave_icon(h,x,y,c,scale=1.):
	for j in 6:
		var size=[6,14,24,18,10,4][j]*scale
		h.box(x+(j-2.5)*5*scale-1,y-size*.5,2.5*scale,size,c)

func cap(h,x,y,label,width=27,c=GRAY):
	var r=Rect2(x,y-13,width,26)
	h.draw_rect(r,Color("9fd5ff14"))
	h.draw_rect(r,Color(c,.34),false,1.)
	h.txt(x+width*.5,y+6,label,15,c,true,1)

func stamp(t):
	return "%02d:%02d"%[floori(t/60.),floori(t)%60]

func tri(h,x,y,col,s=1.):
	h.draw_colored_polygon(PackedVector2Array([Vector2(x-6*s,y-9*s),Vector2(x+8*s,y),Vector2(x-6*s,y+9*s)]),col)

func paint(h,a,w):
	areas.clear()
	ink=w.chosen.get("ink",Color("90eaf8"))
	var tint=Color(w.chosen.info.dark) if w.chosen else Color("163c51")
	var dark=Color("0c1a2d").lerp(tint,.43)
	if not night.gradient.get_color(0).is_equal_approx(dark):
		night.gradient.colors=PackedColorArray([dark,Color("071324")])
	h.draw_texture_rect(night,Rect2(0,0,1600,900),false)
	h.box(72,99,1456,1,RULE)
	h.box(223,37,1,38,RULE)
	var hover=area(h,"back",Rect2(72,32,147,47))
	h.bar(Vector2(87,49),Vector2(80,56),WHITE,1.7)
	h.bar(Vector2(80,56),Vector2(87,63),WHITE,1.7)
	h.txt(108,62,"返回",18,ink if hover else WHITE,true)
	cap(h,158,56,"B" if a.pad else "Esc",40)
	h.txt(251,69,"通 话 记 录",32,WHITE,true)
	h.txt(422,62,"R A D I O   L O G",14,Color("abd5ed"),true)
	var n=str(w.queue.size())+" 条"
	var mission=a.MISSIONS[a.mission]
	var ix=1495-h.heavy.get_string_size(n,0,-1,18).x
	h.txt(1527,63,n,18,WHITE,true,2)
	h.box(ix+14,44,1,24,RULE)
	h.txt(ix-4,63,mission,18,GRAY,true,2)
	wave_icon(h,ix-102,56,ink)
	if not w.chosen:
		wave_icon(h,800,420,ink,2.4)
		h.center(508,"等待首条通信",28,WHITE,true)
		h.center(556,"本次出击的通话将在这里显示。",18,GRAY)
		return
	_player(h,a,w)
	_feed(h,a,w)
	h.box(72,821,1456,1,RULE)
	cap(h,72,850,"↑ ↓",36)
	h.txt(120,856,"选择通话",17,GRAY)
	cap(h,223,850,"← →",53)
	h.txt(288,856,"快退 / 快进 0.5 秒",17,GRAY)
	h.txt(1420,856,"日语配音",17,GRAY,true,2)
	h.draw_circle(Vector2(1438,850),2.,ink)
	h.txt(1527,856,"中文字幕",17,GRAY,true,2)

func _player(h,a,w):
	var line=w.chosen
	h.box(72,126,605,669,Color("081527d8"))
	h.draw_rect(Rect2(72,126,605,669),RULE,false)
	var photo=Rect2(73,127,603,352)
	var tex=w.face(line.key)
	var side=tex.get_size()
	var crop=side.y*352./603.
	h.draw_texture_rect_region(tex,photo,Rect2(0,(side.y-crop)*.44,side.x,crop))
	h.draw_texture_rect(shade,photo,false)
	for i in 88: h.box(73,127+4*i,603,1,Color("060f240c"))
	if flash<.245:
		var alpha=pow(1.-flash/.245,2.)
		h.draw_rect(photo,Color(ink,alpha*.045))
	h.box(104,148,84,31,Color("071526c9"))
	h.draw_rect(Rect2(104,148,84,31),RULE,false)
	if w.active:
		for i in 6: h.draw_circle(Vector2(120,163),6+i,Color(ink,.075))
	h.draw_circle(Vector2(120,163),3.7,ink)
	h.txt(133,169,stamp(line.at),15,WHITE,true)
	h.txt(104,422,line.call,35,Color("060c1eda"),true)
	h.txt(104,419,line.call,35,ink,true)
	h.txt(104,450,line.name,18,WHITE,true)
	h.txt(646,445,line.info.role,17,WHITE,true,2)
	h.box(632-line.info.role.length()*17,426,2,24,ink)
	h.txt(104,524,line.text,22,WHITE,true)
	h.txt(104,563,line.japanese,17,Color("acc6e0"))
	var enabled=w.enabled(a)
	area(h,"scrub",TRACK)
	var values=w.waveform(a,line.key,135)
	var progress=w.offset/w.duration
	var step=541./values.size()
	for j in values.size():
		var v=maxf(2.,45.6*pow(values[j],.67))
		var tint=ink if float(j)/values.size()<progress else Color("7793b3")
		h.box(104+j*step,657-v*.5,step*.62,v,Color(tint,1. if enabled else .5))
	var x=104+progress*541.
	for i in 6: h.box(x-i,633,2+i*2,48,Color(ink,.065))
	h.box(x,633,2,48,ink)
	h.txt(104,702,"%.1f s"%w.offset if enabled else "声音已关闭",16,ink,true)
	h.txt(646,702,"%.1f s"%w.duration,16,GRAY,true,2)
	for d in [-1,1]:
		var cx=125 if d<0 else 362
		var col=WHITE if w.chosen!=(w.queue.front() if d<0 else w.queue.back()) else Color(WHITE,.42)
		area(h,"older" if d<0 else "newer",Rect2(cx-22,716,45,53))
		tri(h,cx-2*d,743,col,.86*d)
		h.box(cx+d*8,735,1.8,16,col)
	var button=Rect2(156,716,176,53)
	var hover=area(h,"toggle",button)
	h.draw_rect(button,WHITE if hover and enabled else Color(ink,1. if enabled else .46))
	if w.active:
		h.box(180,734,4,17,DARK)
		h.box(190,734,4,17,DARK)
	else: tri(h,187,743,DARK)
	var verb="暂停" if w.active else ("重播" if w.offset>=w.duration else ("继续" if w.offset>0. else "播放"))
	h.txt(209,749,verb,18,DARK,true)
	cap(h,259,743,"A" if a.pad else "Enter",55,DARK)
	var col=ink if w.chain else WHITE
	button=Rect2(462,716,184,53)
	area(h,"sequence",button)
	h.draw_rect(button,ink if w.chain else Color("d4eeff55"),false,1.)
	for j in 3: h.box(481,735+j*6,19-j*6,1.8,col)
	tri(h,496,748,col,.43)
	h.txt(512,749,"结束连播" if w.chain else "从头连播",18,col,true)
	cap(h,600,743,"Y" if a.pad else "R")

func _feed(h,a,w):
	h.box(726,182,802,1,RULE)
	var left=726
	if w.groups.size()>1:
		area(h,"bandPrev",Rect2(722,130,39,42))
		cap(h,726,150,"LB" if a.pad else "Q",30)
		left+=39
	for band in w.groups:
		var current=w.group==band
		if current:
			h.box(left,133,69,48,Color("aadfff0c"))
			h.box(left,178,69,4,ink)
		area(h,"band-"+band,Rect2(left,126,69,56))
		h.txt(left+34,157,w.Catalog.BANDS[band],18,WHITE if current else GRAY,true,1)
		left+=78
	if w.groups.size()>1:
		area(h,"bandNext",Rect2(left-4,130,39,42))
		cap(h,left,150,"RB" if a.pad else "E",30)
	area(h,"sort",Rect2(1384,130,145,42))
	for d in [-1,1]:
		var x=1402+4*d
		h.box(x,142,2,16,GRAY)
		h.bar(Vector2(x,150+d*8),Vector2(x+d*4,150+d*3),GRAY,1.8)
	h.txt(1422,157,"最新在前" if w.latest else "最早在前",17,GRAY,true)
	cap(h,1501,150,"X")
	var extra=w.ordered.size()-ROWS
	var width=788 if extra>0 else 802
	if extra>0:
		var height=maxf(35.,600.*ROWS/w.ordered.size())
		thumb=Rect2(1522,194.+float(first)/extra*(600.-height),5,height)
		area(h,"scroll",Rect2(1516,194,14,600))
		h.draw_rect(thumb,Color(GRAY,.57))
	for i in mini(ROWS,w.ordered.size()-first):
		var e=w.ordered[first+i]
		var y=194+i*101
		var r=Rect2(726,y,width,96)
		var selected_row=e.index==w.chosen.index
		if selected_row:
			var c=Color("071c31").lerp(ink,.178)
			if not selected.gradient.get_color(0).is_equal_approx(c):
				selected.gradient.colors=PackedColorArray([c,Color("6182b127")])
			h.draw_texture_rect(selected,r,false)
			h.box(726,y,3,96,ink)
		else: h.draw_rect(r,Color("2a517528"))
		h.box(726,y+95,width,1,Color("c1d8ff23"))
		area(h,"listen-"+str(e.index),r)
		h.draw_texture_rect(w.portrait(e.key),Rect2(749,y+16,63,63),false)
		h.draw_colored_polygon(PackedVector2Array([Vector2(812,y+69),Vector2(812,y+79),Vector2(802,y+79)]),Color("11223a"))
		h.txt(831,y+37,e.call,20,e.ink,true)
		h.txt(845+h.heavy.get_string_size(e.call,0,-1,20).x,y+36,e.name,15,Color("c3d6eb"),true)
		h.txt(660+width,y+36,stamp(e.at),17,GRAY,true,2)
		h.txt(831,y+70,e.text,18,WHITE if selected_row else Color("e0e9f7"),selected_row)
		if selected_row and w.active: wave_icon(h,692+width,y+48,ink,.8)
		else: tri(h,692+width,y+48,ink if selected_row else Color("acc3dc9c"),1. if selected_row else .8)
