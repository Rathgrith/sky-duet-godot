extends RefCounted
const GOLD:=Color(1.55,.69,.06,.84)
const CORE:=Color(1.35,1.2,.54,.91)
const AMBER:=Color("ffda80")

static func draw(g,a:Vector3,b:Vector3,target,charge:float):
	var phase:float=floorf(g.time*13.)
	var scale:=clampf(g.pos.distance_to(b)*.001,.68,3.1)
	if a!=b:
		var axis:=a.direction_to(b).cross(Vector3.UP).normalized()
		var point:=a
		var bend:=minf(46.,a.distance_to(b)*.035)
		for i in range(1,23):
			var k:=i/22.
			var noise:=sin(phase*.94+i*7.97)*cos(phase*1.5+i*4.1)
			var stop:=a.lerp(b,k)+(axis*noise+Vector3.UP*(1.1+.74*noise))*bend*sin(k*PI)
			g.fx._line(0,point,stop,3.55*scale,3.45*scale,Color(GOLD,.77),1.76)
			g.fx._line(0,point,stop,1.12*scale,.92*scale,CORE,1.86)
			point=stop
		g.fx._sprite(1,a,31.,GOLD,0.,4.)
		var mote:=a.lerp(b,fposmod(g.time*(1.+charge),1.))
		g.fx._sprite(2,mote,22.*scale,CORE,0.,4.)
	g.fx._sprite(1,b,38.+14.*sin(g.time*8.),GOLD,0.,4.)
	if not target:return
	var frame:Basis=g.cam.global_basis
	var size:=maxf(39.,target.radius*1.5)*maxf(1.,scale*.83)
	for j in 4:
		var r:float=j*PI*.5+g.time*(.84+charge*1.4)
		var along:Vector3=frame.x*cos(r)+frame.y*sin(r)
		var edge:Vector3=frame.x*sin(r)-frame.y*cos(r)
		for sign_ in [-1.,1.]:
			g.fx._line(0,b+along*size,b+(along*1.26+edge*.2*sign_)*size,2.75*scale,1.34*scale,GOLD,1.7)

static func hud(h,g,t):
	var text:String="潮汐接力    E1  /  %s    连击两端"%t.ship.name_
	if t.next:
		var key:String="十字键左" if g.host.pad else "B"
		var prompt:String="命中" if g.target==t.next else key+"  选中"
		if not t.ready(g):prompt="接近" if not g.selection.in_range(g,t.next) else "遮挡"
		text="潮汐接力    %s  %s    %.1f s"%[prompt,t.next.name_,t.left]
	var width:float=h.heavy.get_string_size(text,0,-1,17).x+38.
	var x:float=800.-width*.5
	h.box(x,224.,width,31.,Color("071724d9"))
	h.center(246,text,17,AMBER,true)
	if t.next:h.box(x,254.,width*t.left/t.WINDOW,2.,AMBER)

	var aim=t.next if t.next else t.jet if g.target==t.ship else t.ship
	var p:Vector3=g.aim(aim)
	var v:Vector3=g.cam.to_local(p)
	if v.z<-.01 and Rect2(72.,88.,1456.,705.).has_point(g.cam.unproject_position(p)):return
	var dir:=Vector2(v.x,-v.y).normalized()
	if dir.length_squared()<.01:dir=Vector2.DOWN
	var tip:=Vector2(800.,450.)+dir*146.
	for side in [-1.,1.]:h.bar(tip,tip-dir*17.+dir.orthogonal()*side*8.,AMBER,2.5)
