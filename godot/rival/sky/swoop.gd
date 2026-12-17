extends RefCounted
## The chase stays local to the player. A committed spell and an opening
## both take priority over a break turn, never over the stage boundary.
const M=preload("res://air/motion.gd")
const Art=preload("res://rival/sky/plumage.gd")
var art=Art.new()
var age:=0.
var casting:=false
var start_in:=1.25
var time_left:=0.
var cast_time:=0.
var recovery:=0.
var side:=1.
var casts:=0
var counters:=0
var escapes:=0
var strikes:=0
var broken:=0
var before:=Vector3.ZERO
var was_pilot:=false
var bearing:=0.
var pitch:=0.
var bank:=0.
var speed:=0.
var turn_rate:=0.
var dodge:=0.
var rest:=0.
var phase:=0.
var close_in:=false
var live:=false
var stellar:=false
var faded:=0.
var center:=Vector3.ZERO
var aim:=Basis.IDENTITY

func mount(g,u,star:bool):
	stellar=star
	live=true
	before=g.pos
	side=-1. if star else 1.
	var nose:Vector3=u.vel.normalized() if u.vel.length_squared()>1. else -u.body.basis.z
	bearing=M.bearing(nose)
	pitch=asin(clampf(nose.y,-1.,1.))
	speed=u.vel.length()
	art.mount(g,u,star)

func clear(_g):
	art.clear()
	casting=false
	live=false

func expose(g,u,duration:float,charge:float):
	if not u.alive:return
	u.guard=.0
	u.armor_time=maxf(u.armor_time,duration)
	u.alert=.0
	dodge=.0
	recovery=duration
	u.delay=maxf(u.delay,duration)
	counters+=1
	g.duo.charge(g,charge)
	g.sound.play("ok",-8.,1.15)
	g.fx.orb(u.pos,52.,Color(.22,1.35,1.6,.85))

func hit(_g,u,magic:bool):
	if u.guard<=0.:
		dodge=.0
		u.alert=.0
		if casting:
			broken+=1
			end_cast(5.)
		return
	if not casting and rest<=.0:
		dodge=.47 if magic else .71
		side=-side
		rest=3.15

func end_cast(delay:float):
	casting=false
	faded=.5
	time_left=0.
	start_in=delay

func can_cast(g,u)->bool:
	if casting or start_in>0. or u.guard<=0. or recovery>0. or dodge>0.:return false
	if g.duo.recall or g.detach>0. or g.return_t>0. or g.sigil.active:return false
	# A single warning can last most of the opening. The slow triangle
	# gives time to move first. Still yield to a cluster or a set piece.
	if g.incoming and (not stellar or age<2.6 or g.incoming.size()>1):return false
	if g.mission==0 and g.air.rivals.live:return false
	if g.mission==1 and (g.ridge.storm.guiding or g.ridge.pulse):return false
	return g.pos.distance_squared_to(u.pos)<3700.*3700. and g.visible_contact(g.pos,u)

func launch(g,span:float):
	casting=true
	casts+=1
	cast_time=span+(.42 if g.host.difficulty==0 else 0.)
	time_left=cast_time
	was_pilot=g.human
	before=g.pos
	var forward:Vector3=g.velocity.normalized() if g.velocity.length_squared()>49. else g.front.normalized()
	aim=Basis.looking_at(forward,Vector3.UP if absf(forward.y)<.98 else Vector3.FORWARD)
	g.sound.play("magic",-8.,.78 if stellar else 1.16)

func impact_point(g,dt:float)->Vector3:
	# Evaluate the exact crossing instant. Never interpolate between
	# physically separate player positions during a return to the aircraft.
	if was_pilot!=g.human or before.distance_squared_to(g.pos)>180.*180.:return g.pos
	return before.lerp(g.pos,clampf(1.+time_left/dt,0.,1.))

func prepare(g,u,dt:float)->bool:
	if not live:return false
	if not u.alive or u.retreat or g.phase_done or g.down:
		clear(g)
		return false
	if g.cut or dt<=0.:return false
	age+=dt
	faded=maxf(.0,faded-dt)
	recovery=maxf(.0,recovery-dt)
	rest=maxf(.0,rest-dt)
	dodge=maxf(.0,dodge-dt)
	if u.guard<=0. and casting:hit(g,u,false)
	if not casting:
		start_in=maxf(0.,start_in-dt)
	if u.guard<=0. or casting:
		dodge=.0
	u.alert=dodge
	return true

func steer(g,u,dt:float,goal:Vector3,target_speed:float,agility:float):
	var open:bool=u.guard<=0. or recovery>0.
	var gap:float=u.pos.distance_to(g.pos)
	if gap>2350.:close_in=true
	elif gap<1420.:close_in=false
	var ease:float=1.-exp(-dt*5.8)
	if close_in and not casting:
		goal=g.pos+g.velocity.limit_length(290.)*1.12
		target_speed=332.
	elif open:
		goal=u.pos+M.direction(bearing)*600.+Vector3.UP*54.
		target_speed=145.
		agility=.65
	elif dodge>0.:
		goal=u.pos+M.direction(bearing+side*1.36,.44 if u.pos.y<4550. else -.36)*1130.
		target_speed=306.
		agility=2.37
	var rim:=Vector2(u.pos.x,u.pos.z).length()
	if rim>17100.:
		goal=Vector3(.0,clampf(g.pos.y,1900.,5800.),.0)
		agility=maxf(1.66,agility)
	var delta:Vector3=goal-u.pos
	var target_angle:=M.bearing(delta)
	var error:=wrapf(target_angle-bearing,-PI,PI)
	if absf(error)>3.06:error=side*PI
	turn_rate=lerpf(turn_rate,clampf(error*2.4,-agility,agility),ease)
	bearing=wrapf(bearing+turn_rate*dt,-PI,PI)
	var slope:=clampf(asin(clampf(delta.normalized().y,-1.,1.)),-.78,.78)
	var floor_y:=maxf(g.sky.water_level,0.)
	for d in [0.,198.,448.,750.]:
		var at:Vector3=u.pos+M.direction(bearing)*d
		floor_y=maxf(floor_y,g.sky.height_at(at.x,at.z))
	if not stellar:floor_y=maxf(floor_y,1370.)
	if u.pos.y<floor_y+380.:slope=maxf(slope,clampf((floor_y+425.-u.pos.y)/377.,.23,.96))
	if u.pos.y>6460.:slope=minf(slope,-.52)
	pitch=move_toward(pitch,slope,1.38*dt)
	bank=lerpf(bank,-1.15*turn_rate/maxf(agility,absf(turn_rate)),ease)
	M.fly(u,M.direction(bearing,pitch),dt,bank,199.,target_speed,absf(turn_rate)/agility,2.8,10.)
	var minimum:=maxf(g.sky.water_level,g.sky.height_at(u.pos.x,u.pos.z))+45.
	if u.pos.y<minimum:
		u.pos.y=minimum
		u.vel.y=maxf(28.,u.vel.y)
	speed=u.vel.length()
	u.body.basis=M.attitude(bearing,pitch,bank)
	g.animate_traffic(u,dt,bank,target_speed>265.)
	var intensity:=.0 if open else .28+.24*sin(age*3.1) if not casting else .48+.52*(1.-time_left/cast_time)
	art.animate(g,u,age,intensity)
