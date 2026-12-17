extends RefCounted
## Flight displays in the original artwork's local plane. Every projection
## uses the same viewpoint as the cabin shell, including during a glance.
const ICE:=Color("a7d9dc")
const AMBER:=Color("ffbd58")
const WHITE:=Color("e9f2e3")
const SUB:=Color("94aba8")
const GREEN:=Color("a3d7ab")
const INK:=Color("04101b")
const OLD:=Color("f4e5c5")
const DIAL:=Color("131b20")
var seat
var ui
var g
var plane:int
var tint:Color
var base:=Transform2D.IDENTITY
var pose:=Transform2D.IDENTITY
var narrow:FontVariation
var bold:FontVariation
var shade:GradientTexture2D
var heat:=0.
var bank:=0.
var pitch:=0.
var speed:=0.
var alt:=0.
var heading:=0.
var vs:=0.
var power:=0.
var mach:=0.
var level:=1.
var night:=false
var verts:=PackedVector2Array()
var indices:=PackedInt32Array()
var ink:=PackedColorArray()
var panel:=-1

func _init():
	shade=GradientTexture2D.new()
	shade.width=192
	shade.height=192
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5)
	shade.fill_to=Vector2(1.,.5)
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.,.56,.84,.988,1.])
	shade.gradient.colors=PackedColorArray([Color("02122000"),Color("03162804"),Color("020f212e"),Color("000a197a"),Color("000a1900")])

func _begin(x:float,y:float,d:=2.) -> bool:
	if not seat._surface(x,y,d):return false
	var dx:Vector2=(seat._p(x+.08,y,d)-seat._p(x-.08,y,d))/72.
	var dy:Vector2=(seat._p(x,y-.08,d)-seat._p(x,y+.08,d))/72.
	base=Transform2D(dx,dy,seat._p(x,y,d))
	pose=base
	return true

func _at(p:=Vector2.ZERO,angle:=0.,scale_:=1.):
	pose=base*Transform2D(angle,Vector2.ONE*scale_,0.,p)
	ui.draw_set_transform_matrix(pose)

func _tone(col:Color) -> Color:
	var out:=col.lerp(col*tint,.19*heat)
	return Color(out.r*level,out.g*level,out.b*level,col.a)

func _text(x:float,y:float,s,px:int,c:=WHITE,align:=1,width:=0.,angle:=0.):
	var font:=bold if px>=18 else narrow
	var value:=str(s)
	var span:=font.get_string_size(value,0,-1,px).x
	var stretch:=minf(1.,width/maxf(1.,span)) if width>0. else 1.
	var anchor:=Transform2D(angle,Vector2(stretch,1.),0.,Vector2(x,y))
	ui.draw_set_transform_matrix(pose*anchor)
	ui.draw_string(font,Vector2(-align*.5*span,px*.35),value,0,-1,px,_tone(c))
	ui.draw_set_transform_matrix(pose)

func _line(a:Vector2,b:Vector2,c:Color,w:=1.):
	ui.bar(a,b,_tone(c),maxf(.52,w-.55))

func _arc(r:float,start:float,end:float,c:Color,w:=1.):
	ui.draw_arc(Vector2.ZERO,r,start,end,56,_tone(c),maxf(.52,w-.55),true)

func _disc(r:float,c:Color):
	ui.draw_circle(Vector2.ZERO,r,c,true,-1.,true)

func _tick(a:float,d:float,r:float,c:Color,w:=1.):
	var v:=Vector2.UP.rotated(a)
	_line(v*d,v*r,c,w)

func _scale_mark(a:float,r:float,d:float,width:float,col:Color):
	var n:=Vector2.UP.rotated(a)
	var v:=n.orthogonal()*width
	ui.draw_colored_polygon([n*r+v,n*r-v,n*d],_tone(col))

func _gyro(old:bool):
	# The vintage ball has a fixed mechanical rim and a denser angular scale.
	var center:=Vector2.ZERO if old else Vector2(-110,1.5)
	_at(center)
	_disc(74.,Color("061727"))
	_arc(73.,0,TAU,Color("507284"),1.7)
	var ball:=59. if old else 56.
	for i in range(-175,181,5):
		if abs(i)>90 and i%10:continue
		var a:=deg_to_rad(i)
		var major:=i%30==0
		if i==0:_scale_mark(a,69.,60.,3.2,AMBER if old else WHITE)
		else:
			_tick(a,ball+2.1,ball+(8. if major else 5.8 if i%10==0 else 3.6),OLD if old else WHITE,1.5 if major else 1.)
			if major and not old:
				var p:=Vector2.UP.rotated(a)*68.
				_text(p.x,p.y,absi(i),7,WHITE,1,0.,a if absi(i)<90 else a+PI if absi(i)>90 else 0.)
	_at(center,bank)
	var grad:=1.98 if old else 1.72
	var horizon:=grad*pitch
	for y in range(-int(ball),int(ball)):
		var height:=y+.5-horizon
		var half:=sqrt(ball*ball-(y+.5)**2)
		var col:=Color("55b7d5").lerp(Color("104776"),clampf(-height/64.,0.,1.)) if height<0. else Color("c78f51").lerp(Color("653424"),clampf(height/59.,0.,1.))
		ui.box(-half,y,2.*half,1.1,WHITE if absf(height)<.85 else col)
	var mid:=roundi(pitch*.2)
	for i in range(mid-6,mid+7):
		if not i or absi(i)>18:continue
		var y:=grad*(pitch-i*5.)
		if absf(y)>47.:continue
		if i%2:
			_line(Vector2(-6,y),Vector2(6,y),WHITE,1.2)
			continue
		for side in [-1.,1.]:
			_line(Vector2(side*(0 if old else 3),y),Vector2(side*13.,y),WHITE,1.45)
			if not old:_line(Vector2(side*13.,y),Vector2(side*13.,y+signi(i)*2.8),WHITE,1.15)
			if absf(y)<42. and absf(cos(bank)*y+24.*side*sin(bank))>7.:
				_text(side*24.,y,absi(i*5) if old else i*5,8,WHITE,1,0.,PI if cos(bank)<0. else 0.)
	_scale_mark(0.,ball-7.,ball-1.,3.4,AMBER if old else ICE)
	_at(center)
	ui.draw_texture_rect(shade,Rect2(-ball,-ball,ball*2.,ball*2.),false)
	if old:
		var wing:=[Vector2(-58,0),Vector2(-17,0),Vector2(-9,6),Vector2(0,-1),Vector2(9,6),Vector2(17,0),Vector2(58,0)]
		ui.draw_polyline(wing,Color("06111c"),6.2,true)
		ui.draw_polyline(wing,_tone(OLD),1.8,true)
	else:
		for s in [-1.,1.]:
			var wing:=[Vector2(s*39,-1),Vector2(s*13,-1),Vector2(s*13,5)]
			ui.draw_polyline(wing,INK,5.,true)
			ui.draw_polyline(wing,_tone(AMBER),2.5,true)
		_disc(4.,INK)
		_disc(2.4,_tone(AMBER))
	_at()

func _horizon(wide:bool):
	var factor:=2.21 if wide else 1.93
	var top:=Color("14304d") if wide else Color("051813")
	var sky:=Color("395f73") if wide else Color("0f2a22")
	var bottom:=Color("221f1c") if wide else Color("051813")
	var ground:=Color("554933") if wide else Color("0c1b14")
	var h:=pitch*factor
	var color:=WHITE if wide else GREEN
	# Intersect each scanline of the rectangular display with the rotated
	# horizon. Vertices carry the distance to the pitch plane as a gradient.
	if panel!=plane:
		verts.clear()
		indices.clear()
		panel=plane
		for i in range(-75,76,5):
			var y:=float(i)
			var edge:=74.+absf(y)*.28 if wide else 75.-maxf(0.,absf(y)-61.)
			for j in 39:
				var l:=verts.size()
				verts.append(Vector2(lerpf(-edge,edge,float(j)/38.),y))
				if i> -75 and j:indices.append_array([l-40,l-39,l,l-40,l,l-1])
		ink.resize(verts.size())
	var n:=Vector2.DOWN.rotated(bank)
	for k in verts.size():
		var py:=verts[k].dot(n)-h
		ink[k]=sky.lerp(top,clampf(-py/85.,0.,1.)) if py<0. else ground.lerp(bottom,clampf(py/85.,0.,1.))
	RenderingServer.canvas_item_add_triangle_array(ui.get_canvas_item(),indices,verts,ink)
	_at(Vector2.ZERO,bank)
	if absf(h)<72.:
		var span:=sqrt(72.*72.-h*h)
		_line(Vector2(-span,h),Vector2(span,h),INK,3.5)
		_line(Vector2(-span,h),Vector2(span,h),color,1.8)
	var mid:=roundi(pitch/5.)
	for i in range(mid-6,mid+7):
		if not i or absi(i)>18:continue
		var y:float=(pitch-5.*i)*factor
		if absf(y)>53.:continue
		if i%2:
			_line(Vector2(-6,y),Vector2(6,y),color,1.)
			continue
		for s in [-1.,1.]:
			var col:=WHITE if i>0 else Color("b2c7aa")
			if i<0:_line(Vector2(s*5,y),Vector2(s*10,y),col,1.6)
			_line(Vector2(s*(14 if i<0 else 5),y),Vector2(s*24,y),col,1.6)
			_line(Vector2(s*24,y),Vector2(s*24,y+signi(i)*3.),col,1.5)
			if absf(y)<40. and absf(cos(bank)*y+s*36.*sin(bank))>8.:
				_text(s*36.,y,i*5,10,col,1,0.,PI if cos(bank)<0. else 0.)
	_scale_mark(0.,55.,65.,4.1,color)
	_at()
	for i in range(-60,61,15):_tick(deg_to_rad(i),65.,58. if i%30==0 else 62.,SUB if wide else GREEN,1.3)
	for s in [-1.,1.]:
		var wing:=[Vector2(s*58.,0),Vector2(s*27.,0),Vector2(s*16.,6),Vector2(s*5.,0)] if wide else [Vector2(s*44,0),Vector2(s*16,0),Vector2(s*16,6)]
		ui.draw_polyline(wing,INK,5.,true)
		ui.draw_polyline(wing,_tone(color),1.8,true)
		var border:=[Vector2(s*96.,-75),Vector2(s*74.,0),Vector2(s*96.,75)] if wide else [Vector2(s*61.,-74),Vector2(s*75.,-60),Vector2(s*75.,60),Vector2(s*61.,74)]
		ui.draw_polyline(border,Color("557a77") if wide else Color("385f56"),.9,true)
	_disc(4.,INK)
	_disc(2.,_tone(WHITE))

func _rate()->String:
	var q:=absf(vs)
	if q<.3:return "0"
	return ("+" if vs>0. else "−")+("%.1f"%q if q<9.95 else str(roundi(q)))

func _hdg()->String:return "%03d°"%posmod(roundi(heading),360)

func _warning()->String:
	if g.control.high>.45:return "HI-G"
	if seat.crew.power<-.42:return "BRAKE"
	if speed<280.:return "LOW"
	return ""

func _legend():
	var caution:=_warning()
	var title:String=g.host.PLANES[plane].to_upper()
	if mach>.91 or g.boost:title="M %.2f"%mach
	_text(-195,-62,caution if caution else title,11,AMBER if caution else SUB,0,82.)
	_text(172,-62,"MARISA" if g.host.pilot else "REIMU",11,SUB,2)
	_at(Vector2(188,-62))
	if g.host.pilot:
		var points:=PackedVector2Array()
		for i in 10:points.append(Vector2.UP.rotated(i*PI*.2)*(9.5 if i%2==0 else 4.))
		ui.draw_colored_polygon(points,_tone(Color("bd972f")))
		_disc(1.5,INK)
	else:
		var red:=_tone(Color("d34e6a"))
		_disc(8.,red)
		ui.draw_arc(Vector2.ZERO,6.,PI*.5,PI*1.5,18,INK,3.,true)
		ui.draw_circle(Vector2(0,-3.4),3.4,INK,true,-1.,true)
		ui.draw_circle(Vector2(0,3.4),1.5,INK,true,-1.,true)
		ui.draw_circle(Vector2(0,-3.4),1.45,red)
	_at()

func _paired():
	ui.box(-206,-76,192,152,Color("061421"))
	ui.box(14,-76,192,152,Color("041017"))
	_gyro(false)
	for s in [-1.,1.]:
		var x:float=-110.+s*88.
		for i in range(-5,6):_line(Vector2(x,i*8.),Vector2(x-s*(4. if i%5 else 8.),i*8.),ICE if not i else Color("527284"),1.2)
		_scale_mark_offset(Vector2(x,-40.*tanh(vs/64.)),Vector2(-s,0),3.8,ICE)
	for i in 2:
		var y:float=-30.+46.*i
		_text(20,y-8,"ALT" if i else "SPD",15,ICE,0)
		_text(20,y+10,"m" if i else "km/h",11,SUB,0)
		_text(197,y,roundi(alt if i else speed),43,WHITE,2,123.)
	_line(Vector2(18,40),Vector2(198,40),Color("476875"),1.)
	_line(Vector2(105,46),Vector2(105,70),Color("476875"),1.)
	_text(20,58,"HDG",12,ICE,0)
	_text(97,58,_hdg(),21,ICE,2,49.)
	_text(111,58,"V/S",12,ICE,0)
	_text(197,58,_rate(),21,WHITE,2,54.)

func _scale_mark_offset(p:Vector2,dir:Vector2,r:float,col:Color):
	var side:=dir.orthogonal()*r*.7
	ui.draw_colored_polygon([p+side,p-side,p+dir*r],_tone(col))

func _panorama():
	var wide:=plane==3
	var tint_:Color=Color("aec6c7") if wide else GREEN
	ui.box(-208,-77,416,154,Color("050f12") if wide else Color("04100b"))
	_horizon(wide)
	for s in [-1.,1.]:
		var right:bool=s>0.
		var x:float=149.*s
		var value:=alt if right else speed
		if not wide:
			var q:=value/(100. if right else 50.)
			for j in range(floori(q)-6,floori(q)+7):
				var y:float=-10.+(q-j)*9.9
				if j>=0 and absf(y+10.)<53.:_line(Vector2(s*84.,y),Vector2(s*(89. if j%2 else 95.),y),Color("6f9475"),1.45 if j%2==0 else 1.)
			var tape:=[Vector2(x+s*49,-32),Vector2(x-s*47,-32),Vector2(s*86,-10),Vector2(x-s*47,11),Vector2(x+s*49,11),Vector2(x+s*49,-32)]
			ui.draw_polyline(tape,_tone(GREEN),1.,true)
		else:_line(Vector2(s*101,25),Vector2(s*197,25),Color("30403c"))
		_text(x-41.,-37 if wide else -43,"ALT" if right else "SPD",13,tint_,0)
		_text(x+42.,-37 if wide else -43,"m" if right else "km/h",11,tint_,2)
		_text(x,-4. if wide else -10.,roundi(value),40,WHITE if wide else Color("caf0bd"),1,91.)
	_text(-195,44,"HDG",12,SUB,0)
	_text(-107,44,_hdg(),22,tint_,2,59.)
	_text(107,44,"V/S",12,SUB,0)
	_text(171,44,_rate(),22,WHITE,2,46.)
	_text(197,45,"m/s",10,SUB,2)

func _counter(right:bool):
	var value:=alt if right else speed
	var k:=clampf(value/(8000. if right else 1600.),0.,1.)
	var col:=OLD if not night else Color("ffdfa7")
	_disc(64.,Color("0c141d"))
	_disc(59.,Color("151d20"))
	_arc(59.,0.,TAU,Color("4f5252"),1.6)
	for i in 41:
		var a:=deg_to_rad(-129.+258.*i/40.)
		_tick(a,57.,49. if i%10==0 else 52. if i%5==0 else 54.,col,1.8 if i%10==0 else .9)
		if i%10==0:
			var p:=Vector2.UP.rotated(a)*41.
			_text(p.x,p.y,i*(200 if right else 40),8,col)
	_scale_mark(0.,59.,51.,4.,AMBER)
	var n:=Vector2.UP.rotated(deg_to_rad(-129.+258.*k))
	var q:=n.orthogonal()
	ui.draw_colored_polygon([n*53.-q*2.,n*53.+q*2.,q*4.,-q*4.],_tone(OLD))
	ui.box(-45,-21,90,42,Color("060f17"))
	_line(Vector2(-45,-21),Vector2(45,-21),Color("38474e"),1.4)
	var text:=str(roundi(value))
	for i in text.length():_text(28.-(text.length()-1-i)*18.,-1,text[i],33,col)
	_text(0,33,"ALT" if right else _warning() if _warning() else "SPD",13,col)
	_text(0,47,"m" if right else "km/h",8,col)

func _tomcat():
	if _begin(0,-.756,1.94):_gyro(true)
	for s in [-1.,1.]:
		if _begin(.364*s,-.733,1.988):_counter(s>0.)
		if _begin(.364*s,-.928,1.987):
			ui.box(-59,-11,118,22,Color("040f16"))
			_text(-45,0,"V/S" if s>0. else "HDG",12,OLD)
			_text(10,0,_rate() if s>0. else _hdg(),21,OLD,1,63.)
			if s>0.:_text(45,0,"m/s",10,OLD)
		if _begin(.227*s,-.581,1.994):
			var name_:String=("MARISA" if g.host.pilot else "REIMU") if s>0. else "M%.2f"%mach if mach>.91 else "F-14"
			_text(0,0,name_,10,Color("ff947c") if s>0. else OLD)

func _compass():
	var col:=GREEN if plane==1 else Color("ffbd72") if night and plane==2 else OLD if plane==2 else WHITE
	_disc(58.,DIAL if plane==2 else Color("06191c") if plane==1 else INK)
	_arc(51.,0.,TAU,Color("524e3c") if plane==2 else Color("28414c"),2.)
	for i in 72:
		var a:=deg_to_rad(5.*i-heading)
		_tick(a,49.,41. if i%6==0 else 44. if i%2==0 else 47.,col,1.9 if i%6==0 else 1.3)
		if i%6==0:
			var n:=Vector2.UP.rotated(a)*34.
			_text(n.x,n.y,["N","3","6","E","12","15","S","21","24","W","30","33"][i/6],13 if i%18==0 else 9,col,1,0.,a)
	_scale_mark(0.,58.,47.,5.,AMBER if plane!=1 else col)
	if plane==1:
		_line(Vector2(0,-16),Vector2(0,10),col,2.)
		for s in [-1,1]:
			_line(Vector2(0,-4),Vector2(14*s,1),col,2.7)
			_line(Vector2(0,6),Vector2(6*s,8),col,2.7)
		_text(0,21,_hdg(),15,col)
	else:
		for i in 4:_scale_mark(i*PI*.5,8.,21.,4.,AMBER if i==0 else Color("6994a7"))
		_disc(3.,Color("5a8395"))

func _scope():
	var col:=Color("68eda3")
	_disc(56.,Color("001a19"))
	for i in [28.,51.]:_arc(i,0.,TAU,Color("197457") if i<40 else col,1.36)
	for i in 4:_tick(i*PI*.5,0.,51.,Color("1d5143"),.9)
	for i in 12:_tick(i*PI/6.,46.,52.,col,1.6)
	for team in [g.friends,g.enemies]:
		for u in team:
			if not u.alive or u.retreat or u.kind=="RECON" and (u!=g.recon or g.escort_left<=0.):continue
			var v:Vector3=g.aim(u)-g.pos
			var p:=Vector2(v.x,v.z).rotated(-deg_to_rad(heading))
			var q:=p.length()/maxf(2000.,g.lock_range*1.35)
			if q>1. and u!=g.target and u!=g.recon:continue
			p=p.normalized()*clampf(49.*(.64*sqrt(q)+.36*q),9.,47.)
			if u==g.target:ui.draw_arc(p,6.,0.,TAU,22,_tone(WHITE),1.25,true)
			if u==g.recon:ui.draw_arc(p,5.,0.,TAU,22,_tone(WHITE),1.3,true)
			if u.friend:ui.draw_polyline([p+Vector2(-3,2),p+Vector2(0,-2),p+Vector2(3,2)],_tone(col),1.25,true)
			else:ui.draw_circle(p,1.65,_tone(WHITE))
	ui.draw_colored_polygon([Vector2(-4,4),Vector2(0,-4),Vector2(4,4)],_tone(WHITE))

func _power():
	var col:=Color("ffbd72") if night and plane==2 else OLD if plane==2 else WHITE
	if plane==1:
		for s in [-1.,1.]:
			_at(Vector2(s*32.,-21.))
			_arc(22.,-3.92,.79,Color("2e663e"),2.)
			_arc(22.,-3.92,-3.92+power*4.71,GREEN,4.)
			for j in 5:_tick(-2.35+j*1.175,22.,26.,GREEN,1.2)
			_text(0,0,roundi(power*100.),17,GREEN)
		_at()
		_text(0,-53,"PWR %",8,GREEN)
		_text(0,21,"M %.2f"%mach,18,GREEN)
		ui.box(-43,36,86,4,Color("174226"))
		ui.box(-43,36,86*minf(1.,mach/1.2),4,_tone(GREEN))
		for i in 11:_line(Vector2(i*8.6-43,42),Vector2(i*8.6-43,46),GREEN,1.2)
		for i in 3:_text(i*36-43,53,["0","0.5","1.0"][i],8,GREEN)
		return
	_disc(56.,DIAL if plane==2 else INK)
	_arc(49.,-3.85,.71,col,1.6)
	_arc(52.,-.28,.71,AMBER,2.4)
	for i in 51:
		var a:=-2.26+4.52*i/50.
		_tick(a,49.,40. if i%10==0 else 45.,col,1.5)
		if i%10==0:
			var p:=Vector2.UP.rotated(a)*32.
			_text(p.x,p.y,i*2,10,col)
	_scale_mark(-2.26+4.52*power,0.,47.,4.,AMBER)
	_disc(5.,Color("4a5f67"))
	_disc(3.,INK)
	_text(0,23,"PWR",10,col)
	_text(0,34,"%",9,col)

func _profile(s:float):
	if s<0:
		for i in range(-4,5):
			_line(Vector2(i*13.,-40),Vector2(i*13.,46),Color("264561"))
			_line(Vector2(-55,i*11.),Vector2(55,i*11.),Color("264561"))
		_text(0,-54,"%03d          %s          %03d"%[posmod(roundi(heading)-30,360),_hdg(),posmod(roundi(heading)+30,360)],11,ICE)
		var path:=PackedVector2Array()
		for point in seat.history:path.append(Vector2(clampf(point.y*64.,-54.,54.),(g.time-point.x)*5.2-20.))
		if path.size()>1:ui.draw_polyline(path,_tone(ICE),1.5,true)
		_scale_mark(0.,-2.,15.,7.,ICE)
		return
	for side in [-1,1]:
		var poly:PackedVector2Array=[]
		for p in [Vector2(0,-48),Vector2(5,-30),Vector2(5,-24),Vector2(18,-13),Vector2(8,-13),Vector2(47,28),Vector2(45,32),Vector2(11,33),Vector2(7,46),Vector2(0,31)]:
			poly.append(Vector2(p.x*side,p.y))
		ui.draw_colored_polygon(poly,Color("143454"))
		ui.draw_polyline(poly,_tone(ICE),1.3,true)
		for i in range(-2,3):_line(Vector2(side*52,i*15),Vector2(side*57,i*15),ICE)
		_line(Vector2(side*54,-30),Vector2(side*54,30),ICE)
		_scale_mark_offset(Vector2(side*54,clampf(g.roll_rate*side*15.,-32.,32.)),Vector2(side,0),4.,ICE)
	_line(Vector2(0,-30),Vector2(0,31),ICE)

func show(owner):
	seat=owner
	g=seat.g
	ui=seat.ui
	if not narrow:
		narrow=FontVariation.new()
		narrow.base_font=ui.BASE
		narrow.variation_opentype={0x77676874:750}
		narrow.variation_transform=Transform2D(Vector2(.87,0),Vector2.DOWN,Vector2.ZERO)
		bold=narrow.duplicate()
		bold.variation_opentype={0x77676874:880}
	plane=seat.plane
	speed=seat.speed
	alt=seat.altitude
	heading=seat.heading
	vs=g.velocity.y
	bank=-seat.bank
	pitch=rad_to_deg(seat.pitch)
	power=clampf(.62+.23*maxf(0.,seat.crew.power)+.15*float(g.boost)-.48*maxf(-seat.crew.power,0.),0.,1.)
	mach=speed/3.6/(340.-.0038*clampf(alt,0.,8000.))
	night=g.host.night
	heat=1. if night else clampf(g.sky._dusk*.4,0.,1.)
	tint=seat.tint
	level=[.65,1.,1.29][seat.crew.brightness]*(.94 if night else 1.)
	for s in [-1.,1.]:
		if not _begin(s*[.746,.772,.771,.765][plane],-[.813,.813,.81,.81][plane],1.93):continue
		if s<0 and g.mission!=2:_scope()
		elif plane==3:_profile(s)
		elif (s<0)==(plane==1):_compass()
		else:_power()
	if plane==2:_tomcat()
	elif _begin(0,-.763,1.999):
		if plane==0:_paired()
		else:_panorama()
		_legend()
	ui.draw_set_transform_matrix(Transform2D.IDENTITY)
	ui=null
	g=null
	seat=null
