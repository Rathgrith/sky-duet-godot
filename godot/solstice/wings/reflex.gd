extends RefCounted
## One solar exposure per guard station. The active pilot can channel the
## gathered energy back into both guards. A shot-down source cancels it.
const LENGTH:=8.4
const COMMIT:=2.36
const REACH:=2360.
const TINT:=Color("ff5130")
const SAFE:=Color("33ffde")
var used:={}
var emitter
var left:=.0
var point:=Vector3.ZERO
var origin:=Vector3.ZERO
var after:=.0
var beams:Array=[]
var returns:=0
var hits:=0
var avoided:=0
var casts:=0
var interrupted:=0

func clear():
	emitter=null
	left=.0
	after=.0
	beams.clear()

func _start(g,site,outbound=null):
	if not site or site.id in used or not site.pair:return
	var near:float=INF
	var best=null
	for actor in site.pair:
		if actor==outbound or not actor.alive or actor.retreat:continue
		var d:float=actor.pos.distance_to(g.pos)
		if d<near:
			near=d
			best=actor
	if near>5590. or not g.clear_path(g.pos,best.pos):return
	used[site.id]=true
	casts+=1
	emitter=best
	left=LENGTH
	g.calls.once(g,"sunReflect")
	g.sound.play("move",-5.,.8)

func _trace(g,clock:float):
	var shift:=origin.direction_to(point).cross(Vector3.UP).normalized()
	for sign_ in [-1.,1.]:
		var p:Vector3=origin+emitter.body.basis*Vector3(sign_*30.,5.,3.)
		var mid:Vector3=p.lerp(point,.18)+shift*sign_*132.
		g.fx.streak(p,mid,3.,TINT)
		g.fx.streak(mid,point,1.9,TINT)
		for j in 4:
			var f:=fposmod(j*.25+clock*.63,1.)
			g.fx.streak(mid.lerp(point,f),mid.lerp(point,minf(1.,f+.037)),4.2,Color("ffb858"))
	var axis:Vector3=origin.direction_to(point)
	if axis.is_zero_approx():return
	for i in 20:
		var angle:=i*TAU/20.+clock*.42
		var a:=shift.rotated(axis,angle)
		var b:=shift.rotated(axis,angle+.255)
		g.fx.streak(point+a*152.,point+b*152.,3.,TINT)
		if i%4==0:
			var r:=152.+left*33.
			g.fx.streak(point+a*r,point+a*(r+50.),4.,Color("ffb858"))

func _return(g,s,p,source):
	var site:Dictionary=p.actors[source].site
	# Clear first: a reflected hit can synchronously kill either guard.
	emitter=null
	left=.0
	returns+=1
	after=.51
	g.bonus+=600
	g.duo.charge(g,18.)
	g.sound.play("ok",-2.,1.37)
	for u in site.pair.duplicate():
		if not u.alive or not g.clear_path(g.pos,u.pos):continue
		beams.append([g.pos,u.pos,SAFE])
		g.fx.orb(u.pos,69.,SAFE)
		u.delay=maxf(u.delay,3.4)
		u.alert=.0
		g.hurt(u,86.,true)
	s.tell(g,"翼镜逆光    /    反射命中镜卫    +600",2.)

func advance(g,s,p,dt:float):
	if after>0.:
		after=maxf(0.,after-dt)
		for line in beams:g.fx.streak(line[0],line[1],after*33.,line[2])
		if after<=0.:beams.clear()
	if not emitter and not p.flare and not p.shutter.hint:_start(g,p.chosen,p.shutter.actor)
	if not emitter:return
	if not emitter.alive or emitter.retreat or not emitter in p.actors:
		interrupted+=1
		clear()
		return
	origin=emitter.pos
	var d:float=g.pos.distance_to(origin)
	if d>7400.:
		clear()
		return
	if (d<=REACH and g.pulse>0. or g.human and d<=1240. and not g.duo.recall) and g.clear_path(g.pos,origin):
		_return(g,s,p,emitter)
		return
	# Fixed prediction after the amber bracket tightens. A late turn or
	# speed change remains a valid solution when interference is recharging.
	if left>COMMIT:point=g.pos+g.velocity.limit_length(436.)*COMMIT
	left-=dt
	if left>0.:
		_trace(g,p.clock)
		return
	emitter=null
	after=.44
	beams.append([origin,point,TINT])
	g.fx.orb(point,116.,TINT)
	if g.pos.distance_to(point)<152. and g.clear_path(origin,point) and g.invulnerable<=.0:
		g.damaged(8.,"FIELD",origin)
		hits+=1
	else:
		avoided+=1
		g.duo.charge(g,4.)
