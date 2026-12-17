extends "res://hud/ink.gd"
## Live identification plate and relative bearing. Coordinates refer to the
## virtual 1600x900 flight display, including when the viewport is scaled.
const TITLES={"bandit":"符机","jammer":"干扰机","crow":"小鸦羽","raider":"截路鸦"}
const ACCENT={"bandit":Color("ffac93"),"jammer":Color("e5beff"),"crow":Color("ff9caf"),"raider":Color("ffcc75")}
const GOLD=Color("ffda7f")
const M=preload("res://air/motion.gd")

func locate(g,watch)->Rect2:
	var radio:Rect2=h.radio_bounds if "radio_bounds" in h else Rect2()
	var guided:bool="edge_guide" in h and h.edge_guide.active
	var top:=88. if g.mission==0 else 148.
	if g.phase in [1,4]:top+=31.
	if g.phase>=6:top=150.
	if g.duo.graze_run and g.duo.simulation_time-g.duo.graze_run.at<1.28:top+=36.
	var bottom:=383. if g.human else 330.
	for compact in [false,true]:
		for i in [watch.lane,-watch.lane]:
			var w:=193. if compact else 310.
			var left:=36. if i==1 else 1564.-w
			var y:=top if i==1 else 81.
			if radio.has_area() and i==-1 and radio.end.x>left-7.:y=maxf(y,radio.end.y+7.)
			for rect:Rect2 in h.tags:
				if rect.position.y<=y+42. and rect.intersects(Rect2(left,y,w,26.)) and rect.end.y<196.:
					y=rect.end.y+7.
			var height:=minf(bottom-y,roundf(w*.5)+(22. if compact else 27.))
			if height<(99. if compact else .34*w+22.):continue
			var trial:=Rect2(left,y,w,height)
			if h.tags.any(func(t):return t.intersects(trial.grow(4.))):continue
			if radio.has_area() and radio.grow(6.).intersects(trial):continue
			if guided and trial.grow(6.).intersects(h.edge_guide.area):continue
			if not guided and g.target and not g.cam.is_position_behind(g.aim(g.target)):
				if trial.grow(72.).has_point(g.cam.unproject_position(g.aim(g.target))):continue
			watch.lane=i
			return trial
	return Rect2()

func badge(x:float,y:float,role:String,color:Color):
	var center:=Vector2(x,y)
	if role=="jammer":
		h.draw_arc(center,9.,-.35,1.61*PI,26,color,2.4,true)
		path([center+Vector2(3,-8),center+Vector2(5,-4),center+Vector2(10,-3),center+Vector2(5,-1),center+Vector2(3,4),center+Vector2(1,-1),center+Vector2(-2,-3),center+Vector2(1,-4)],color)
		return
	for side in [-1.,1.]:
		var v:=Vector2(.67*side,.67)
		if role=="raider":
			path([center+Vector2(1,-14)*v,center+Vector2(13,-1)*v,center+Vector2(6,-1)*v,center+Vector2(13,15)*v,center+Vector2(1,3)*v],color)
		else:
			path([center+Vector2(2,1)*v,center+Vector2(16,-9 if role=="crow" else -13)*v,center+Vector2(12,1)*v,center+Vector2(4,5)*v],color)
			path([center+Vector2(5,8)*v,center+Vector2(11,5)*v,center+Vector2(2,11 if role=="crow" else 14)*v],color)
	if role!="raider":path([center+Vector2(0,-9),center+Vector2(3,-4),center+Vector2(0,-1),center+Vector2(-3,-4)],color)

func panel(g,watch):
	var e=g.target
	var area:Rect2=locate(g,watch)
	watch.card=area
	if area.size.x==0.:return
	h.tags.append(area)
	var role:String=watch.hull_key
	var name_:String=watch.identity
	var tag:String=TITLES.get(role,"SU-57" if e.kind in ["GUARD","CROWN"] and e.body.index==4 else "F-22" if e.air else "SHIELD" if e.kind=="SEAL" else "BOSS" if e.kind=="FORTRESS" else "BARRIER" if e.kind=="GATE" else "GND")
	var tint:Color=ACCENT.get(role,GOLD if e.kind=="CROWN" else Color("f6baff") if e.air else MINT)
	var w:=area.size.x
	var compact:=w<240.
	var cap:=23. if compact else 27.
	var tall:=area.size.y-cap
	var open:float=smoothstep(0.,.21,watch.age) if h.host.hud_shake else 1.
	var alpha:=smoothstep(.10,.62,g.tracker.look)
	var center:=Vector2(w*.5,tall*.5+cap)
	var span:=minf(tall,(w-12.)*.5)
	place(area.position)
	var edge:=[Vector2.ZERO,Vector2(w,0),Vector2(w,tall+cap-12),Vector2(w-12,tall+cap),Vector2(0,tall+cap)]
	path(edge,Color(INK,.85*alpha),Color("001928b5")*Color(1,1,1,alpha),3.2)
	h.box(0,0,3,cap,Color(tint,alpha))
	var a:=10.
	if TITLES.has(role):
		badge(17,cap*.5,role,Color(tint,alpha))
		a=34.
	word(a,cap*.5,name_,16 if compact else 19,Color(tint,alpha),0,w-a-(76. if TITLES.has(role) else 66.),false)
	word(w-10.,cap*.5,tag,13 if compact else 15,Color(PAPER,alpha),2,65.,false)
	var night:bool=h.host.night
	path([Vector2(0,cap),Vector2(w,cap),edge[2],edge[3],edge[4]],Color(Color("0a1845") if night else Color("092c41"),.9*alpha))
	wash(center.x,center.y,.49*w,.5*tall,Color(Color("9ab6f3") if night else Color("a0e4ff"),.57*alpha))
	var t:float=g.duo.simulation_time*.32 if h.host.hud_shake else 0.
	for i in range(-3,4):h.box(center.x+w*i/7.,cap,1.,tall,Color(ICE,.13*alpha))
	for i in range(-1,2):h.box(0,center.y+tall*i/4.,w,1.,Color(ICE,.13*alpha))
	h.draw_arc(center,tall*.51,0.,TAU,68,Color(PAPER,.33*alpha),1.,true)
	for i in 4:
		var start:=i*PI*.5+t+.2
		h.draw_arc(center,tall*.47,start,start+.45,12,Color(tint,.55*alpha),1.1,true)
	var rect:=Rect2(center-Vector2(span,span*.5),Vector2(span*2.,span))
	h.draw_texture_rect(watch.screen.get_texture(),rect,false,Color(1,1,1,alpha))
	for j in range(1,int(tall)-6,4):h.box(0,cap+j,w,.78,Color(INK,.15*alpha))
	if open<1.:
		h.box(w*open,cap,w*(1.-open),tall-11.,Color(INK,.4*alpha))
		h.box(w*open,cap,2,tall-11.,Color(ICE,.77*alpha))
	for side in [1.,-1.]:
		var x:=0. if side>0 else w
		for i in range(-3,4):
			var length:=11. if not i else 3.
			h.box(x+6. if side>0 else x-6.-length,center.y+tall*.093*i,length,1.4,Color(tint if not i else PAPER,.78*alpha))
		for sign_ in [-1.,1.]:
			var y:=cap+7. if sign_==1 else tall+cap-8.
			line([Vector2(x+7.*side,y+9.*sign_),Vector2(x+7.*side,y),Vector2(x+23.*side,y)],Color(PAPER,alpha),1.5,true)
	h.box(0,cap,w,1.,Color(tint,.65*alpha))
	h.box(0,tall+cap-2.,w-12.,2.,Color(tint,.81*alpha))
	place()

static func clock_position(g)->Dictionary:
	var delta:Vector3=g.target.pos-g.pos
	var flat:=Vector2(delta.x,delta.z).length()
	var vertical:=flat<maxf(1.,absf(delta.y)*.14)
	var a:=wrapf(M.bearing(delta)-M.bearing(g.front),-PI,PI)
	var hour:=posmod(roundi(a*12./TAU),12)
	return {"angle":a,"up":delta.y>0.,"vertical":vertical,"hour":hour if hour else 12}

func strip(g):
	if not (g.tracking or g.track_held>.26) or g.tracker.look<.14:return
	var active:=smoothstep(.13,.67,g.tracker.look)
	var label:=clock_position(g)
	var pad:bool=h.host.pad
	var hint:=("按右摇杆返回" if pad else "L  返回") if g.tracking else ("松开 Y 返回" if pad else "松开 T 返回")
	var text_:String=("正上方" if label.up else "正下方") if label.vertical else "%d 点方向"%label.hour
	var screen_y:=875.
	if g.rescue.active or g.time-g.order_at<2.14:screen_y=854.
	place(Vector2(800,screen_y))
	wash(0,0,216,28,Color(INK,active))
	h.box(-146,-15,292,30,Color(INK,.82*active))
	word(-128,0,"TGT CAM",15,Color(MINT,active))
	var c:=Vector2(-39,0)
	h.draw_circle(c,18.,Color(INK,active))
	h.draw_arc(c,16.7,0.,TAU,34,Color(ICE,.77*active),1.3,true)
	if label.vertical:word(c.x,-10 if label.up else 10,"▲" if label.up else "▼",11,GOLD,1)
	else:
		var at:float=label.angle-PI*.5
		h.draw_arc(c,15.7,at-.35,at+.35,12,Color(GOLD,active),2.,true)
		var tip:=Vector2.from_angle(at)
		path([c+tip*11.-tip.orthogonal()*4.,c+tip*21.,c+tip*11.+tip.orthogonal()*4.,c+tip*13.],Color(GOLD,active))
	path([c+Vector2(0,-10),c+Vector2(3,-3),c+Vector2(9,4),c+Vector2(2,2),c+Vector2(0,8),c+Vector2(-2,2),c+Vector2(-9,4),c+Vector2(-3,-3)],Color(PAPER if g.human else MINT,active))
	word(-14,0,text_,15,Color(PAPER,active),0,74.)
	h.box(65,-7,1,14,Color(ICE,.61*active))
	word(76,0,hint,14,Color(ICE,active),0,70.)
	place()

func show(g):
	var watch=g.monitor
	if not watch.available(g) or watch.subject!=g.target:return
	if watch.ready:panel(g,watch)
	strip(g)
