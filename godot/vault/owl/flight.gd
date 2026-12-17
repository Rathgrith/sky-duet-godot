extends RefCounted
## OWL places a moon behind the drifting gate. Projecting the
## gate's circular aperture away from that moon gives the safe cone.
## The actual shadow moves with the gate. It never follows the aircraft.
const Plumage=preload("res://vault/owl/regalia.gd")
const Eclipse=preload("res://vault/owl/eclipse.gd")
const PERIOD:=8.4
const PAUSE:=5.6
const LIMIT:=4850.
# The luminous core extends over the aperture. The usable shadow starts
# behind its rim, clear of a direct flight through the centre.
const SHADE_START:=430.
const APERTURE:=344.
const THROW:=2160.
var point:=Vector3.ZERO
var moon:=Vector3.ZERO
var axis:=Vector3.BACK
var depth:=0.
var offset:=0.
var distance:=THROW
var casting:=false
var inside:=false
var time_left:=0.
var elapsed:=0.
var casts:=0
var counters:=0
var strikes:=0
var interrupted:=0
var jammed:=false
var art:Plumage
var fx:Eclipse
var _side:=1.
var _rest:=0.
var _warned:=false
var _face:=Vector3.FORWARD
var _right:=Vector3.RIGHT

static func decorate(body:Node3D)->Node3D:
	var old:=body.get_node_or_null("OwlPlumage")
	if old:return old
	var fan:=Plumage.new()
	body.add_child(fan)
	fan.build(body)
	return fan

func setup(g,u,gate):
	if is_instance_valid(fx):clear(g)
	art=decorate(u.body)
	art.set_process(false)
	fx=Eclipse.new()
	g.add_child(fx)
	_face=g.pos.direction_to(gate.pos)
	_face.y=.0
	if _face.length_squared()<.001:_face=Vector3.FORWARD
	_face=_face.normalized()
	_right=_face.cross(Vector3.UP)
	_side=-1. if _right.dot(g.front)>.0 else 1.
	_start(g,gate)
	_measure(g,gate)

func clear(_g):
	if is_instance_valid(fx):
		fx.hide()
		fx.queue_free()
	fx=null
	art=null
	casting=false
	inside=false
	time_left=.0

func _start(g,gate):
	casting=true
	casts+=1
	jammed=false
	_warned=false
	time_left=PERIOD
	var projected:Vector3=gate.pos+gate.vel.limit_length(33.)*5.4
	var heading:Vector3=projected.direction_to(g.pos)
	if heading.length_squared()<.001:heading=-_face
	# Aim to the side of the initial approach so flying straight at
	# the core is an alternative to deliberately entering the shadow.
	var side:Vector3=Vector3.UP.cross(heading).normalized()
	if side.length_squared()<.01:side=_right
	var slope:=lerpf(.783,.443,smoothstep(2320.,3400.,g.pos.distance_to(gate.pos)))
	var tilt:=.13 if gate.pos.y<5100. else -.15
	axis=(heading+side*slope*_side+Vector3.UP*tilt).normalized()
	moon=gate.pos-axis*THROW
	g.sound.play("magic",-11.,.72)

func radius_at(d:float)->float:
	return APERTURE*(1.+d/distance)

func _measure(g,gate):
	moon=gate.pos-axis*THROW
	distance=THROW
	var ray:Vector3=g.pos-gate.pos
	depth=ray.dot(axis)
	offset=(ray-axis*depth).length()
	inside=depth>=SHADE_START and depth<=LIMIT and offset<=radius_at(depth)
	# Put the guide inside the far half of the shadow. Assisted flight
	# brakes well before a waypoint, so aiming at its near edge would
	# leave the pilot just outside the moving cone.
	var lead:=clampf(depth+115.,990.,3540.)
	var off:Vector3=(ray-axis*depth).limit_length(radius_at(lead)*.68)
	point=gate.pos+axis*lead-off

func _stop():
	casting=false
	inside=false
	time_left=.0
	_side=-_side
	_rest=PAUSE
	fx.hide()

func jam(g,u):
	if not casting or g.cut or g.down or not u.alive or u.retreat or u.offline:return
	jammed=true
	interrupted+=1
	_stop()
	g.sound.play("pulse",-10.,1.14)

func _orbit(g,u,gate,dt:float):
	var sweep:=elapsed*.316
	var bank:=smoothstep(.0,.87,1.-time_left/PERIOD) if casting else .0
	var span:=856.-232.*bank
	var goal:Vector3=gate.pos+span*(_right*cos(sweep+.97)+_face*sin(sweep+.97))
	goal.y+=248.+196.*sin(sweep*2.+1.01)+218.*bank
	var speed:=164. if u.guard<=.0 else 227.+49.*sin(sweep+.47)
	g.steer_plane(u,goal,dt,speed,.91+.35*bank)
	art.pose(elapsed,bank,u.guard<=.0)

func advance(g,u,gate,dt:float):
	if not is_instance_valid(fx):return
	if g.down or g.phase_done or not gate or not gate.alive or not u.alive or u.offline or u.retreat or not is_instance_valid(u.body):
		_stop()
		return
	if dt<=0. or g.cut:return
	elapsed+=dt
	_orbit(g,u,gate,dt)
	if counters>0:return
	if casting and u.guard<=.0:
		interrupted+=1
		_stop()
		return
	if not casting:
		var remaining:=dt-_rest
		_rest=maxf(.0,-remaining)
		if _rest>.00001 or u.guard<=.0:return
		_start(g,gate)
		dt=maxf(.0,remaining)
	time_left=maxf(.0,time_left-dt)
	_measure(g,gate)
	if time_left<=.00001:
		var covered:=inside
		_stop()
		if covered:
			counters+=1
			g.sound.play("ok",-5.,1.26)
			g.fx.orb(gate.pos,197.,Color(.47,1.75,2.17))
		else:
			strikes+=1
			g.sound.play("magic",-7.,.48)
			g.fx.orb(moon,527.,Color(1.77,.44,1.63))
			g.damaged(7.,"FIELD",moon)
		return
	if not _warned and time_left<=1.55:
		_warned=true
		g.sound.play("lock",-9.,1.26 if inside else .91)
	fx.draw(g,self,gate)

func hint(_g,u)->String:
	if counters:return "月蚀反噬　影锥贯穿结界"
	if casting:
		if inside:return "留在青影中　%.1f"%time_left
		if depth>=.0 and depth<SHADE_START and offset<APERTURE:return "离开门心　%.1f"%time_left
		return "躲进青影　%.1f"%time_left
	if u.guard<=0.:return "夜枭失衡　击破结界"
	if jammed:return "月蚀受阻　击破结界"
	return "月蚀消退　击破结界"
