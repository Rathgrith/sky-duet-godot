extends RefCounted
## One guard per barrier. Destroying the barrier is always sufficient.
const M=preload("res://air/motion.gd")
const Seal=preload("res://vault/seal/screen.gd")
const IDS:=["IBIS","OWL"]
const NAMES:=["朱鹮","夜枭"]
const LEAD:=3.45
var wall
var side:=0
var lens:=Seal.new()
var actor
var pattern
var point:=Vector3.ZERO
var route:Dictionary={}
var clock:=.0
var remaining:=LEAD
var solo:=false
var perfect:=false
var shattered:=false
var sent:=false
var bonus:=0
var broken_guard:=false
var angle:=.0
var launch_pose:=Transform3D.IDENTITY
var eye:=Vector3.ZERO
var outward:=Vector3.ZERO
var trail:=.0

func _radio(g,id:String):
	if not solo and not g.down and g.sound.available(id) and not g.calls.seen.has(id):
		g.calls.seen[id]=true
		g.sound.say(id)

func _drop(g):
	for key in ["ibisTrace","ibisDawn","ibisHint","owlTrace","owlNight","owlHint","owlFlash","ibisDown","owlDown"]:
		g.sound.spoken.erase(key)

func open(g,gate,which:int,exercise:bool):
	wall=gate
	side=which
	solo=exercise
	lens.setup(g,wall,side)
	g.selection.pinned=wall
	g.calls.pending.clear()
	_place(g)
	if solo:
		_launch(g)
	else:
		var call_:String="ibisTrace" if side==0 else "owlTrace"
		remaining=maxf(LEAD,g.sound.duration+g.sound.airtime(call_)+.16)
		g.sound.play("move",-12.,1.26)
		_radio(g,call_)

func _place(g):
	var axis:Vector3=g.pos.direction_to(wall.station)
	var tangent:=axis.cross(Vector3.UP).normalized()
	angle=M.bearing(axis)
	var d:float=g.pos.distance_to(wall.station)
	if side==0:
		point=g.pos+axis*minf(1480.,d*.53)-tangent*366.
	else:
		point=wall.pos+tangent*594.-axis*492.+Vector3.UP*318.

func _launch(g):
	sent=true
	_place(g)
	actor=g.new_unit("GUARD",point,5-side,false,-1)
	actor.aux=true
	actor.name_=IDS[side]
	actor.cued=true
	actor.radius=25.
	actor.guard=168. if not side else 182.
	actor.armor=actor.guard
	actor.hp=570. if not side else 640.
	actor.health=actor.hp
	actor.value=850
	actor.body.position=point
	actor.body.set_meta("sigil_kind","")
	var yaw:=angle+(.0 if side==0 else -1.52)
	M.enter(actor,yaw,.0,154.,yaw,1,0)
	actor.body.basis=M.attitude(yaw)
	if side==0:pattern=preload("res://vault/ibis/flight.gd").new()
	else:pattern=preload("res://vault/owl/flight.gd").new()
	pattern.setup(g,actor,wall)
	launch_pose=actor.body.transform
	g.sound.play("move",-7.,1.12 if not side else .73)
	_radio(g,"ibisDawn" if not side else "owlNight")
	if not solo and g.host.highlights and wall.hp>wall.health*.34 and not g.incoming:
		g.movie("vault",2.48,point,IDS[side])

func choose(g)->bool:
	if not actor or not actor.alive or shattered:return false
	var next=wall
	if side==0:
		if g.target!=actor:next=actor
	elif pattern.casting:
		if route:route.clear()
		else:route={"pos":pattern.point}
		g.announced("青影    /    躲进结界背面" if route else "结界    /    直接突破",1.35)
		g.sound.play("ok",-10.,1.24 if route else .86)
	elif g.target!=actor:next=actor
	g.target=next
	g.selection.pinned=next
	g.duo.focus(next)
	g.lock=.0
	g.scan=.0
	return true

func jam(g):
	if actor and side and not shattered:
		pattern.jam(g,actor)
		route.clear()

func advance(g,dt:float):
	clock+=dt
	if shattered:
		if trail>0.:
			trail-=dt
			lens.advance(g,null,dt)
		return
	if not wall.alive or g.down:return
	lens.advance(g,wall,dt)
	if not sent:
		remaining=maxf(.0,remaining-dt)
		if remaining<=0. and not g.cut and not g.duo.recall and g.detach<=0. and g.return_t<=0.:_launch(g)
		return
	if not actor:return
	var strikes:int=pattern.strikes if side else 0
	pattern.advance(g,actor,wall,dt)
	if g.down:return
	if pattern.counters:
		perfect=true
		# Rely on the normal destruction path for score, cutscene and
		# phase progression. The pilot earns only one additional reward.
		bonus=1800 if side else 1550
		if not solo:
			g.score+=bonus
			g.duo.charge(g,25.)
			if side:g.health=minf(100.,g.health+18.)
			else:
				g.special=.0
				g.familiar_sp.refill()
		g.destroy(wall)
		return
	if side:
		if not pattern.casting:route.clear()
		elif route:route.pos=pattern.point
		if pattern.strikes>strikes:_radio(g,"owlFlash")
	if not g.sound.words and not g.sound.spoken:
		_radio(g,"owlHint" if side else "ibisHint")

func lose(g,u):
	if u==actor:
		route.clear()
		pattern.clear(g)
		actor=null
		broken_guard=true
		_drop(g)
		_radio(g,"owlDown" if side else "ibisDown")
		return
	if u!=wall or shattered:return
	shattered=true
	route.clear()
	_drop(g)
	if actor:
		pattern.clear(g)
		actor.retreat=true
		actor.offline=true
		if g.target==actor:g.target=null
		# The departing pilot cannot be shot or be counted as a kill.
		actor.body.visible=false
		actor=null
	if perfect:
		_radio(g,("owlVeil" if side else "ibisWind")+g.host.partner())
	elif side:_radio(g,"sealClear")
	outward=-wall.body.basis.z
	eye=wall.pos
	lens.shatter(g,wall,perfect)
	trail=1.85

func clear(g):
	if actor:pattern.clear(g)
	route.clear()
	lens.clear(g)
	_drop(g)

func shot(g,dt:float):
	var t:=clampf(1.-g.cut_left/g.cut_duration,0.,1.)
	if shattered:
		lens.advance(g,null,dt*.74)
		trail=maxf(.0,trail-dt)
		var v:=outward.rotated(Vector3.UP,lerpf(-.32,.34,t))
		g.cam.position=eye+v*(1450.+430.*t)+Vector3.UP*(185.-260.*t)
		g.cam.fov=54.-5.*t
		g.cam.look_at(eye,Vector3.UP)
		g.cam.rotate_object_local(Vector3.BACK,.10-.19*t)
		return
	if not actor:return
	lens.advance(g,wall,dt)
	# Stage the shot on the incoming flight path. The cut never alters the
	# spawn pose or its spell clock, including when the player skips it.
	var jet:=launch_pose.basis
	var bank:=(-.47 if side else .54)*(1.-t)
	var distance:float=(1.-t)*(365. if side else 292.)
	var pivot:Vector3=launch_pose.origin+jet.z*distance+Vector3.UP*distance*.18
	var rig:Basis=jet*Basis(Vector3.RIGHT,-.18*(1.-t))*Basis(Vector3.BACK,bank)
	actor.body.transform=Transform3D(rig,pivot)
	var sight:=pivot.direction_to(wall.pos)
	var side_axis:=sight.cross(Vector3.UP).normalized()
	var lead:=smoothstep(.0,1.,t)
	var bias:=1. if not side else -1.
	var travel:Vector3=(jet*Vector3(1.04*bias,.61,-.69)).normalized()
	var finish:Vector3=(-sight+side_axis*.41*bias+Vector3.UP*.23).normalized()
	var arm:=travel.slerp(finish,lead)
	g.cam.position=pivot+arm*lerpf(47. if side else 38.,62.,lead)
	g.cam.fov=44.-4.*lead
	g.cam.look_at(pivot+side_axis*(5.8*lead*bias)+Vector3.UP*(lead*2.6),Vector3.UP)
	g.cam.rotate_object_local(Vector3.BACK,lerpf(-.10,.12,lead)*bias)

func resume():
	if actor and is_instance_valid(actor.body):
		actor.body.transform=launch_pose
