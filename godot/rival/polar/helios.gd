extends "res://rival/polar/pursuer.gd"
## HELIOS / A black sun remembers the form it saw. A voluntary handoff
## reflects the flare. A forced recall never grants a second reward.
var center:=Vector3.ZERO
var sun:=Vector3.ZERO
var deadline:=3.62
var radius:=210.
var pilot:=false
var switches:=0

func setup(g,u):
	_setup(g,u,true)

func _start(g):
	_begin(g)
	pilot=g.human
	switches=g.duo.swaps
	deadline=3.68+(.59 if g.host.difficulty==0 else .0)
	radius=158. if pilot else 228.
	center=g.pos+g.velocity.limit_length(304.)*deadline
	origin=center
	# Offset the sun away from the gunsight, and always above the runway.
	sun=center-frame.z*352.+frame.x*side*114.+frame.y*145.
	sun.y=maxf(sun.y,g.sky.height_at(sun.x,sun.z)+120.)

func jam(g,u):
	if live and not diverted and _usable(g,u):
		diverted=true
		radius*=.54
		g.sound.play("move",-7.,1.53)

func advance(g,u,dt:float):
	if not _usable(g,u):
		if is_instance_valid(fx):fx.hide()
		live=false
		wait=maxf(wait,2.)
		recovery=.0
		return
	if dt<=0.:return
	_fly(g,u,dt)
	if not live:
		if recovery>0.:fx.sun(g,self,u)
		else:fx.hide()
		if not _ready(g,u) or g.recovery>.0:return
		var probe:Vector3=g.pos+g.velocity.limit_length(304.)*3.68
		if not g.clear_path(g.pos,probe):return
		_start(g)
	elapsed+=dt
	var changed:bool=pilot!=g.human and g.duo.swaps>switches and not g.duo.last_forced
	if changed:
		_end(g,u,true,false)
	elif elapsed>=deadline:
		var at:Vector3=previous.lerp(g.pos,clampf(1.-(elapsed-deadline)/dt,.0,1.))
		var hit_sun:bool=at.distance_squared_to(center)<=radius*radius and g.clear_path(sun,at)
		_end(g,u,false,hit_sun)
	previous=g.pos
	fx.sun(g,self,u)

func hint(g,u)->String:
	if not live:return _idle(g,u)
	return ("切换战机反射 %.1f 秒" if pilot else "切换搭档反射 %.1f 秒")%maxf(.0,deadline-elapsed)
