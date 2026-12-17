extends RefCounted
## A single, optional interception along the final rescue leg. The real
## balloon remains collectable even if both hooks miss or the hunter flees.
const M=preload("res://air/motion.gd")
const Fisher=preload("res://ferry/chorus/fisher.gd")
const Art=preload("res://ferry/chorus/line.gd")
const WARM:=Color("ffc455")
const TRACE:=3.75
const WAIT:=1.72
const REEL:=3.05
const WINDOW:=2.25
const RADIUS:=1250.
const TOUCH:=410.
const ADVANTAGE:=3410.
enum Phase{DORMANT,WATCH,INBOUND,ARM,CAST,CATCH,TURN,FREE,DOWN,LOST,OUT}
var phase:=Phase.DORMANT
var actor
var elapsed:=.0
var age:=.0
var side:=1.
var passes:=0
var point:=Vector3.ZERO
var target:=Vector3.ZERO
var hook:=Vector3.ZERO
var origin:=Vector3.ZERO
var aim:=Vector3.ZERO
var success:=false
var reach:=false
var solo:=false
var cruise:=.0
var slide:=Vector3.ZERO
var retreat_time:=.0
var last_offset:=Vector3.ZERO
var award:=0
var source:=Vector3.ZERO
var intro_pose:=Transform3D.IDENTITY

func alive()->bool:
	return actor!=null and actor.alive and not actor.retreat and phase in [Phase.ARM,Phase.CAST,Phase.CATCH,Phase.TURN]

func _start(state:int):
	phase=state
	age=.0

func watch():
	_start(Phase.WATCH)

func _site(v)->Vector3:
	return v.sites[v.lift_id].pos

func _warn(g,v):
	var dest:=_site(v)
	var along:Vector3=g.planar(dest-g.pos)
	side=1. if dest.x<0. else -1.
	point=g.pos+along*clampf(g.pos.distance_to(dest)*.48,2120.,4640.)+along.cross(Vector3.UP)*1510.*side
	point.y=clampf(g.pos.y+435.,1660.,4850.)
	point.y=maxf(point.y,g.sky.height_at(point.x,point.z)+584.)
	_start(Phase.INBOUND)
	g.calls.once(g,"osTrace")
	g.sound.play("move",-9.,.91)

func launch(g,v,at:Vector3,exercise:=false):
	solo=exercise
	actor=g.new_unit("BANDIT",at,4,false,0)
	actor.name_="OSPREY 01"
	actor.radius=32.
	actor.hp=[278.,336.,395.][g.host.difficulty]
	actor.health=actor.hp
	actor.armor=124.
	actor.guard=actor.armor
	actor.value=1350
	actor.important=true
	actor.raider=true
	actor.body.set_meta("sigil_kind","")
	var heading:=M.bearing(g.pos-at)
	M.enter(actor,heading,-.025,192.,heading,int(side),1)
	Fisher.display(actor,.0,.0)
	intro_pose=actor.body.transform
	point=at
	target=_site(v)
	_start(Phase.ARM)
	if solo:return
	if g.sound.available("osHello"):g.sound.spoken.push_front("osHello")
	g.calls.seen["osHello"]=true
	g.sound.play("danger",-11.,1.18)
	if g.host.highlights:g.movie("polar",2.64,at,"OSPREY")

func cinematic(g,t:float):
	var k:=smoothstep(.0,1.,t)
	var frame:=intro_pose.basis
	var center:=intro_pose.origin
	Fisher.display(actor,t*2.64,smoothstep(.18,.81,t))
	var yaw:=lerpf(-.36,1.85,k)*side
	var offset:=Vector3(sin(yaw),.35+.24*sin(t*PI),-cos(yaw))
	g.cam.position=center+frame*offset*lerpf(109.,69.,k)
	g.cam.look_at(center+frame*Vector3(0.,.0,-6.+12.*t),frame.y)
	g.cam.fov=43.
	for s in [-1.,1.]:
		var p:Vector3=intro_pose*(Fisher.SOCKET*Vector3(s,1.,1.))
		g.fx.streak(p,p+frame.z*540.,.52,WARM)

func fly(g,v,dt:float):
	var amount:=0.
	match phase:
		Phase.ARM:amount=smoothstep(.0,WAIT,age)
		Phase.CAST,Phase.CATCH:amount=1.
		Phase.TURN:amount=1.-smoothstep(.0,2.,age)
	Fisher.display(actor,elapsed,amount)
	var d:Vector3=g.planar(_site(v)-g.pos)
	var lateral:=d.cross(Vector3.UP)*side
	var dest:Vector3
	match phase:
		Phase.TURN:dest=g.pos+g.planar(g.front)*1950.-lateral*1520.
		Phase.CAST,Phase.CATCH:dest=g.pos+d*470.+lateral*1530.
		_:dest=g.pos+d*70.+lateral*910.
	dest.y=maxf(clampf(g.pos.y+310.+265.*cos(elapsed*.79),1250.,5350.),g.sky.height_at(dest.x,dest.z)+545.)
	g.ferry._turn(g,actor,dest,dt,282. if phase==Phase.TURN else 207.,1.46)

func _peel(g):
	if not actor or not actor.alive:return
	actor.retreat=true
	actor.raider=false
	if g.target==actor:
		g.target=null
		g.selection.pinned=null
		g.lock=.0
		g.scan=.0
		g.duo.focus(null)

func _clean(g):
	if not actor or not actor.alive:return
	actor.last_position=actor.pos
	actor.alive=false
	g.enemies.erase(actor)
	if is_instance_valid(actor.body):actor.body.queue_free()

func tick_exit(g,dt:float):
	if not actor or not actor.alive or not actor.retreat:return
	retreat_time+=dt
	if retreat_time>=4.5:_clean(g)

func _retire_radio(g):
	for key in ["osTrace","osHello","osPull","osMiss","osDown"]:
		g.sound.spoken.erase(key)

func pickup(g):
	_retire_radio(g)
	if phase!=Phase.DORMANT:_start(Phase.OUT)
	_peel(g)
	if success:g.calls.once(g,"osSafe")

func _finish(g,v,stage:int):
	_start(stage)
	reach=false
	_retire_radio(g)
	if stage==Phase.DOWN:
		g.calls.once(g,"osDown")
		g.ferry.notice(g,"鱼鹰已坠毁    /    靠近橙色气囊接人",3.)
	elif stage==Phase.LOST:
		g.calls.once(g,"osMiss")
		g.ferry.notice(g,"鱼鹰脱离    /    接近橙色气囊",3.)
	elif stage==Phase.FREE:
		success=true
		award=1650
		g.bonus+=award
		g.duo.charge(g,20.)
		g.recharge=0.
		g.sound.play("magic",-6.,1.11)
		g.sound.play("ok",-8.,1.27)
		g.fx.burst(hook,45.)
		g.calls.once(g,"osFree"+g.host.partner())
		g.ferry.notice(g,"反夺牵引索    +1650    /    气囊正向船队滑行",4.)
		source=hook
		var shift:Vector3=g.planar(v.boat(g,v.lift_origin)-v.lift_origin)
		slide=shift*minf(ADVANTAGE,v.lift_origin.distance_to(v.boat(g,v.lift_origin))*.38)
	_peel(g)

func _throw(g):
	passes+=1
	_start(Phase.CAST)
	origin=actor.body.global_transform*(Fisher.SOCKET*Vector3(side,1.,1.))
	hook=origin
	aim=g.pos
	g.sound.play("move",-10.,1.43)
	if passes==1:g.calls.once(g,"osPull")

func _close(g,v):
	var clip:bool=hook.distance_to(g.pos)<=228. and g.clear_path(g.pos,hook)
	if clip and not g.duo.recall and g.return_t<=0. and g.detach<=0.:
		g.damaged(6.,"FIELD",hook)
	g.sound.play("move",-12.,.69)
	if passes>=2:
		_finish(g,v,Phase.LOST)
		return
	side*=-1.
	_start(Phase.TURN)

func _cast(g,v):
	var t:=minf(1.,age/REEL)
	aim=g.pos+g.velocity.limit_length(390.)*1.85
	var axis:Vector3=g.planar(g.front)
	var extra:Vector3=axis*840.+Vector3.UP*60.
	var middle:Vector3=(origin+aim)*.5+Vector3.UP*790.+axis.cross(Vector3.UP)*side*460.
	hook=origin.bezier_interpolate(middle,aim+extra*1.9,aim+extra,t)
	hook.y=maxf(hook.y,g.sky.height_at(hook.x,hook.z)+185.)
	if age>=REEL:
		origin=hook
		last_offset=hook-g.pos
		_start(Phase.CATCH)
		g.sound.play("ok",-9.,1.44)
		_catch(g,v,.0)

func _catch(g,v,dt:float):
	var t:=minf(1.,age/WINDOW)
	hook=origin.lerp(aim,t)
	hook.y=maxf(hook.y,g.sky.height_at(hook.x,hook.z)+106.)
	var delta:Vector3=hook-g.pos
	var nearest:Vector3=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,last_offset,delta) if dt>0. and last_offset.distance_to(delta)<420. else delta
	last_offset=delta
	reach=nearest.length()<=RADIUS and g.clear_path(g.pos,hook)
	if reach and (g.pulse>0. or g.human and not g.duo.recall and nearest.length()<=TOUCH):
		_finish(g,v,Phase.FREE)
		return
	if age>=WINDOW:_close(g,v)

func advance(g,v,dt:float):
	if phase in [Phase.DORMANT,Phase.OUT,Phase.LOST,Phase.DOWN]:return
	age+=dt
	elapsed+=dt
	target=_site(v)+Vector3.UP*94.
	if phase==Phase.WATCH:
		if g.sound.duration<=0. and g.sound.spoken.is_empty():_warn(g,v)
		return
	if phase==Phase.INBOUND:
		if age>=TRACE and g.sound.current!="osTrace" and not "osTrace" in g.sound.spoken:
			launch(g,v,point)
		else:Art.glint(g,point,age)
		return
	if phase==Phase.FREE:
		cruise+=dt
		if age<1.4:Art.rush(g,source,target,age)
		return
	if not actor.alive:
		_finish(g,v,Phase.DOWN)
		return
	if phase==Phase.ARM and age>=WAIT:_throw(g)
	elif phase==Phase.TURN and age>=5.5:_throw(g)
	if phase==Phase.CAST:_cast(g,v)
	elif phase==Phase.CATCH:_catch(g,v,dt)
	if alive():Art.draw(g,self)

func drift(g,base:Vector3)->Vector3:
	if not success:return base
	var t:=smoothstep(.0,12.,cruise)
	var p:=base+slide*t
	p.y=maxf(p.y,g.sky.height_at(p.x,p.z)+190.)
	return p

func hint(g)->String:
	var action:="↑" if g.host.pad else "R"
	match phase:
		Phase.INBOUND:return "UNKNOWN    /    正在靠近救援气囊"
		Phase.ARM,Phase.TURN:return "鱼鹰   /   等钩子变青再干扰，或直接击落"
		Phase.CAST:
			if g.human:return "金钩接近    /    变青后贴近夺回"
			return "金钩接近    %.1f   /   准备按 %s 干扰"%[maxf(.0,REEL-age),action]
		Phase.CATCH:
			if not reach:return "靠近青钩    /    1250 m 内干扰"
			if g.human:return "贴近青钩  410 m    /    或按 "+action+" 夺取"
			if g.recharge>.0:return "干扰冷却    /    切换搭档贴近青钩"
			return "现在按 "+action+" 反夺牵引索    %.1f"%maxf(0.,WINDOW-age)
	return ""
