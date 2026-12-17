extends "res://hud/ink.gd"
const HEADER=preload("res://hud/lake.gd")
const DIRECTIONS:=["向前滑翔","右前斜飞","向右横移","右后斜飞","向后滑行","左后斜飞","向左横移","左前斜飞"]
const ROSE:=Color("ff9baa")
const STEADY:=Color("84ffce")
const GOLD:=Color("ffe09a")
const W:=252.
const HEIGHT:=108.
const RIGHT:=239.

func facing_bank(g)->bool:
	if g.human or g.duo.recall or g.host.airspace!=6:return false
	var p:Vector3=g.pos
	if g.host.bells:
		var route:=Vector2(p.x+3470.,p.z+5550.).rotated(.96)
		return -route.y>1450. and -route.y<3550. and absf(route.x)<245. and p.y<1270. and g.front.x<-.71 and g.front.z<-.45 and g.velocity.y<4.
	return g.host.skim and p.z< -6530. and p.z> -9070. and absf(p.x-1240.)<250. and g.front.z<-.99 and absf(g.velocity.x)<-.14*g.velocity.z and g.front.y<.018 and g.velocity.y<2.5 and absf(g.bank)<.25

func show(g,seat:bool):
	var a=g.host
	var log=g.telemetry
	var compact:bool=seat and not g.map_open
	var tint:Color=(AMBER if a.pilot else ROSE) if g.human else MINT
	h.trial_height(g,seat)
	if g.clearance.alert:h.center(254,"PULL   UP",26,RED,true)
	var warning:bool=not g.clearance.alert and facing_bank(g)
	if compact:
		if g.gates:HEADER.show(h,g,true)
		if warning:word(36,51,"前方河岸 · 拉起",18,GOLD)
		return
	if not seat:
		if g.human or g.duo.recall:h.duet_hud.compass(g)
		elif not a.simple_ui or g.map_open:heading(g)
		if g.human:h.duet_hud.dials(g)
		elif g.duo.recall:
			h.duet_hud.rendezvous(g)
			h.air_data.tape(g,1.)
		elif a.simple_ui and not g.map_open:h.flight_strip.show(g)
		else:
			h.air_data.tape(g,-1.)
			h.air_data.tape(g,1.)
	if a.simple_ui and not g.map_open:
		if g.gates:HEADER.show(h,g,true)
		elif g.time<4.:word(40,43,a.SPACES[a.airspace],19,PAPER)
		if warning:word(40,91,"前方河岸 · 拉起",18,GOLD)
		return
	place(Vector2(36,31),0.,1.11)
	wash(95,18,235,65,Color("031620b0"))
	if warning:
		wash(126,68,215,23,Color("061924be"))
		word(0,68,"前方河岸",15,GOLD)
		word(W,68,"左摇杆下拉" if a.pad else "S 拉起",15,PAPER,2)
	elif a.album and (not a.simple_ui or g.map_open):
		var hint:String=a.album.photo_hint(g)
		if hint:
			var y:=94. if g.gates else 68.
			wash(126,y,215,23,Color("061924be"))
			word(0,y,"倒影可拍" if hint=="映水" else "云影可拍",14,CYAN if hint=="映水" else GOLD)
			word(W,y,"摄影后按  ↓  "+hint,14,PAPER,2)
	place()
	HEADER.show(h,g,false)
	var inspect:bool=g.map_open and not g.human and not g.duo.recall
	var wide:bool=h.get_viewport().get_visible_rect().size.x>=1360 and not seat
	if inspect:stick(g,log,wide)
	if not inspect or wide:
		place(Vector2(36,745),0.,1.11)
		wash(105,56,238,106,Color("011824c8"))
		if g.human:motion(g,log,tint)
		else:turn_plot(g,log,tint)
	if g.detach<=0. and not g.duo.recall and g.return_t<=0.:keys(g,tint,inspect)
	place()

func heading(g):
	var bearing_:float=fposmod(rad_to_deg(atan2(g.front.x,-g.front.z)),360.)
	var middle:=roundi(bearing_/5.)*5
	for i in range(-10,11):
		var n:=middle+i*5
		var x:=800.+(n-bearing_)*4.98
		if absf(x-800.)<32. or absf(x-800.)>247.:continue
		line([Vector2(x,31),Vector2(x,37+int(n%15==0)*4)],MINT,1.3,true)
		if n%15==0:word(x,52,("%03d"%posmod(n,360)) if posmod(n,90) else ["N","E","S","W"][posmod(n,360)/90],13,MINT,1)
	h.box(772,21,56,26,Color("032036d9"))
	word(800,34,"%03d"%posmod(roundi(bearing_),360),18,MINT,1)
	if not g.expert or g.lock_cam:return
	# World up in camera space keeps the zero line tied to the visible
	# horizon while the chase camera is catching up to a turn.
	var up:Vector3=g.cam.global_basis.inverse()*Vector3.UP
	var horizontal:=Vector2(up.x,up.y).length()
	var tilt:=atan2(up.x,up.y)
	var pitch:=atan2(-up.z,horizontal)
	var focal:=450./tan(deg_to_rad(g.cam.fov)*.5)
	var n:=roundi(rad_to_deg(pitch)*.2)
	var fade:=smoothstep(.03,.23,horizontal)
	var center:=Vector2(800,450)
	place(center,tilt)
	for i in range(n-3,n+4):
		var y:=focal*tan(pitch-deg_to_rad(i*5.))
		var limit:=.245 if i==0 else .174
		if absi(i)>17 or absf(y)>900.*limit or fade<.001:continue
		var major:=i%2==0
		var length:=74. if i==0 else 43. if major else 21.
		var opacity:=fade*(1.-smoothstep(limit-.069,limit,absf(y)/900.))*(.95 if i==0 else .74 if major else .54)
		var col:=Color(MINT if i==0 else Color("b5ffd6"),opacity)
		for side in [-1.,1.]:
			var x:float=side*139.
			var halfway:=Vector2(x+side*length*.5,y).rotated(tilt)
			if halfway.y>70.2 and absf(halfway.x)<169.6:continue
			if i<0:
				for k in range(0,int(length),10):
					h.bar(Vector2(x+side*k,y),Vector2(x+side*minf(k+6,length),y),col,1.18)
			else:h.bar(Vector2(x,y),Vector2(x+side*length,y),col,1.85 if i==0 else 1.18)
			if not major:continue
			if i!=0:h.bar(Vector2(x,y),Vector2(x,y+signi(i)*6.),col,1.3)
			var anchor:=Vector2(x+side*(length+19.),y)
			place(center+anchor.rotated(tilt),tilt+PI if up.y<0. else tilt)
			word(0,0,str(i*5),13,col,1)
			place(center,tilt)
	var bank:float=-g.bank
	var angle:=absf(rad_to_deg(bank))
	var lower:=smoothstep(65.,99.,angle)
	place(Vector2(800,174))
	for a in [-165,-150,-135,-120,-105,-90,-75,-60,-45,-30,-20,-10,0,10,20,30,45,60,75,90,105,120,135,150,165,180]:
		var alpha:=.81*(lower if absi(a)>90 else 1.)
		if alpha<=0.:continue
		var axis:=Vector2.UP.rotated(deg_to_rad(a))
		var wide:bool=a!=0 and a%90==0
		var length:=89. if wide else 86. if a%30==0 else 81.
		var col:=Color(GOLD if a==180 else ICE if wide else PAPER,alpha)
		h.bar(axis*76.,axis*length,Color(INK,alpha),4.)
		h.bar(axis*76.,axis*length,col,2.5 if wide else 1.35)
	place(Vector2(800,174),bank)
	var tint:=GOLD if angle>90. else ICE
	h.draw_arc(Vector2.ZERO,74.,-PI*.5-.17,-PI*.5+.17,10,INK,3.6,true)
	h.draw_arc(Vector2.ZERO,74.,-PI*.5-.17,-PI*.5+.17,10,tint,1.6,true)
	path([Vector2(0,-74),Vector2(6,-64),Vector2(-6,-64)],tint,INK,1.2)
	place()

func keys(g,tint:Color,inspect:bool):
	var pad:bool=g.host.pad
	var rows:=[["X" if pad else "V","呼叫接应" if g.human else "搭档脱离"]]
	if g.human:rows.append(["RT" if pad else "Shift","按住推进"])
	else:
		rows.append(["LB + RB" if pad else "Z","改平"] if g.expert else ["View" if pad else "C","专家模式"])
		rows.append(["View" if pad else "1","松开收起" if inspect else "按住看响应"])
		rows.append(["RS" if pad else "8","掠影机位"])
	rows.append(["菜单" if pad else "Esc","暂停 / 空域"])
	var high:=rows.size()*25.
	place(Vector2(1564,864.-high*1.11),0.,1.11)
	wash(-60,high*.5,124,high*.96,Color("031720bb"))
	line([Vector2(-81,4),Vector2(-81,high-4)],Color("b3edf575"),1.,true)
	for i in rows.size():
		word(-91,(i+.5)*25.,rows[i][0],14,tint,2)
		word(0,(i+.5)*25.,rows[i][1],14,PAPER,2)

static func side(value:float,exact:=false)->String:
	if absf(value)<(.05 if exact else .5):return "0"
	return ("左 " if value<0. else "右 ")+(("%.1f" if exact else "%.0f")%absf(value))

func turn_plot(g,log,tint:Color):
	if not log.points:return
	var last:Dictionary=log.points.back()
	var mode:="接应" if g.duo.recall else "专家" if g.expert else "标准"
	word(2,13,mode+"  /  转弯率",14,tint)
	word(242,13,side(last.turn,true)+" °/s",17,PAPER,2)
	var mid:=HEIGHT*.51
	var r:=HEIGHT*.17
	for i in 5:
		var x:=2.+237.*i/4.
		line([Vector2(x,mid-5),Vector2(x,mid+5)],Color("badbefb0"),1.25)
		for s in [-1,1]:line([Vector2(x,mid+s*(r-3)),Vector2(x,mid+s*r)],Color("badbef8a"))
	line([Vector2(2,mid),Vector2(RIGHT,mid)],Color("caeeff91"))
	var top:=8.
	for q in log.points:top=maxf(top,ceilf(absf(q.turn)*.25)*4.)
	var measuring:bool=log.released>=0. and log.released==last.released
	var settled:bool=measuring and last.stable>=0.
	if measuring and last.t-log.released<12.:
		var x:float=RIGHT-(last.t-log.released)*237./12.
		line([Vector2(x,mid-r),Vector2(x,mid+r)],GOLD,1.4)
		path([Vector2(x-3.5,mid-r-3.5),Vector2(x+3.5,mid-r-3.5),Vector2(x,mid-r+1)],GOLD)
	var prev:=Vector2.INF
	for q in log.points:
		var p:=Vector2(maxf(2.,RIGHT-(last.t-q.t)*237./12.),mid-r*q.turn/top)
		if prev.is_finite() and not q.cut:
			if q.stable>=0.:h.box(prev.x,mid-r,p.x-prev.x,r*2.,Color("54f5bb2c"))
			line([prev,p],ROSE if q.human else STEADY if q.stable>=0. else CYAN,2.)
		prev=p
	h.draw_circle(prev,4.4,STEADY if settled else CYAN)
	h.draw_circle(prev,2.6,PAPER)
	var secs:float=(last.stable if settled else last.t)-log.released
	word(2,96,"%.1f 秒趋稳"%secs if settled else "松杆 %.1f 秒"%secs if measuring else "最近 12 秒",13,STEADY if settled else GOLD if measuring else FAINT)
	word(242,96,"交接中" if g.duo.recall else "倒飞" if absf(rad_to_deg(g.bank))>179. else "坡度  "+side(rad_to_deg(g.bank))+"°",14,PAPER,2)

func stick(g,log,wide:bool):
	var at:=Vector2(323 if wide else 36,716)
	var scale_:=.956
	place(at,0.,scale_)
	path([Vector2(0,0),Vector2(327,0),Vector2(341,14),Vector2(341,154),Vector2(0,154)],Color("031a30c7"))
	line([Vector2(0,0),Vector2(0,154)],ICE,2.)
	var c:=Vector2(64,64)
	h.draw_circle(c,41,Color("06152898"))
	h.draw_arc(c,41,0,TAU,64,Color("abdfff80"),1.5,true)
	for axis in [Vector2.RIGHT,Vector2.UP]:line([c-axis*40.,c+axis*40.],Color("bbeaff75"))
	for i in 24:
		var d:=Vector2.UP.rotated(TAU*i/24.)
		line([c+d*45.,c+d*(52. if i%3==0 else 49.)],PAPER if i%3==0 else DIM,2. if i%3==0 else 1.3)
	var input:=Vector2(log.axes.z if g.expert else log.axes.y+log.axes.z,log.axes.x).limit_length()
	var p:=c+34.*input
	var ring:Vector2=c+34.*g.control.response
	if input.length()>.001:line([c,p],ICE,3.)
	h.draw_circle(p,12,Color("3ce9ff25"))
	h.draw_circle(p,7,ICE)
	h.draw_circle(p,3,PAPER)
	if p.distance_to(ring)>12.:line([ring,p],Color("ffe0999c"),1.5)
	h.draw_arc(ring,9.3,0.,TAU,32,INK,4.5,true)
	h.draw_arc(ring,9.3,0.,TAU,32,GOLD,2.6,true)
	path([c+Vector2(0,-42).rotated(g.bank),c+Vector2(-6,-54).rotated(g.bank),c+Vector2(6,-54).rotated(g.bank)],GOLD)
	word(37,133,"左摇杆" if g.host.pad else "输入",17,ICE,1)
	word(95,133,"响应",17,GOLD,1)
	for y in [54,100]:line([Vector2(128,y),Vector2(323,y)],Color("9fddff30"))
	for i in 3:word(128,31.+46.*i,["坡度","俯仰","升降率"][i],19,FAINT)
	word(324,32,side(rad_to_deg(g.bank),true)+"°",24,GOLD,2)
	word(324,78,"%+.1f°"%rad_to_deg(asin(clampf(g.front.y,-1.,1.))),24,PAPER,2)
	word(284,124,"%+.1f"%g.velocity.y,24,PAPER,2)
	word(324,125,"m/s",18,FAINT,2)

func travel(g,earlier:float)->String:
	if g.detach>0.:return "脱离中"
	if g.dash_time>0.:return "推进"
	if g.speed*3.6<2.:return "悬停"
	if g.speed*3.6<300. and earlier-g.speed*3.6>96.:return "急停"
	if absf(g.velocity.y)>.62*g.speed:return "爬升" if g.velocity.y>0. else "下降"
	var angle:float=atan2(g.velocity.x,-g.velocity.z)-g.rider.yaw
	return DIRECTIONS[posmod(roundi(angle*4./PI),8)]

func motion(g,log,tint:Color):
	var speed:float=g.speed*3.6
	var now:float=g.time
	var before:=speed
	var peak:=speed
	var mark:=RIGHT
	var prev:=Vector2(RIGHT,75.6-41.*minf(1.,speed/1280.))
	var time:=now
	for i in 7:
		var x:=RIGHT-i*39.5
		line([Vector2(x,69.6),Vector2(x,77.6)],Color("badbef8f"))
	for v in [0.,360.]:
		var y:float=75.6-41.*v/1280.
		line([Vector2(2,y),Vector2(RIGHT,y)],Color("badbef56"))
	for i in range(log.points.size()-1,-1,-1):
		var q:Dictionary=log.points[i]
		if not q.human or q.t<now-6.:break
		var v:float=q.speed*3.6
		var p:=Vector2(RIGHT-(now-q.t)*39.5,75.6-41.*minf(1.,v/1280.))
		if v>peak:
			peak=v
			mark=p.x
		if now-q.t<.25:before=v
		if p.x<prev.x-.001:
			var burst:=false
			for t in log.bursts:
				if (time+q.t)*.5>=t.x and (time+q.t)*.5<=t.y:burst=true
			h.box(p.x,p.y,prev.x-p.x,75.6-p.y,Color(tint,.15))
			line([p,prev],CYAN if burst else tint,2.)
		prev=p
		time=q.t
		if q.cut:break
	if peak>12. and mark<RIGHT-9.:
		var y:=75.6-41.*minf(1.,peak/1280.)
		path([Vector2(mark,y-4),Vector2(mark+4,y),Vector2(mark,y+4),Vector2(mark-4,y)],PAPER,INK)
	var color:=CYAN if g.dash_time>0. else tint
	path([Vector2(-3,10),Vector2(7,0),Vector2(244,0),Vector2(244,18),Vector2(236,26),Vector2(-3,26)],Color("061629a7"))
	line([Vector2(-3,18),Vector2(-3,10),Vector2(7,0),Vector2(31,0)],color,1.5)
	h.emblem(1,1,38)
	word(42,13,"MARISA" if g.host.pilot else "REIMU",16,PAPER)
	word(RIGHT,13,travel(g,before),15,color,2)
	h.draw_circle(Vector2(RIGHT,75.6-41.*minf(1.,speed/1280.)),4.,color)
	word(2,96,"最近 6 秒",13,FAINT)
	word(242,96,"峰值  %d km/h"%roundi(peak),14,PAPER,2)
