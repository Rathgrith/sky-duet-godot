extends RefCounted
## Corona tears open the two repaired heliographs. Four shards project
## two crossing chords. The warning and the actual strike share geometry.
const Art=preload("res://solstice/mirage/glass.gd")
const SUN=Color("ff6731")
const JADE=Color("5affef")
const WINDUP:=7.4
const RADIUS:=106.
var live:=false
var cycle:=0
var reversed:=0
var hits:=0
var traversed:=0
var target:=Vector3.ZERO
var core:=Vector3.ZERO
var lines:Array=[]
var lenses:Array=[]
var left:=.0
var previous:=Vector3.ZERO
var grace:=0.
var talk:=false
var flashing:=.0
var flash_points:PackedVector3Array=[]
var echo:=false

func _glass(s,at:Vector3,aim:Vector3,good:bool,scale_:float):
	var body:=Art.lens()
	s.add_child(body)
	body.position=at
	body.look_at(aim,Vector3.UP)
	body.scale=Vector3.ONE*scale_
	var lens={"core":body,"turn":.0,"hue":1. if good else .0}
	Art.spin(lens,.0)
	lenses.append(lens)

func _start(g,s):
	var u=s.leader
	cycle+=1
	live=true
	left=WINDUP
	previous=g.pos
	var forward:Vector3=g.front.slide(Vector3.UP).normalized()
	if forward.is_zero_approx():forward=Vector3.FORWARD
	var right:=forward.cross(Vector3.UP)
	# The two beams are frozen relative to the ground. Climb over, dive
	# below, or fly through the off-centre receiver for an actual reversal.
	var pace:float=clampf(g.velocity.length(),145.,339.)
	target=g.pos+forward*pace*WINDUP
	target.y=clampf(g.pos.y+g.velocity.y*1.4,g.sky.height_at(target.x,target.z)+525.,6040.)
	var side:=1. if cycle==1 else -1.
	if Vector2(target.x,target.z).length()>10800. and right.dot(target)*side>0.:side=-side
	core=target+right*side*620.-forward*390.+Vector3.UP*105.
	if g.human:core=g.pos+forward*675.+right*side*425.
	core.y=clampf(core.y,g.sky.height_at(core.x,core.z)+520.,6250.)
	_glass(s,core,g.pos,true,.84)
	for sign_ in [-1.,1.]:
		var ray:Vector3=(right*sign_+forward).normalized()*2140.
		var a:=target-ray
		var b:=target+ray
		lines.append([a,b])
		_glass(s,a,target,false,.36)
		_glass(s,b,target,false,.36)
	# Corona emerges at the other end of the reflected lane, already
	# turning in. Its health, posture, lockability and marks are retained.
	var old:Vector3=u.pos
	var path:Vector3=target+forward*5180.+right*(-side*3850.)
	if Vector2(path.x,path.z).length()>12850.:
		var inward:=Vector3(-target.x,0.,-target.z).normalized()
		path=target+inward.rotated(Vector3.UP,.48*side)*7620.
	path.y=clampf(target.y+690.*side,2070.,5200.)
	s.field.escape(g,old)
	u.pos=path
	u.vel=path.direction_to(g.pos)*274.
	u.body.basis=Basis.looking_at(u.vel.normalized(),Vector3.UP)
	u.alert=.0
	u.delay=1.8
	g.fx.orb(path,109.,SUN)
	g.fx.streak(old,path,7.,SUN)
	g.lock=0.
	g.flourish.begin(g,3,u,cycle==1)
	if cycle==1 and g.calls.once(g,"sunCross"):
		# Preserve the active line, but give the counter instruction priority.
		g.sound.spoken.erase("sunCross")
		g.sound.spoken.push_front("sunCross")
	g.sound.play("move",-2.,.69)
	s.tell(g,"交叉聚光    /    穿青镜反击或避开橙线",4.)

func _pulse(g,s,back:bool):
	var u=s.leader
	echo=back
	flashing=.58
	flash_points.clear()
	if back:
		if not g.flourish.counter(g,3,u):g.calls.once(g,"sunReverse")
		g.cards.mark(g,u,3)
		reversed+=1
		g.sound.play("ok",-2.,1.28)
		g.bonus+=870
		g.duo.charge(g,21.)
		flash_points.append_array([core,u.pos])
		g.fx.orb(u.pos,116.,JADE)
		s.field.pickup(g,core)
	else:
		var touched:=false
		for beam in lines:
			flash_points.append_array([beam[0],beam[1]])
			var at:Vector3=Geometry3D.get_closest_point_to_segment(g.pos,beam[0],beam[1])
			if at.distance_to(g.pos)<RADIUS and g.clear_path(beam[0],at):touched=true
		if touched and g.invulnerable<=0.:
			g.damaged(16.,"FIELD",target)
			hits+=1
		else:
			g.duo.charge(g,6.)
			traversed+=1
		g.fx.orb(target,111.,SUN)
		g.sound.play("impact",-7.,.69)
	grace=4.8
	_end(s)
	if back and u.alive and not g.down:
		# Use ordinary combat damage so one successful return can actually
		# end the duel and still award the normal kill and wing records.
		g.hurt(u,114. if s.taken==4 else 88.,true)
		if u.alive:s.tell(g,"光路反转    /    反射命中日冕    +870",2.6)

func _end(s):
	if s.route.has("reverse"):s.cancel_route()
	live=false
	for item in lenses:
		if is_instance_valid(item.core):item.core.queue_free()
	lenses.clear()
	lines.clear()
	left=.0

func clear(s):
	flashing=.0
	flash_points.clear()
	_end(s)

func _trace(g):
	for ray in lines:
		var a:Vector3=ray[0]
		var b:Vector3=ray[1]
		g.fx.streak(a,b,3.6,Color(SUN,.79))
		for dir in [-1.,1.]:
			var edge:Vector3=Vector3.UP.cross(a.direction_to(b))*RADIUS*dir
			g.fx.streak(a+edge,b+edge,1.8,Color(SUN,.6))
			for i in 5:
				var f:=fposmod(-left*.42+i*.2,1.)
				var p:=a if dir<0. else b
				g.fx.streak(p.lerp(target,f),p.lerp(target,minf(1.,f+.067)),7.,SUN)
	var center:Vector3=target
	for i in 16:
		var v:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.+left*.24)
		var r:=RADIUS+left*120.
		g.fx.streak(center+v*r,center+v*(r+56.),6.,SUN)

func advance(g,s,dt:float):
	var u=s.leader
	if not s.released or not u or not u.alive or g.down or g.cut:return
	if flashing>0.:
		flashing=maxf(0.,flashing-dt)
		for i in range(0,flash_points.size(),2):
			g.fx.streak(flash_points[i],flash_points[i+1],flashing*164.,JADE if echo else SUN)
	grace=maxf(.0,grace-dt)
	if not live:
		var threshold:=.79 if cycle==0 else .36
		if cycle>=2 or grace>0. or s.halo.live or u.hp>u.health*threshold:return
		if g.duo.recall or g.detach>0. or g.return_t>0. or s.taken<3:return
		_start(g,s)
	if not talk and left<4.65:
		talk=true
		g.flourish.callout(g,3,u)
	left-=dt
	for lens in lenses:Art.spin(lens,dt)
	_trace(g)
	var at:Vector3=Geometry3D.get_closest_point_to_segment(core,previous,g.pos) if previous.distance_to(g.pos)<500. else g.pos
	var range_:=875. if g.human else 334.
	if at.distance_to(core)<=range_ and g.clear_path(g.pos,core):
		_pulse(g,s,true)
	elif left<=0.:_pulse(g,s,false)
	previous=g.pos
