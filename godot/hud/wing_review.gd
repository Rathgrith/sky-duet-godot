extends RefCounted
## Wing log inspector. All hitboxes, the forwarded scene and the drag surface
## are in the album's 1600 × 900 logical viewport, independent of DPI.
const PLOT:Rect2=Rect2(537,739,970,62)
const VIEW:Rect2=Rect2(65,188,1089,464)
const BADGES=preload("res://hud/wing_badges.gd")
const TEAMS=["FALCON","STORM","SWIFT","DAWN"]
const TINT=[Color("32c7c7"),Color("91a4ff"),Color("a8dc67"),Color("ff8968")]
const WHITE=Color("edfaff")
const ICE=Color("86edff")
const SOFT=Color("b3d1e3")
const RIM=Color("82c0e139")
const LOST=Color("ff9977")
const PHASE={"form":"伴飞","patrol":"巡航","flyby":"掠过","engage":"接战","evade":"规避","break":"脱离","run":"求援"}
const SECTIONS=["01.1","01.2","01.3","02.1","02.2","02.3","03.1","04.1"]
const ACTIONS=[
	[Rect2(60,33,90,48),KEY_ESCAPE],
	[Rect2(556,40,95,36),KEY_L],[Rect2(670,40,94,36),KEY_F],
	[Rect2(958,133,98,40),KEY_V],[Rect2(1068,133,64,40),KEY_R],
	[Rect2(413,665,38,30),KEY_Q],[Rect2(765,665,38,30),KEY_E],
	[Rect2(83,746,47,46),KEY_SPACE],[Rect2(141,746,72,46),KEY_UP],
	[Rect2(452,746,78,46),KEY_C]]
static var _ramps:={}
static var _crests:=[]
static var _digits:FontVariation
static var _hp_steps:=PackedVector2Array()
static var _cache_key:=[]

static func _init_draw(ui):
	if _digits:return
	_digits=FontVariation.new()
	_digits.base_font=ui.BASE
	_digits.variation_opentype={0x77676874:730}
	_digits.variation_transform=Transform2D(Vector2(.86,0),Vector2(0,1),Vector2.ZERO)
	_digits.spacing_glyph=-1
	for svg in BADGES.SVG:
		var image=Image.new()
		image.load_svg_from_string(svg)
		image.generate_mipmaps()
		_crests.append(ImageTexture.create_from_image(image))

static func _number(ui,x,y,label,size,col=WHITE,align=0):
	var pos=Vector2(x,y)
	if align:pos.x-=_digits.get_string_size(label,0,-1,size).x*.5*align
	ui.draw_string(_digits,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

static func _wash(ui,box,first,last,axis=Vector2.DOWN):
	if not _ramps.has(first):
		var tex=GradientTexture2D.new()
		tex.width=384
		tex.height=256
		tex.gradient=Gradient.new()
		tex.gradient.colors=PackedColorArray([Color(first),Color(last)])
		tex.fill_to=axis
		if first=="173954":
			tex.fill=GradientTexture2D.FILL_RADIAL
			tex.fill_from=Vector2(.2,.02)
		_ramps[first]=tex
	ui.draw_texture_rect(_ramps[first],box,false)

static func _stamp(t:float)->String:
	var n=roundi(maxf(t,0.)*10.)
	return "%02d:%02d.%d"%[n/600,n/10%60,n%10]

static func _seat(i:int)->Rect2:
	return Rect2(1286+(i%2)*118,237+(i>>1)*131.5,110,40)

static func _slots(b)->Array:
	var slots=[0,0,0,0,0,0,0,0]
	for id in b.squad:
		var who=b.squad[id]
		if who.ally and who.kind=="FALCON" and who.site>=0 and who.site<8:slots[who.site]=id
	return slots

static func _hp(b,sample,id):
	if not id or not sample.jets.has(id):return 0
	return clampi(ceili(sample.jets[id][1]*100./maxf(1.,b.squad[id].health)),0,100)

static func _alive(b,sample,id):
	return id and sample.jets.has(id) and (not b.losses.has(id) or b.cursor<b.losses[id].time)

static func _known(b,sample,id):
	return id and (_alive(b,sample,id) or b.losses.has(id))

static func _button(ui,b,box,col=Color("0e2135"),edge=Color("365773")):
	if not b.host.pad and box.has_point(ui.get_local_mouse_position()):
		col=Color("29485e")
		edge=ICE
	ui.draw_rect(box,col)
	ui.draw_rect(box,edge,false,1.35)

static func _chevron(ui,x,y,dir,tint):
	ui.draw_polyline([Vector2(x-dir*3,y-6),Vector2(x+dir*3,y),Vector2(x-dir*3,y+6)],tint,1.7,true)

static func _header(ui,b,wings:=true):
	var h=b.host
	_wash(ui,Rect2(0,0,1600,900),"173954","040c18",Vector2(.927,.75))
	ui.box(64,102,1472,1.5,RIM)
	var hover=not h.pad and ACTIONS[0][0].has_point(ui.get_local_mouse_position())
	_chevron(ui,73,58,-1,ICE if hover else SOFT)
	ui.txt(94,65,"返回",19,ICE if hover else SOFT,true)
	ui.box(161,37,1.5,42,RIM)
	for i in 4:ui.txt(190+i*45,73,"航迹回放"[i],40,WHITE,true)
	ui.txt(387,64,"F L I G H T    R E P L A Y",15,ICE,true)
	for j in 2:
		if j and not wings and b.game.mission==2:continue
		var enabled:bool=wings if j else b.follow==1
		var box=ACTIONS[j+1][0]
		_button(ui,b,box,Color("60ebff31") if enabled else Color("4fdff814"),ICE if enabled else Color("6acfdd6b"))
		var x=box.position.x+13
		var key=Rect2(x,47,27 if h.pad else 22,23)
		ui.draw_rect(key,Color("08162d61"))
		ui.draw_rect(key,Color("affbff6e"),false,1.35)
		_number(ui,key.get_center().x,64,(["RT","L3"] if h.pad else ["L","F"])[j],16,ICE,1)
		ui.txt(key.end.x+8,64,["航迹" if b.follow==1 else "跟拍","本机" if wings else "编队"][j],17,ICE,true)
	var name_=h.PARTNERS[h.pilot]
	var air=h.PLANES[h.plane]
	var left=1536-ui.heavy.get_string_size(name_,0,-1,19).x
	ui.txt(1536,66,name_,19,WHITE,true,2)
	ui.txt(left-20,66,"×",20,Color("7596ac"),true,1)
	_number(ui,left-39,67,air,24,WHITE,2)
	var icon_x=left-139-_digits.get_string_size(air,0,-1,24).x
	ui.draw_texture_rect(ui.CREST[h.pilot],Rect2(icon_x,33,84,50),false)

static func _roster(ui,b,sample,slots):
	var plate=Rect2(1175,119,361,590)
	_wash(ui,plate,"112b43ba","07192b",Vector2(.48,1.))
	ui.draw_rect(plate,RIM,false,1.4)
	ui.txt(1196,154,"友军编队",20,WHITE,true)
	var alive=0
	for team in 4:
		var y=175+131.5*team
		var color=TINT[team]
		ui.box(1196,y,319,1.5,RIM)
		ui.draw_texture_rect(_crests[team],Rect2(1196,y+31,77,77),false,Color("030b1677"))
		ui.draw_texture_rect(_crests[team],Rect2(1196,y+27,77,77),false)
		for k in TEAMS[team].length():ui.txt(1286+k*13.5,y+48,TEAMS[team][k],17,color,true)
		for j in 2:
			var seat=team*2+j
			var id=slots[seat]
			var present=_alive(b,sample,id)
			if present:alive+=1
			var known=present or b.losses.has(id)
			var hp=_hp(b,sample,id) if present else 0
			var box=_seat(seat)
			var focus=id and id==b.selected
			var hovered=known and not b.host.pad and box.has_point(ui.get_local_mouse_position())
			ui.draw_rect(box,Color("93d6f635") if hovered else Color(color,.21) if focus else Color("95dfff0d"))
			if focus:ui.draw_rect(box,color,false,1.4)
			var alpha=1. if known else .54
			var p=box.position
			_number(ui,p.x+8,p.y+27,"0"+str(j+1),19,Color(ICE if focus else WHITE if present else LOST,alpha))
			if present:_number(ui,p.x+102,p.y+25,"%d%%"%hp,15,SOFT if hp>50 else Color("ffb187"),2)
			else:ui.txt(p.x+102,p.y+25,"击落",14,Color(Color("ffb187"),alpha),true,2)
			ui.box(p.x+1,p.y+37,108,2.5,Color("a2caee25"))
			if hp:ui.box(p.x+1,p.y+37,1.08*hp,2.5,color if hp>50 else LOST)
	_number(ui,1515,155,"%d  /  8"%alive,22,ICE,2)

static func _caption(ui,b,index,seat):
	var sample=b.history[index]
	var focus=_alive(b,sample,b.selected)
	var color=TINT[seat>>1] if focus else LOST
	var label=TEAMS[seat>>1]+" 0"+str(seat%2+1)
	_wash(ui,Rect2(65,552,1089,100),"05152a00","031225ed")
	ui.box(90,604,3.5,29,color)
	_number(ui,106,629,label,26)
	var x=124+_digits.get_string_size(label,0,-1,26).x
	if not focus:
		ui.txt(x,627,"已击落",18,LOST,true)
		return
	var row=sample.jets[b.selected]
	var speed:float=row[5]
	var alt:float=row[0].origin.y
	if index+1<b.history.size():
		var after=b.history[index+1]
		if not after.cut_ and after.jets.has(b.selected):
			var f=clampf((b.cursor-sample.t)/maxf(.0001,after.t-sample.t),0.,1.)
			speed=lerpf(speed,after.jets[b.selected][5],f)
			alt=lerpf(alt,after.jets[b.selected][0].origin.y,f)
	var phase=PHASE.get(row[6] if row.size()>6 else "form","伴飞")
	ui.txt(x,627,phase,18,WHITE,true)
	_number(ui,1129,627,"%d km/h      %d m"%[roundi(speed*3.6),roundi(alt)],19,WHITE,2)

static func _event(ui,b):
	var g=b.game
	var phase=clampi(b.host.start_at,0,7)
	var current=[]
	var heading=""
	for mark in b.events:
		if mark[0]>b.cursor+.0001:continue
		if current.is_empty() or mark[0]>=current[0]:current=mark
		var next=g.OBJECTIVE.find(mark[1])
		if next>=0:phase=next
	if g.mission==1:heading="02　山脊突袭"
	elif b.host.practice:heading="DRILL　"+g.OBJECTIVE[phase]
	else:heading=SECTIONS[phase]+"　"+g.OBJECTIVE[phase]
	ui.txt(86,160,heading,20,WHITE,true)
	for i in [3,4,5,6]:
		var box=ACTIONS[i][0]
		_button(ui,b,box)
		if i<5:ui.txt(box.get_center().x,159,("编队全景" if b.detail else "单机近景") if i==3 else "复位",16,WHITE,true,1)
		else:_chevron(ui,box.get_center().x,680,-1 if i==5 else 1,WHITE)
	if not current:return
	var tone=LOST if current.size()>4 else Color("ffcf78") if current[2] else WHITE
	ui.txt(470,685,"事件",15,SOFT,true)
	_number(ui,518,686,_stamp(current[0]),17,ICE)
	var message=str(current[1])
	if ui.heavy.get_string_size(message,0,-1,17).x>173:
		ui.draw_string(ui.heavy,Vector2(587,686),message,HORIZONTAL_ALIGNMENT_LEFT,170,15,tone)
	else:ui.txt(587,686,message,17,tone,true)

static func _x(b,t):
	var f=(t-b.history[0].t)/maxf(.01,b.history.back().t-b.history[0].t)
	return PLOT.position.x+clampf(f,0.,1.)*PLOT.size.x

static func _y(hp):
	return PLOT.end.y-5.-(PLOT.size.y-20.)*hp*.01

static func _curve(b):
	# Build the selected HP staircase once. A 30-minute tape can have
	# thousands of flight samples but only a handful of damage changes.
	var key=[b.history[0].get_instance_id(),b.history.back().get_instance_id(),b.history.size(),b.selected]
	if _cache_key==key:return
	_cache_key=key
	_hp_steps.clear()
	var hp=_hp(b,b.history[0],b.selected)
	var down=b.losses[b.selected].time if b.losses.has(b.selected) else INF
	_hp_steps.append(Vector2(PLOT.position.x,_y(hp)))
	for sample in b.history:
		if sample.t>=down:break
		var new_hp=_hp(b,sample,b.selected)
		if new_hp!=hp:
			var x=_x(b,sample.t)
			_hp_steps.append(Vector2(x,_y(hp)))
			_hp_steps.append(Vector2(x,_y(new_hp)))
			hp=new_hp
	if down<=b.history.back().t and hp>0:
		_hp_steps.append(Vector2(_x(b,down),_y(hp)))
		hp=0
		_hp_steps.append(Vector2(_x(b,down),_y(hp)))
	_hp_steps.append(Vector2(PLOT.end.x,_y(hp)))

static func _chart(ui,b,sample,seat):
	var band=Rect2(64,724,1472,91)
	ui.draw_rect(band,Color("0a2139"))
	ui.draw_rect(band,RIM,false,1.4)
	_button(ui,b,ACTIONS[7][0],ICE,ICE)
	if b.running:
		for x in [100,109]:ui.box(x,761,5,16,Color("021323"))
	else:ui.draw_colored_polygon([Vector2(102,761),Vector2(115,769),Vector2(102,777)],Color("021323"))
	_button(ui,b,ACTIONS[8][0],Color("122d49"))
	_number(ui,177,776,str(b.RATES[b.rate]).trim_suffix(".0")+"×",20,WHITE,1)
	_number(ui,233,780,_stamp(b.cursor),28)
	ui.txt(334,776,"/",19,Color("7195b0"))
	_number(ui,355,777,_stamp(b.history.back().t),18,SOFT)
	ui.box(444,759,1.5,21,RIM)
	var hot=not b.host.pad and ACTIONS[9][0].has_point(ui.get_local_mouse_position())
	ui.txt(470,776,"耐久",16,ICE if hot else SOFT,true)
	ui.draw_polyline([Vector2(511,768),Vector2(516,773),Vector2(521,768)],SOFT,1.5,true)
	ui.draw_rect(PLOT,Color("06192d"))
	for k in 25:ui.box(PLOT.position.x+PLOT.size.x*k/24.,PLOT.position.y,1.25,PLOT.size.y,Color("8bc7e731"))
	_curve(b)
	var tint=TINT[seat>>1]
	for i in range(1,_hp_steps.size(),2):
		var p=_hp_steps[i-1]
		ui.box(p.x,p.y,_hp_steps[i].x-p.x,PLOT.end.y-p.y,Color(tint,.18))
	ui.draw_polyline(_hp_steps,tint,1.9,true)
	for event in b.events:
		if event[0]<b.history[0].t or event[0]>b.history.back().t:continue
		var x=_x(b,event[0])
		var tone=LOST if event.size()>4 else Color("ffcf78") if event[2] else Color("67ddf6")
		ui.draw_colored_polygon([Vector2(maxf(x-5,PLOT.position.x),740),Vector2(minf(PLOT.end.x,x+5),740),Vector2(x,747)],tone)
		if event.size()>4:ui.box(x-1.25,739,2.5,62,tone)
	var marker=clampf(_x(b,b.cursor),PLOT.position.x+1.25,PLOT.end.x-1.25)
	ui.box(marker,739,PLOT.end.x-marker,62,Color("0311217a"))
	ui.box(marker-1.25,739,2.5,62,Color.WHITE)
	var hp=_hp(b,sample,b.selected) if _alive(b,sample,b.selected) else 0
	ui.draw_circle(Vector2(marker,_y(hp)),4.85,Color.WHITE,true,-1.,true)

static func _footer(ui,b,wings:=true):
	var keys=["A","← →","↑ ↓","R3","LB RB","X","右摇杆","Y","B"] if b.host.pad else ["空格","← →","↑ ↓","C","Q E","V","拖动","R","Esc"]
	var labels=["播放 / 暂停","定位","倍速","下一架","事件","切换范围","旋转","复位","返回"]
	if not wings:
		keys[3]="视图键" if b.host.pad else "Tab"
		labels[3]="曲线"
		if b.follow==1:
			labels[5]="前后机位"
			if not b.host.pad:
				keys[3]=", ."
				labels[3]="微调"
	var widths=[]
	var total=0.
	for i in keys.size():
		var key_w=ui.heavy.get_string_size(keys[i],0,-1,14).x+18.
		var label_w=ui.normal.get_string_size(labels[i],0,-1,15).x
		widths.append([key_w,label_w])
		total+=key_w+8.+label_w
	var x=(1600.-total-35.*8)*.5
	for i in keys.size():
		var box=Rect2(x,839,widths[i][0],25)
		ui.draw_rect(box,Color("121f33"))
		ui.draw_rect(box,Color("476178"),false,1.3)
		ui.txt(box.get_center().x,857,keys[i],14,WHITE,true,1)
		ui.txt(box.end.x+8.,857,labels[i],15,SOFT)
		x=box.end.x+widths[i][1]+43.

static func show(ui,b):
	if not b.history:return
	_init_draw(ui)
	var index=b._index(b.cursor)
	var sample=b.history[index]
	var slots=_slots(b)
	var seat=maxi(0,slots.find(b.selected))
	var image=b.review_view()
	_header(ui,b)
	var board=Rect2(64,119,1091,590)
	ui.draw_rect(board,Color("061628"))
	ui.draw_rect(board,RIM,false,1.4)
	if image:ui.draw_texture_rect(image,VIEW,false)
	_caption(ui,b,index,seat)
	_roster(ui,b,sample,slots)
	_event(ui,b)
	_chart(ui,b,sample,seat)
	_footer(ui,b)

static func click(b,p:Vector2)->bool:
	if not b.history:return false
	for cmd in ACTIONS:
		if not cmd[0].has_point(p):continue
		if cmd[1]==KEY_UP:b.rate=(b.rate+1)%b.RATES.size()
		else:b._handle(cmd[1])
		return true
	var slots=_slots(b)
	for i in slots.size():
		if _seat(i).has_point(p):
			if _known(b,b.history[b._index(b.cursor)],slots[i]):b.select_wing(slots[i])
			return true
	return false
