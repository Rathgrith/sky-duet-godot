extends RefCounted
## Separate the contact orbit from the independently flying chase camera.
## The tracking rig reads the selection and never changes combat state.

var look:=0.
var free_look:=1.
var watching:=false
var weight:=0.
var distance:=0.

var _allowed:=false
var _escape:=false
var _human:=false
var _ray:=Vector3.ZERO
var _mark_id:Variant
var _prior_id:Variant
var _started:=false
var _available:=false
var _releasing:=false
var _last_look:=0.
var _blend:=0.
var _release:=0.
var _start_weight:=0.
var _offset:=Quaternion.IDENTITY
var _pose:=Quaternion.IDENTITY
var _aim:=Vector3.FORWARD
var _turn:=1.
var _bank:=1.
var _launch:=false
var _length:=30.
var _near:=0.
var _far:=0.
var _bend:=0.

func _clear() -> void:
	_started=false
	_available=false
	_releasing=false
	_last_look=0.
	_blend=0.
	weight=0.
	distance=0.
	_near=0.
	_far=0.
	_bend=0.
	_turn=1.
	_bank=1.
	watching=false

func reset() -> void:
	_clear()
	_allowed=false
	look=0.
	free_look=1.

# Advance the L-toggle / held-select envelope separately from rendering.
# An optional escape leader may be a regular unit or a {uid,pos,dead} record.
func advance(g,dt:float,escape=null) -> void:
	var held:bool=g.track_held>.26
	var transfer:bool=g.detach>0. or g.return_t>0.
	_escape=escape!=null
	_human=g.human
	var mark=g.target if g.target else escape
	var live:=false
	if mark:
		if mark is Dictionary:
			live=mark.get("alive",not mark.get("dead",false))
			_mark_id=mark.get("uid",mark.get("slot",-1))
		else:
			live=mark.alive
			_mark_id=mark.slot
	if transfer:
		look=0.
	else:
		var requested:bool=(g.tracking or held) and live
		var rate:=11. if _escape and not held else 7.
		look=lerpf(look,float(requested),1.-exp(-rate*maxf(0.,dt)))
	free_look=1.-smoothstep(.01,.79,look)
	_allowed=look>.012 and live and not transfer and g.mission!=2 and not g.down and not g.cut
	if _allowed: _ray=mark.pos-g.pos

# Bounded angular speed, then exponential convergence during the rest of a
# frame that crosses the rate limit.
static func _travel(angle:float,rate:float,gain:float,dt:float) -> float:
	var cruise:=maxf(0.,angle-rate/gain)
	var turn:=minf(cruise,rate*dt)
	return turn+(angle-turn)*(1.-exp(-gain*maxf(0.,dt-turn/rate)))

func _follow(dt:float,speed:float,merge:float) -> void:
	# Both coordinate systems use +Y up and -Z forward. These world-axis
	# rotations premultiply the current camera orientation.
	var forward:=_pose*Vector3.FORWARD
	var axis:=forward.cross(_aim)
	var dot:=clampf(forward.dot(_aim),-1.,1.)
	var angle:=atan2(axis.length(),dot)
	if angle>1e-7:
		# Do not reverse the turn when a contact crosses six o'clock.
		if dot<-.96 and absf(forward.y)<.8:
			axis=(Vector3.UP-forward*forward.y)*_turn
		elif axis.length_squared()<1e-12:
			axis=_pose*Vector3.RIGHT
		elif absf(axis.y)>.02:
			_turn=signf(axis.y)
		var amount:=_travel(angle,9.2+4.8*merge,34.+44.*speed,dt)
		var step:=Quaternion(axis.normalized(),amount)
		_pose=(step*_pose).normalized()
		forward=step*forward

	# Transport camera up through a vertical pass and gradually return to
	# the horizon as the sightline moves away from the pole.
	var sky:=_pose*Vector3.UP
	var authority:=smoothstep(.04,.62,Vector2(forward.x,forward.z).length())
	if authority>0.:
		var error:=atan2(forward.z*sky.x-forward.x*sky.z,sky.y)
		if absf(error)<2.88: _bank=-1. if error<0. else 1.
		var amount:=_travel(absf(error),5.1,10.,dt*authority)
		_pose=(Quaternion(forward.normalized(),_bank*amount)*_pose).normalized()

func pose(chase:Basis,dt:float,first:=false) -> Basis:
	if first: _clear()
	dt=maxf(0.,dt)
	watching=false
	if not _started:
		if not _allowed: return chase
		_started=true
		_pose=chase.get_rotation_quaternion()
	var active:=_allowed and (look>_last_look or (look==_last_look and (not _releasing or not _available)))
	_available=_allowed
	_last_look=look
	if not active:
		# Freeze one relative rotation for release, preserving the turn
		# direction as the independent chase view crosses +/-PI.
		if not _releasing:
			var q:=chase.get_rotation_quaternion()
			_offset=(q.inverse()*_pose).normalized()
			_start_weight=weight
			_release=.235+.22*(2.*acos(clampf(absf(q.dot(_pose)),0.,1.)))/PI
			_releasing=true
		if _blend<=0.: return chase
		_blend=maxf(0.,_blend-dt/_release)
		weight=smoothstep(0.,1.,_blend)
		if _blend<=0.: return chase
		_pose=(chase.get_rotation_quaternion()*Quaternion.IDENTITY.slerp(_offset,weight/_start_weight)).normalized()
		watching=true
		return Basis(_pose)

	watching=true
	_launch=_escape
	var same:bool=not _releasing and _prior_id==_mark_id and distance>.5
	if _blend<=0.: _pose=chase.get_rotation_quaternion()
	_releasing=false
	_prior_id=_mark_id
	var cut:=first and look>.95
	_blend=1. if cut else minf(1.,_blend+dt/.31)
	weight=smoothstep(0.,1.,_blend)
	distance=_ray.length()
	if distance>.5:
		var direction:=_ray/distance
		var velocity:=direction.distance_to(_aim)/dt if same and dt>0. else 0.
		var speed:=smoothstep(.16,1.85,velocity)
		var merge:=smoothstep(5.,14.,velocity)*smoothstep(6.,22.,distance)
		_aim=direction
		var attack:=smoothstep(0.,.10,_blend*.31-dt*.5)
		_follow(2. if cut else dt*attack,speed,merge)

	# Depth changes independently of bearing when cycling contacts.
	var lens:=1. if cut else dt
	_near=lerpf(_near,1.-smoothstep(55.,550.,distance),1.-exp(-7.*lens))
	_far=lerpf(_far,smoothstep(700.,2400.,distance),1.-exp(-6.*lens))
	_length=6.26 if _human else 30.
	_bend=lerpf(_bend,_length/(_length+maxf(.58*_length,distance)),1.-exp(-16.*lens))
	return Basis(_pose)

func frame(dist:float,height:float,tilt:float,fov:float,aspect:=16./9.) -> Dictionary:
	if weight>0.:
		var zoom:=smoothstep(165.,1450.,distance)*smoothstep(.38,.94,aspect) if _launch else 0.
		var lens:=47.5-2.6*_far+8.*_near+maxf(0.,fov-51.)*.43-25.*zoom
		var scale:=clampf(.93/maxf(.01,aspect),1.125,2.6)
		var arm:=dist*scale*(1.+1.25*zoom)
		var ratio:=arm/_length
		var bend:=ratio*_bend/(1.+(ratio-1.)*_bend)
		var lift:=(.296+.097*_near+.646*bend)*(1.-.53*zoom)
		var pitch:=-atan(.32*tan(lens*PI/360.))-atan(lift*bend)
		dist=lerpf(dist,arm,weight)
		height=lerpf(height,arm*lift,weight)
		tilt=lerpf(tilt,pitch,weight)
		fov=lerpf(fov,lens,weight)
	return {"dist":dist,"height":height,"tilt":tilt,"fov":fov}
