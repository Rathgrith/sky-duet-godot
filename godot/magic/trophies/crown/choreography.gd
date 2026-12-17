extends RefCounted
## A three-pair fan in the pilot's local frame. The same path is sampled
## by the collision sweep and by the visible ribbons, including overshoot.
static func frame(direction:Vector3)->Basis:
	if direction.is_zero_approx():return Basis.IDENTITY
	return Basis.looking_at(direction.normalized(),Vector3.UP if absf(direction.normalized().y)<.993 else Vector3.RIGHT)

static func perch(i:int,t:float)->Vector3:
	var side:float=2.*(i%2)-1.
	var level:=float(i>>1)
	var k:=smoothstep(.0,.26,t)
	var tip:=Vector3((1.76+.86*level)*side,.11+.48*level+.085*sin(4.*t+.8*level),-.86-.72*level)
	return Vector3(.37*side,.1,.0).lerp(tip,k)

static func point(f:Dictionary,t:float)->Vector3:
	# The second and third pairs peel from the same world-space formation,
	# even when the pilot has already changed course.
	var p:Vector3=f.origin
	var advance:Vector3=f.sweep
	if t<f.delay:return p+advance*(t/f.delay)
	p+=advance
	var k:float=(t-f.delay)/f.travel
	var path:Vector3=f.goal-p
	var bow:Vector3=f.bow
	var curl:Vector3=f.curl
	if k>=1.:return f.goal+(path-PI*bow+TAU*curl)*(k-1.)
	return p+path*k+bow*sin(PI*k)+curl*sin(TAU*k)
