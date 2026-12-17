extends RefCounted
## The captain draws a descending halo above a living ferry. It folds
## distant fire back out to sea. Close the gap or break the focus at
## either end of the link. An uninterrupted cast releases one ordinary
## convoy projectile, still catchable by the partner or a late pulse.
const Visual=preload("res://ferry/signals.gd")
const GOLD:=Color("ffbb4d")
const SUN:=Color("ff6a47")
const CHARGE:=8.4
const REACH:=1340.
const CLOSE:=1080.
var live:=false
var age:=0.
var cooldown:=0.
var spent:=0
var stopped:=0
var released:=0
var mark:Dictionary={}
var crown:Node3D
var orbit:Node3D
var hint:=""
var goal:=Vector3.ZERO

func clear():
	live=false
	hint=""
	if is_instance_valid(crown):crown.queue_free()
	if is_instance_valid(orbit):orbit.queue_free()
	crown=null
	orbit=null

func start(g):
	var f=g.ferry
	var best:=INF
	mark={}
	for s in f.ships:
		if s.safe or s.hp<=.0:continue
		var cost:float=s.pos.distance_to(f.leader.pos)+s.hp*9.
		if cost<best:
			mark=s
			best=cost
	if not mark:return
	live=true
	age=.0
	spent+=1
	crown=Visual.hoops(f,true)
	orbit=Visual.hoops(f,true)
	goal=mark.pos+Vector3(1670.*(-1. if f.leader.pos.x>.0 else 1.),2690.,-2670.)
	g.calls.once(g,"iceHalo")
	g.sound.play("danger",-6.,.62)

func cancel(g):
	if not live:return
	g.fx.burst(orbit.position,43.)
	g.fx.burst(crown.position,80.)
	g.sound.play("switch",-5.,1.23)
	stopped+=1
	cooldown=13.
	g.bonus+=440
	g.duo.charge(g,12.)
	g.ferry.notice(g,"光轮破碎    /    船队安全   +440",2.2)
	clear()

func scale_hit(g,magic:bool,own:bool)->float:
	if not live:return 1.
	if not own:return .0
	if magic or g.pos.distance_to(g.ferry.leader.pos)<=CLOSE:
		cancel(g)
		return 1.
	return .0

func tick(g,dt:float):
	var f=g.ferry
	var ace=f.leader
	if not ace or not ace.alive or g.phase_done or g.down:
		if live:clear()
		return
	if not live:
		cooldown=maxf(0.,cooldown-dt)
		if cooldown>0. or f.prism.live or f.prism.fragments>0.:return
		if f.ace_time<5.6 and ace.hp>ace.health*.64:return
		start(g)
		if not live:return
	if mark.safe or mark.hp<=0.:
		cooldown=4.
		clear()
		return
	age+=dt
	var t:=clampf(age/CHARGE,.0,1.)
	var high:Vector3=mark.pos+Vector3.UP*(1570.-780.*smoothstep(.0,1.,t))
	crown.position=high
	crown.rotation=Vector3(PI*.5,.0,age*.55)
	crown.scale=Vector3.ONE*(.98+.28*sin(t*PI)-.64*t)
	orbit.position=ace.pos
	orbit.basis=ace.body.basis.rotated(ace.body.basis.z,-age*1.65).scaled_local(Vector3.ONE*.218)
	for i in 12:
		var a:=fposmod(age*.21+i/12.,1.)
		var b:=minf(a+.046,1.)
		var n:=Vector3.RIGHT.rotated(Vector3.UP,age*1.57+i*TAU/12.)*355.*crown.scale.x
		g.fx.streak(ace.pos.lerp(high+n,a),ace.pos.lerp(high+n,b),3.9,GOLD)
		if i%2==0:
			g.fx.streak(high+n,mark.pos+n*.25+Vector3.UP*68.,1.8+t*2.1,SUN)
	var near:bool=g.pos.distance_to(ace.pos)<REACH or g.pos.distance_to(mark.pos)<REACH
	if g.pulse>0. and near:
		cancel(g)
		return
	var counter:="飞入 1080 m 攻击金环"
	if g.human:counter="魔法命中金环"
	elif near and g.recharge<=0.:counter=("↑" if g.host.pad else "R")+"  干扰"
	hint="光轮锁船 0%d    /    %s    %.1f"%[mark.id+1,counter,CHARGE-age]
	if age>=CHARGE:
		f.bolts.append({"boat":mark.id,"age":.0,"from":high,"p":high,"prev":high})
		f.launches+=1
		released+=1
		cooldown=12.
		g.fx.burst(high,65.)
		g.sound.play("beam",-6.,.81)
		clear()
