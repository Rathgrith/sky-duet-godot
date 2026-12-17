extends RefCounted
## The gold pulse follows the actual separated airframe. Its moving
## perimeter is also the interception radius, not a decorative reticle.
const GOLD:=Color(1.8,.71,.05)
const WHITE:=Color(1.4,1.1,.55)
const MINT:=Color(.08,1.4,1.02)
const AMBER:=Color("ffcf68")
const CENTER:=Vector2(800.,450.)

func _ring(g,p:Vector3,frame:Basis,r:float,t:float,c:Color,weight:float):
	var a:=p+frame.x*(r*cos(t))+frame.y*(r*sin(t))
	for j in 32:
		var rad:=t+float(j+1)*TAU/32.
		var b:=p+frame.x*(r*cos(rad))+frame.y*(r*sin(rad))
		if j%8<6:g.fx._line(0,a,b,weight,weight,c,1.65)
		a=b

func paint(g,d):
	var at:Vector3=d.point
	var dest:Vector3=d.wing.pos
	var t:float=d.age
	var blink:=.5+.5*sin(t*5.)
	var lens:Basis=g.cam.global_basis
	var k:=clampf(g.pos.distance_to(at)*.0012,.44,3.1)
	var arm:=smoothstep(.0,d.DRAW,t)
	var tail:Vector3=d.source.pos
	var route:=at.direction_to(dest)
	if d.launched:
		g.fx._line(0,at,at-route*156.,8.,.0,Color(GOLD,.69),1.77)
		var width:float=d.PILOT_RADIUS if g.human else d.RADIUS
		_ring(g,at,lens,width,t*1.1,Color(GOLD,.52),k*1.6)
	# Two travelling dotted lines converge on the threatened transport.
	var right:Vector3=route.cross(Vector3.UP).normalized()
	for side in [-1.,1.]:
		for j in 12:
			var a:=fposmod(.41*t+j/12.,1.)
			var b:=minf(a+.049,1.)
			var p:Vector3=at.lerp(dest,a)+right*(side*16.*sin(a*PI))
			var q:Vector3=at.lerp(dest,b)+right*(side*16.*sin(b*PI))
			g.fx._line(0,p,q,k*1.05,k*.68,Color(GOLD,.39+.26*blink),1.62)
	_ring(g,dest,lens,51.+blink*10.,-t*1.88,Color(GOLD,.81),2.8)
	_ring(g,at,lens,30.+42.*arm,t*1.24,Color(WHITE,.91),2.2*k)
	g.fx._sprite(1,at,46.+69.*arm,Color(GOLD,.47),0.,7.)
	g.fx._sprite(2,at,17.+22.*arm,Color(WHITE,.94),20.,5.,1.,-t*1.7)
	g.fx._sprite(1,tail,32.,Color(GOLD,.74),2.,6.)
	g.fx._sprite(1,dest,52.,Color(GOLD,.27),0.,4.)

func clearance(g,p:Vector3,deck:Vector3,age:float):
	var w:=smoothstep(.0,.78,age)
	_ring(g,p,g.cam.global_basis,40.+w*220.,age,Color(MINT,1.-w),4.*(1.-w))
	g.fx._sprite(1,deck,102.,Color(MINT,.61*(1.-w)),0.,6.)

func warning(h,g,d):
	var left:float=d.DRAW+d.TRAVEL-d.age
	var mark:Vector3=d.point
	var range_:int=roundi(mark.distance_to(g.pos))
	var cue:String=("截住金色脉冲  %d m"%range_) if d.launched else ("拦截脉冲或击落 "+d.source.name_)
	var line:String="CRANE 02    "+cue+"    %.1f s"%maxf(.0,left)
	var width:float=h.heavy.get_string_size(line,0,-1,17).x+38.
	var x:float=800.-.5*width
	h.box(x,224.,width,32.,Color("071723d9"))
	h.center(246,line,17,AMBER,true)
	h.box(x,254.,width*clampf(left/(d.DRAW+d.TRAVEL),.0,1.),2.,AMBER)
	var v:Vector3=g.cam.to_local(mark)
	var dir:=Vector2(v.x,-v.y).normalized()
	if dir.length_squared()<.01:dir=Vector2.DOWN
	if v.z<-.01 and Rect2(60.,95.,1480.,692.).has_point(g.cam.unproject_position(mark)):return
	# Offscreen hint stays near the flight axis; it never sets the lock.
	var tip:=CENTER+dir*142.
	for s in [-1.,1.]:h.bar(tip,tip-dir*16.+dir.orthogonal()*s*8.,AMBER,2.5)
