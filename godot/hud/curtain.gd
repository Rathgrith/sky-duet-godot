extends "res://hud/ink.gd"
## The mini scope is in pilot space. The exit cue projects through the active
## camera instead, so it also tracks the opening while looking at the boss.
const SAFE:=Color("79ffe0")
const HAZARD:=Color("c52a60")
const EDGE:=Color("ff96b5")

func _scope(g,storm,guide:Dictionary,tint:Color,origin:Vector2,scale:float) -> void:
	var p:Dictionary=storm.pattern
	var here:Vector3=g.pos-p.origin
	var goal:Vector3=guide.point-p.center
	var center:float=p.shift if p.kind=="halo" else 0.
	var mark:=Vector2(here.dot(p.side),here.y-center)
	var exit_pos:=Vector2(goal.dot(p.side),goal.y-center)
	var extent:float=Vector2(p.radius,p.height).length() if p.kind in ["tide","arc"] else p.radius
	var k:=44./maxf(extent,maxf(mark.length(),exit_pos.length()))
	var basis:Basis=g.rider.attitude if g.human else g.hero.basis
	var lift:=basis.orthonormalized().transposed()*Vector3.UP
	place(origin,0.,scale)
	h.draw_circle(Vector2.ZERO,53.,Color("0e4349"))
	h.draw_arc(Vector2.ZERO,52.,0.,TAU,64,INK,3.,true)
	h.draw_arc(Vector2.ZERO,49.,0.,TAU,64,Color("93ffdf6e"),1.,true)
	h.draw_arc(Vector2.ZERO,30.,0.,TAU,48,Color("93ffdf42"),1.,true)
	h.draw_set_transform(origin,atan2(lift.x,lift.y),Vector2(-1. if p.normal.dot(g.front)<0. else 1.,-1.)*scale)
	for axis in [Vector2.RIGHT,Vector2.UP]: h.bar(-46.*axis,46.*axis,Color("c7ffef47"))
	var r:float=p.radius*k
	var d:float=p.width*k
	match p.kind:
		"cross":
			var span:=sqrt(maxf(0.,r*r-d*d))
			for a in [-PI*.25,PI*.25]:
				var poly:=[]
				for v in [Vector2(-span,-d),Vector2(span,-d),Vector2(r,0),Vector2(span,d),Vector2(-span,d),Vector2(-r,0)]: poly.append(v.rotated(a))
				path(poly,HAZARD,EDGE,1.1)
		"halo":
			h.draw_arc(Vector2.ZERO,(r+d)*.5,0.,TAU,64,HAZARD,r-d,true)
			h.draw_arc(Vector2.ZERO,r,0.,TAU,64,EDGE,1.2,true)
			h.draw_arc(Vector2.ZERO,d,0.,TAU,36,SAFE,1.5,true)
		"arc":
			for j in [-1.,0.,1.,-.5,.5]:
				var a:=Vector2(-r,storm.arc_y(p,-p.radius,j)*k)
				var b:=Vector2(r,storm.arc_y(p,p.radius,j)*k)
				var up:=Vector2.UP*d
				if absf(j)==.5: h.bar(a,b,Color(SAFE,.6),1.1)
				else: path([a+up,b+up,b-up,a-up],HAZARD,EDGE,.85)
			if not guide.safe:
				var offset:float=exit_pos.y-storm.arc_y(p,exit_pos.x)
				h.bar(Vector2(-r,(storm.arc_y(p,-p.radius)+offset)*k),Vector2(r,(storm.arc_y(p,p.radius)+offset)*k),SAFE,1.65)
		"tide":
			for side in [-1.,1.]:
				var bank:=[]
				for i in range(-40,41):
					var x:float=i*p.radius/40.
					bank.append(Vector2(x*k,storm.tide_y(p,x)*k+side*d))
				var limit:float=p.height*k*side
				path(bank+[Vector2(r,limit),Vector2(-r,limit)],HAZARD,EDGE)
				line(bank,SAFE,1.4)
	var close:bool=p.kind=="arc" and not guide.safe
	if not guide.safe:
		h.bar(mark*k,exit_pos*k,SAFE,1.6)
		h.draw_circle(exit_pos*k,3.5 if close else 4.3,INK)
		h.draw_circle(exit_pos*k,2.5 if close else 3.2,SAFE)
	h.draw_circle(mark*k,4. if close else 5.4,INK)
	h.draw_circle(mark*k,2.8 if close else 3.8,PAPER)
	place(origin,0.,scale)
	h.draw_arc(Vector2.ZERO,51.,0.,TAU,64,Color("547389"),2.,true)
	h.draw_arc(Vector2.ZERO,51.,-PI*.5,-PI*.5+TAU*clampf(guide.eta/5.,0.,1.),64,tint,3.,true)
	for i in 4:
		place(origin,PI*.5*i,scale)
		path([Vector2(0,-46),Vector2(-3,-51),Vector2(3,-51)],PAPER)
	place()

func _ribbon(g,storm,guide:Dictionary,p:Vector2,scale:float,beat:float) -> void:
	var arc:bool=storm.pattern.kind=="arc"
	var urgent:bool=not guide.safe and guide.eta<1.5
	var tint:=SAFE if guide.safe else Color("ff8894") if urgent else Color("ffcd76")
	var shade:=Color("085757") if guide.safe else Color("842343") if urgent else Color("65334a")
	place(p,0.,scale)
	path([Vector2(48,6),Vector2(342,6),Vector2(356,20),Vector2(356,101),Vector2(48,101)],Color("04162af1"))
	path([Vector2(64,7),Vector2(342,7),Vector2(355,20),Vector2(355,65),Vector2(64,65)],Color(shade,.4))
	line([Vector2(60,6),Vector2(342,6),Vector2(356,20)],tint,1.6)
	h.bar(Vector2(59,101),Vector2(356,101),Color("c4d6fb83"))
	for i in 3:
		var x:=332.-9.*i
		path([Vector2(x,5),Vector2(x+5,5),Vector2(x+1,11),Vector2(x-4,11)],tint)
	word(115,22,guide.name if arc else "符卡",17 if arc else 14,PAPER if arc else FAINT)
	word(193 if arc else 155,22,"ARC SWEEP" if arc else guide.name,14 if arc else 17,FAINT if arc else PAPER)
	word(342,23,"预计抵达",13,FAINT,2)
	word(326,48,"%.1f"%(ceilf(guide.eta*10.)*.1),32,tint,2)
	word(331,51,"s",19,tint)
	word(151,49,guide.hint,24,tint)
	if guide.charge!=null:
		word(116,82,"攻击要塞打断",15)
		h.box(215,79,82,7,Color("577389"))
		h.box(215,79,82.*guide.charge,7,Color("85fff3"))
		word(342,82,"%d%%"%floori(guide.charge*100.),16,SAFE,2)
	else:
		word(116,82,"已释放",15)
		h.draw_circle(Vector2(207,82),4.,PAPER)
		word(219,82,"自机",15)
		h.draw_circle(Vector2(276,82),4.,SAFE)
		word(288,82,"安全区",15,SAFE)
	if guide.safe:
		line([Vector2(118,49),Vector2(125,56),Vector2(137,42)],SAFE,4.)
	else:
		var angle:float={"上":0.,"下":PI,"左":-PI*.5,"右":PI*.5}[guide.hint[1]]
		place(p+Vector2(128,49)*scale,angle,scale)
		if urgent: tint.a=.6+beat*.4
		path([Vector2(-11,0),Vector2(0,-11),Vector2(11,0),Vector2(11,6),Vector2(0,-4),Vector2(-11,6)],tint)
		path([Vector2(-11,9),Vector2(0,-1),Vector2(11,9),Vector2(11,13),Vector2(0,5),Vector2(-11,13)],tint)
	_scope(g,storm,guide,tint,p+Vector2(54,54)*scale,scale)

func _dock(bottom:float) -> Rect2:
	for scale in [1.132,.92,.73]:
		var size:Vector2=Vector2(356,108)*scale
		var right:float=1568.-size.x
		for p in [Vector2(right,169),Vector2(32,bottom+8),Vector2(right,81),Vector2(32,bottom+67),Vector2(right,233)]:
			var rect:=Rect2(p,size)
			if rect.end.y>410. or h.tags.any(func(t):return t.intersects(rect.grow(5.))): continue
			return rect
	return Rect2(1166,169,403,122)

func _cue(g,guide:Dictionary,beat:float) -> void:
	if g.cam.is_position_behind(guide.point): return
	var mid:=Vector2(800,450)
	var offset:Vector2=g.cam.unproject_position(guide.point)-mid
	var factor:=minf(1.,minf(745./maxf(.01,absf(offset.x)),381./maxf(.01,absf(offset.y))))
	var p:=mid+offset*factor
	var radius:=22. if guide.safe else 25.+beat*3.
	if factor<1.:
		if h.tags.any(func(t):return t.grow(8.).has_point(p)): return
		place(p,offset.angle())
		line([Vector2(-10,-8),Vector2.ZERO,Vector2(-10,8)],SAFE,3.,true)
		place()
		return
	if g.target and not g.cam.is_position_behind(g.aim(g.target)):
		var diff:Vector2=g.cam.unproject_position(g.aim(g.target))-p
		if diff.length()<45.: radius=maxf(radius,58.-absf(diff.x))
	for i in 4:
		var angle:=PI*.5*i
		var q:=p+Vector2.from_angle(angle)*radius
		if h.tags.any(func(t):return t.grow(7.).has_point(q)): continue
		h.draw_arc(p,radius,angle-.43,angle+.43,16,INK,5.,true)
		h.draw_arc(p,radius,angle-.43,angle+.43,16,SAFE,2.7,true)
	if not h.tags.any(func(t):return t.grow(6.).has_point(p)):
		path([p+Vector2(0,-5),p+Vector2(5,0),p+Vector2(0,5),p+Vector2(-5,0)],SAFE,INK,1.4)

func show(g,storm,bottom:float) -> void:
	if not storm: return
	var guide:Dictionary=storm.guide(g)
	if not guide: return
	var frame:=_dock(bottom)
	h.tags.append(frame)
	var beat:=.5+.5*sin(g.time*10.) if h.host.hud_shake else 1.
	_cue(g,guide,beat)
	_ribbon(g,storm,guide,frame.position,frame.size.x/356.,beat)
