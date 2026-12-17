extends RefCounted

const Escort=preload("res://express/crossing.gd")
const JADE:=Color("87ffdb")
const GOLD:=Color("ffda75")
const ROSE:=Color("ff8072")
const DARK:=Color("031423e8")
const MID:=Vector2(800.,450.)

static func _wings(h,p:Vector2,c:Color,k:float):
	for side in [-1.,1.]:
		var dx:float=side*k
		h.draw_colored_polygon([p+Vector2(0,3*k),p+Vector2(dx*4,0),p+Vector2(dx*11,-4*k),p+Vector2(dx*4,4*k),p+Vector2(0,6*k)],c)

static func intro(h,g):
	var t:=clampf(1.-g.cut_left/g.cut_duration,0.,1.)
	h.box(0,0,1600,74,Color("030b16"))
	h.box(0,813,1600,87,Color("030b16"))
	h.box(0,811,1600*t,2,JADE)
	_wings(h,Vector2(81,36),JADE,1.75)
	h.txt(118,45,"02    /    R A I L W A Y    E S C O R T",17,JADE,true)
	h.txt(1526,45,"A    跳过" if g.host.pad else "ENTER    跳过",17,Color.WHITE,true,2)
	var x:=64.-36.*pow(1.-minf(1.,t*6.),3.)
	h.box(x,641,407,126,DARK)
	h.box(x,641,4,126,JADE)
	h.txt(x+23,677,"西峡谷大桥    /    护送列车",17,JADE,true)
	h.txt(x+22,724,"白鹭号",35,Color.WHITE,true)
	h.txt(x+157,721,"WHITE HERON",23,Color.WHITE,true)
	h.txt(x+23,752,"守住护盾直到过桥，或击落两架敌机",18,GOLD,true)
	h.radio(871)

static func _pointer(h,g,world:Vector3,caption:String,tint:Color):
	var v:Vector3=g.cam.to_local(world)
	var d:=Vector2(v.x,-v.y)
	var edge:=v.z>=-.1
	if not edge:
		d=g.cam.unproject_position(world)-MID
		edge=absf(d.x)>657. or absf(d.y)>266.
	if edge:
		if d.length_squared()<.001:d=Vector2.DOWN
		d/=maxf(absf(d.x)/657.,absf(d.y)/266.)
	var at:=MID+d
	if edge:
		var axis:=d.normalized()
		var ortho:=axis.orthogonal()
		h.draw_colored_polygon([at+axis*15.,at-axis*7.+ortho*9.,at-axis*3.,at-axis*7.-ortho*9.],tint)
	else:
		for sign_ in [-1.,1.]:
			var b:=Vector2(14.*sign_,0)
			var a:=Vector2(4.*sign_,10.)
			var pts:PackedVector2Array=[at+Vector2(a.x,-a.y),at+b,at+a]
			h.draw_polyline(pts,DARK,4.,true)
			h.draw_polyline(pts,tint,2.,true)
	var y:=at.y+(31. if d.y<192. else -21.)
	var dist:float=g.pos.distance_to(world)
	var txt:="%s   %s"%[caption,"%.1f km"%(dist*.001) if dist>=2000. else "%d m"%dist]
	h.box(at.x-67,y-17,134,23,Color("04121ec5"))
	h.txt(at.x,y,txt,15,tint,true,1)

static func radar(chart,g):
	var e=g.ridge.express
	if e.state==Escort.Phase.DONE or not e.solo and not e.permitted(g):return
	if e.state==Escort.Phase.READY and not chart._wide:return
	var active:bool=e.active()
	var p:Vector2=chart._project(g.sky._landmarks._train.position if active else Escort.MEET)
	var h=chart.h
	h.draw_circle(p,9.,DARK)
	_wings(h,p,JADE,.86)
	if chart._wide:h.txt(p.x,p.y-13,"白鹭号",15,JADE,true,1)

static func hud(h,g):
	if g.cut or g.hide_hud or g.pass_cam.active or g.down or g.ridge.complete:return
	var e=g.ridge.express
	if not e.solo and not e.permitted(g):return
	var key:="View + →" if g.host.pad else "7"
	var tone:=JADE
	var code:="白鹭号"
	var detail:=""
	var active:bool=e.state==Escort.Phase.PASS
	match e.state:
		Escort.Phase.READY:
			if (not g.map_open and e.offered<=0.) or g.rival.active():return
			detail="可选护送    [ %s ]"%key
		Escort.Phase.ROUTE:
			detail="西桥口    /    取消  [ %s ]"%key
			if not g.map_open:_pointer(h,g,Escort.MEET,"西桥口",JADE)
		Escort.Phase.PASS:
			if not e.solo:code+="  %02d s"%ceili(maxf(0.,Escort.CROSS-e.elapsed))
			var skill=e.pattern
			var cast:bool=e.actor!=null and skill.casting
			if e.actor:detail=skill.hint(g,e.actor)
			else:detail="留意列车后方"
			var label:="白鹭号"
			if cast:
				if e.mark==0:
					label="赤羽"
					tone=ROSE
					if "干扰" in detail:detail+="  [ ↑ ]" if g.host.pad else "  [ R ]"
					detail+="  %.1f"%skill.time_left
				else:
					label="银链"
					if skill.pulse:
						tone=GOLD
						label="断链"
						detail+="  [ X ]" if g.host.pad else "  [ V ]"
			if not g.map_open:
				_pointer(h,g,skill.point if cast else g.sky._landmarks._train.position,label,tone)
			elif not e.solo:detail="重选  [ %s ]   /   长按脱离"%key
			if e.held>.12:detail="按住脱离   %.1f"%maxf(0.,.86-e.held)
		Escort.Phase.DONE:
			if e.notice<=0. or e.solo:return
			detail=e.result
			if not e.complete:tone=ROSE
		_:return
	var x:=573. if g.map_open else 36.
	var y:=201. if g.map_open else 225. if active else 271.
	h.box(x,y,414.,37.,DARK)
	h.box(x,y,3.,37.,tone)
	h.txt(x+13,y+25,code,16,Color.WHITE,true)
	if active:
		for i in 3:
			var color:=JADE if e.integrity>i else ROSE if e.penalty>0. else Color("506171")
			_wings(h,Vector2(x+128+i*20,y+17),color,.84)
		if not e.solo:h.box(x,y+37,414.*minf(e.elapsed/Escort.CROSS,1.),2.,JADE)
	h.txt(x+401.,y+25.,detail,16,tone,true,2)
