extends RefCounted
## The lead raider of the second pass peels CRANE 02 out of formation.
## Intercept the moving pearl or bring down its source. The attack
## shares the convoy's existing health pool, end time and aircraft.
const Motion=preload("res://air/motion.gd")
const Light=preload("res://air/diversion_light.gd")
const DRAW:=3.8
const TRAVEL:=5.8
const OFFSET:=5.65
const HOME:=5.
const RADIUS:=164.
const PILOT_RADIUS:=231.
const LOSS:=8.
var wing
var source
var live:=false
var launched:=false
var age:=.0
var point:=Vector3.ZERO
var origin:=Vector3.ZERO
var pull:=Vector3.ZERO
var offset:=.0
var result:=""
var earned:=0
var _before:=Vector3.ZERO
var _pilot:=false
var _returning:=.0
var _from:=.0
var _identify:=false
var _flash:=Vector3.ZERO
var _light:=Light.new()

func begin(g,carrier,yaw:float):
	if source or not g.convoy or g.escort_left<=DRAW+TRAVEL:return
	source=carrier
	wing=g.convoy[0]
	pull=Motion.local(Vector3.ZERO,yaw,-313.,82.,-66.)
	point=source.pos
	live=true

func goal(lead,yaw:float)->Vector3:
	# An oblique approach opens a lane across CRANE 02, while the other
	# raider keeps its original close pass on the transport.
	return Motion.local(lead.pos,yaw,-1020.,305.,580.)

func _speak(g):
	if not g.sound.spoken and g.sound.talk_time<=.13 and g.sound.shout_time<=.12:
		if not _identify and age<2.1:
			_identify=true
			if g.calls.once(g,"craneSplit"):return
		if age<DRAW+1.7 and not g.calls.seen.has("craneBlock"):
			g.calls.once(g,"craneBlock")

func _end(g,outcome:String):
	live=false
	result=outcome
	_returning=.0
	_from=offset
	_flash=point
	g.sound.spoken.erase("craneSplit")
	g.sound.spoken.erase("craneBlock")
	if outcome in ["block","kill"]:
		var caught:=outcome=="block"
		earned=940 if caught else 540
		g.bonus+=earned
		g.duo.charge(g,16. if caught else 8.)
		g.recon.hp=minf(100.,g.recon.hp+(10. if caught else 5.))
		g.announced(("截获脉冲" if caught else "牵引机击落")+"    +%d    /    白鹤二号归队"%earned,2.25)
		g.sound.play("ok",-8.,1.16)
		if g.sound.spoken.size()<2:g.calls.once(g,"craneHome")
	elif outcome=="miss":
		# An optional intercept never causes an instant mission failure.
		g.recon.hp=minf(g.recon.hp,maxf(1.,g.recon.hp-LOSS))
		g.announced("白鹤二号受损    /    编队重新集结",1.9)
		g.sound.play("impact",-11.,.74)
	if outcome!="cancel":
		# Rejoin before a surviving raider starts its ordinary cast.
		g.sigil._delay=maxf(g.sigil._delay,HOME)
		for ship in g.convoy:ship.hp=g.recon.hp

func cancel(g):
	if live:_end(g,"cancel")

func shift(dt:float):
	# Applied on top of the regular transport socket each frame. Continue
	# the same recovery arc through a fast clear and the climbing fly-out.
	if not wing:return
	if not live:
		_returning+=dt
		if offset<=.0:return
	var previous:=offset
	if live:offset=smoothstep(.0,OFFSET,age)
	else:
		offset=_from*(1.-smoothstep(.0,HOME,_returning))
	var speed:=(offset-previous)/maxf(dt,.0001)
	wing.pos+=pull*offset
	wing.vel+=pull*speed
	var drift:=clampf(absf(speed)*6.,.0,1.)
	if drift>.0:
		var lean:float=clampf(speed*1.72,-.53,.53)
		var bank:=Motion.attitude(Motion.bearing(wing.vel),asin(clampf(wing.vel.normalized().y,-1.,1.)),lean)
		wing.body.basis=wing.body.basis.slerp(bank,drift)

func _pulse(g,last:float):
	var start:Vector3=_before
	if not launched:
		launched=true
		origin=source.pos
		point=origin
		start=_before.lerp(g.pos,clampf((DRAW-last)/maxf(.0001,age-last),.0,1.))
		g.sound.play("magic",-9.,.94)
	var old:=point
	point=origin.lerp(wing.pos,clampf((age-DRAW)/TRAVEL,.0,1.))
	if not g.clear_path(old,point):
		_end(g,"cancel")
		return
	var end:Vector3=start.lerp(g.pos,clampf((DRAW+TRAVEL-maxf(DRAW,last))/maxf(.0001,age-maxf(DRAW,last)),.0,1.))
	if g.human==_pilot and not g.duo.recall and g.return_t<=.0 and g.detach<=.0 and start.distance_to(end)<195.:
		# Relative segment sweep, including a fast crossing between frames.
		var delta:=old-start
		var slope:=point-end-delta
		var k:=clampf(-delta.dot(slope)/maxf(.00001,slope.length_squared()),.0,1.)
		var reach:=PILOT_RADIUS if g.human else RADIUS
		if (delta+slope*k).length_squared()<=reach*reach and g.clear_path(start.lerp(end,k),old.lerp(point,k)):
			_end(g,"block")
			return
	if age>=DRAW+TRAVEL:_end(g,"miss")

func advance(g,dt:float):
	if not live:
		shift(dt)
		if result in ["block","kill"] and _returning<.78:_light.clearance(g,_flash,wing.pos,_returning)
		return
	if not wing.alive or source.retreat or source.offline or g.down or g.escort_left<=.0:
		cancel(g)
		shift(dt)
		return
	if not source.alive:
		_end(g,"kill")
		shift(dt)
		return
	if age<=.0 and g.sigil.active:return
	var last:=age
	age+=dt
	# Let the first mirror finish, then reserve just this cast's interval.
	g.sigil._delay=maxf(.18,g.sigil._delay)
	shift(dt)
	_speak(g)
	if age>=DRAW:_pulse(g,last)
	else:point=source.pos
	_before=g.pos
	_pilot=g.human
	if live:_light.paint(g,self)

func warning(h,g):
	if not live or age<=.0 or g.map_open or g.down or g.cut or g.sigil.active:return
	_light.warning(h,g,self)
