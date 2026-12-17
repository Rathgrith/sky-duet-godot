extends RefCounted
## A swept crescent. Each segment can be severed against terrain separately.
## A blade is spent on its first contact, keeping its damage budget finite.
const SPEED:=1640.
const LIFE:=1.78
const STEPS:=12
const REACH:=SPEED*LIFE
var launch:float
var p:Vector3
var forward:Vector3
var across:Vector3
var normal:Vector3
var width:float
var radius:float
var damage:float
var distance:=.0
var active:=PackedByteArray()
var stopped:=-1.
var done:=false
var struck:=false
var mark:=Vector3.ZERO

func _init(t:float,at:Vector3,dir:Vector3,x:Vector3,id:int,gain:float):
	launch=t
	p=at
	forward=dir
	across=x
	normal=across.cross(forward)
	width=(115. if id==2 else 91.)+gain*221.
	radius=22. if id==2 else 16.
	damage=(58. if id==2 else 52.)+6.*gain
	active.resize(STEPS+1)
	active.fill(1)

static func valid(u)->bool:
	return u and u.alive and not u.friend and not u.offline and not u.retreat

func span(d:float)->float:
	return width*clampf(d/775.,.0,1.)

func point(i:int,d:float)->Vector3:
	var s:=2.*i/STEPS-1.
	return p+across*(s*span(d))+forward*(d-.24*span(d)*s*s)

func stop(age:float):
	done=true
	stopped=age

func _intercept(g,old:float,now:float,dt:float):
	var nearest
	var first:=INF
	var mid:=p+forward*((old+now)*.5)
	var half:=span(now)
	for u in g.enemies:
		if not valid(u):continue
		var at:Vector3=g.aim(u)
		var r:float=radius+u.radius
		var delta:=at-mid
		if delta.length_squared()>pow(half*1.04+r+(now-old)*.5+50.,2.):continue
		var motion:Vector3=u.vel*dt if u.air else Vector3.ZERO
		if absf(delta.dot(normal))>r+motion.length():continue
		# Solve relative axial crossing, then test against the same curved
		# edge used by the ribbon. Coarse frames never skip over a contact.
		var a:=at-motion-p
		var x:=clampf(a.dot(across),-half,half)
		var s:=x/maxf(.001,half)
		var depth:=a.dot(forward)+.24*half*s*s
		var speed:=now-old-motion.dot(forward)
		var f:=clampf((depth-old)/maxf(.001,speed),.0,1.)
		var d:=lerpf(old,now,f)
		var offset:=a+motion*f
		var w:=span(d)
		x=clampf(offset.dot(across),-w,w)
		s=x/maxf(.001,w)
		var seam:=clampi(floori((s+1.)*STEPS*.5),0,STEPS-1)
		if not active[seam] or not active[seam+1]:continue
		var point_on_arc:=across*x+forward*(d-.24*w*s*s)
		if offset.distance_squared_to(point_on_arc)>r*r or depth>=first:continue
		if not g.visible_contact(p,u):continue
		first=depth
		mark=at
		nearest=u
	return nearest

func advance(g,age:float,dt:float):
	var old:=distance
	distance=clampf((age-launch)*SPEED,.0,REACH)
	if distance<=old:return null
	# Resolve the accessible surface of ships and ground units before
	# masking segments ending inside their own scene geometry.
	var chosen=_intercept(g,old,distance,minf(dt,(distance-old)/SPEED))
	if chosen:
		struck=true
		stop(age)
		return chosen
	var remaining:=false
	for i in STEPS+1:
		if not active[i]:continue
		if not g.clear_path(point(i,old),point(i,distance)):active[i]=0
		elif i and active[i-1]:remaining=true
	if not remaining or age>=launch+LIFE:stop(age)
	return null
