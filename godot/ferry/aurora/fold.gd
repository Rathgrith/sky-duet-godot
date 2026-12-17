extends RefCounted
## A traveling straight edge. The visible blade and the hit test share
## ends, thickness and times. No references to the player after commitment.
const FLIGHT:=.76
const PASS:=.27
const TAIL:=.51
var launch:=.0
var emission:=Vector3.ZERO
var target:=Vector3.ZERO
var side:=Vector3.RIGHT
var advance:=Vector3.FORWARD
var radius:=.0
var half:=.0
var spent:=false

func _init(when:float,start:Vector3,point:Vector3,slot:int,fallback:Vector3):
	launch=when
	emission=start
	target=point
	var axis:=start.direction_to(point)
	if axis.is_zero_approx():axis=fallback
	var sideways:=Vector3.UP.cross(axis).normalized()
	if sideways.is_zero_approx():sideways=Vector3.RIGHT
	# The leading edge opens horizontally, leaving a clear escape above.
	side=sideways.rotated(axis,[.085,-.085,.0][slot])
	advance=point-start
	half=[173.,173.,217.][slot]
	radius=[23.,23.,29.][slot]

func center(seconds:float)->Vector3:
	return emission+advance*((seconds-launch)/FLIGHT)

func width(seconds:float)->float:
	return half*smoothstep(.0,.58,seconds-launch)

func check(t0:float,t1:float,before:Vector3,now:Vector3,solo:bool)->float:
	if spent or t1<=t0 or t1<launch or t0>launch+FLIGHT+PASS:return INF
	var a:=maxf(launch,t0)
	var b:=minf(launch+FLIGHT+PASS,t1)
	var start:=before.lerp(now,(a-t0)/(t1-t0))-center(a)
	var end:=before.lerp(now,(b-t0)/(t1-t0))-center(b)
	# Compare relative travel against the blade in its own frame. This
	# catches an entire crossing even when an update spans both sides.
	var test:=Geometry3D.get_closest_points_between_segments(start,end,-side*width(b),side*width(b))
	var f:=clampf((test[0]-start).dot(end-start)/maxf(.00001,start.distance_squared_to(end)),0.,1.)
	var offset:Vector3=test[0]
	var span:=width(lerpf(a,b,f))
	var gap:=offset.distance_to(side*clampf(offset.dot(side),-span,span))
	return gap/(radius*(.68 if solo else 1.))
