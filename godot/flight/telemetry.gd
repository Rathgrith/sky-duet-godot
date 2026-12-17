extends RefCounted
## Trial instruments observe the actual ground track. Never feed their
## smoothing or release estimates back into the flight controller.
var points:Array[Dictionary]=[]
var bursts:Array[Vector2]=[]
var held:=false
var released:=-1.
var stable:=-1.
var turn:=0.
var axes:=Vector3.ZERO
var course:=INF
var previous_dash:=0.

func controls(g,t:float,input:Vector3,thrust:float,high:bool,level:bool):
	axes=input
	if not g.expert or g.human or g.duo.recall or level:
		held=false
		released=-1.
		stable=-1.
		return
	var active:bool=high or g.boost or maxf(absf(thrust),input.abs()[input.abs().max_axis_index()])>.025
	if active:
		released=-1.
		stable=-1.
	elif held:released=t
	held=active

func settled(p:Dictionary)->float:
	if released<0. or p.t-released<.6999999 or p.cut or p.human:return -1.
	for i in range(points.size()-1,-1,-1):
		var q:=points[i]
		if q.t<released or q.cut or q.human or absf(q.turn-p.turn)>.18 or absf(q.speed-p.speed)>.8 or absf(q.vs-p.vs)>.85:return -1.
		if absf(rad_to_deg(q.pitch-p.pitch))>.35 or absf(rad_to_deg(sin((q.bank-p.bank)*.5)))*2.>.35:return -1.
		if p.t-q.t>=.6999999:return stable if stable>=0. else p.t
	return -1.

func sample(g,t:float):
	while bursts and bursts[0].y<t-6.:bursts.pop_front()
	if g.human and g.dash_time>0.:
		if bursts and previous_dash>=g.dash_time and t-bursts.back().y<.2:bursts[-1].y=t
		else:bursts.append(Vector2(t,t))
	previous_dash=g.dash_time
	var dt:float=t-points.back().t if points else 0.
	if points and dt<.0999999:return
	var v:Vector3=g.velocity
	var angle:=atan2(v.x,-v.z) if Vector2(v.x,v.z).length()>=maxf(2.,.045*g.speed) else INF
	var separated:bool=not points.is_empty() and g.pos.distance_to(points.back().pos)>12.+1.6*dt*maxf(g.speed,points.back().speed)
	turn=0.
	if points and not separated and g.human==points.back().human and is_finite(angle) and is_finite(course):
		var arc:=wrapf(angle-course,-PI,PI)
		if absf(arc)<PI/2.:turn=lerpf(points.back().turn,rad_to_deg(arc)/dt,1.-exp(-dt/.18))
	course=angle
	var p:={"t":t,"pos":g.pos,"turn":turn,"speed":g.speed,"vs":v.y,"bank":g.bank,"pitch":asin(clampf(g.front.y,-1.,1.)),"human":g.human,"cut":separated,"released":released}
	stable=settled(p)
	p.stable=stable
	if points.size()>=121:points.pop_front()
	points.append(p)
