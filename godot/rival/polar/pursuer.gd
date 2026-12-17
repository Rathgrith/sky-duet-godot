extends RefCounted
## The two visitors use the regular terrain lookahead and actor animation.
## There is no independent clock or input mapping on the 3D effect nodes.
const Mantle=preload("res://rival/polar/mantle.gd")
const Stage=preload("res://rival/polar/stage.gd")
var art
var fx
var clock:=0.
var wait:=2.25
var live:=false
var elapsed:=0.
var recovery:=0.
var starts:=0
var counters:=0
var escapes:=0
var grazed:=0
var hit_pause:=0.
var turn:=1.
var side:=1.
var solar:=false
var diverted:=false
var broken:=false
var retreat:=false
var previous:Vector3
var frame:Basis
var origin:Vector3

func _setup(g,u,sun:bool):
	solar=sun
	fx=Stage.new()
	g.add_child(fx)
	art=Mantle.new()
	u.body.add_child(art)
	art.build(solar)
	art.pose(u.body,.0,.0,false)
	previous=g.pos
	origin=u.pos
	side=-1. if solar else 1.
	turn=side

func clear(_g):
	if is_instance_valid(fx):fx.queue_free()
	# The airframe owns its fittings through the final shot and flyout.
	art=null
	fx=null
	live=false

func _usable(g,u)->bool:
	return not (g.down or g.cut or g.phase_done or u.retreat or not u.alive or u.offline) and is_instance_valid(u.body) and is_instance_valid(fx)

func _ready(g,u)->bool:
	if wait>0. or recovery>0. or u.guard<=.0 or g.detach>0. or g.return_t>0. or g.duo.recall:return false
	var delta:Vector3=u.pos-g.pos
	var dist:=delta.length()
	return dist<=3150. and dist>308. and g.front.dot(delta)>-.35*dist and g.visible_contact(g.pos,u)

func _heading(g)->Basis:
	var aim:Vector3=g.velocity.normalized() if not g.human and g.velocity.length_squared()>400. else g.front.normalized()
	if aim.length_squared()<.99:aim=Vector3.FORWARD
	return Basis.looking_at(aim,Vector3.FORWARD if absf(aim.y)>.97 else Vector3.UP)

func _begin(g):
	starts+=1
	live=true
	elapsed=.0
	previous=g.pos
	frame=_heading(g)
	side=-side
	broken=false
	diverted=false
	fx.show()
	g.sound.play("magic",-8.,.72 if solar else 1.36)

func _end(g,u,counter:bool,danger:bool):
	live=false
	broken=counter
	recovery=1.04
	wait=8.4 if counter else 6.15
	turn=-turn
	if counter:
		counters+=1
		if u.guard>0.:
			g.guard_breaks+=1
			u.guard=0.
			g.aegis.touch(g,u,true,true,true,null,false)
		u.armor_time=maxf(u.armor_time,7.)
		u.alert=.0
		u.delay=maxf(u.delay,3.35)
		g.duo.charge(g,18.)
		g.sound.play("ok",-7.,1.35)
	elif danger and g.invulnerable<=0. and not g.duo.recall and g.visible_contact(g.pos,u):
		grazed+=1
		g.damaged(6. if solar else 5.,"ECLIPSE" if solar else "ICE",u.pos)
	else:
		escapes+=1
		g.sound.play("move",-12.,1.03)

func _fly(g,u,dt:float):
	if fx and not fx.visible:fx.show()
	clock+=dt
	wait-=dt
	recovery=maxf(0.,recovery-dt)
	hit_pause=maxf(0.,hit_pause-dt)
	var heading:Vector3=g.planar(g.front)
	var wing:=heading.cross(Vector3.UP)
	var offset:Vector3=u.pos-g.pos
	var range_:float=offset.length()
	var exposed:bool=u.guard<=0. or broken and recovery>0.
	var cruise:=122. if exposed else 176. if live else 222.
	var rate:=.76 if exposed else 1.53 if solar else 1.87
	var swing:=clock*(.51 if solar else .63)
	# PETREL banks into a broad S-turn. HELIOS trades altitude for speed
	# as he crosses the sun. They stay within a close partner's reach.
	var flank:=sin(swing)*(.52 if live else .87)
	var climb:=cos(swing)*425. if solar else sin(2.*swing)*101.
	var aim:Vector3=g.pos+heading*(615.+173.*sin(.6*swing))+wing*turn*(216.+635.*flank)
	aim.y=clampf(g.pos.y+climb+84.,320.,6410.)
	if range_>1420.:
		cruise=lerpf(245.,322.,smoothstep(1420.,2480.,range_))
		aim=g.pos+g.velocity*1.9
	elif hit_pause>0. and not exposed:
		aim+=wing*turn*730.+Vector3.UP*(369. if solar else 141.)
		cruise+=53.
		rate=2.39
	elif range_<255. and not exposed:
		aim+=wing*turn*467.+Vector3.UP*83.
	# Hysteresis brings an outward chase back before the combat perimeter.
	var radius:=Vector2(u.pos.x,u.pos.z).length()
	if radius>16400.:retreat=true
	elif radius<14800.:retreat=false
	if retreat:aim=Vector3(0.,2130.,0.)
	g.steer_plane(u,aim,dt,cruise,rate)
	art.pose(u.body,clock,elapsed if live else .0,exposed)

func hit(g,u,magic:bool):
	if not _usable(g,u):return
	if u.guard<=.0:
		if live:
			live=false
			wait=6.15
			fx.hide()
		return
	if not live and hit_pause<=0.:
		turn=-turn
		hit_pause=.82 if magic else .57

func _idle(g,u)->String:
	if recovery>0.:
		if broken:return "反转成功 · 趁机追击" if solar else "穿隙破冰 · 趁机追击"
		return "光环已散" if solar else "冰翼已碎"
	if u.guard<=0.:return "切换搭档攻击本体" if not g.human else "架势已破 · 近身追击"
	return "日蚀 · 切换形态反射" if solar else "冰翼 · 穿过绿色缺口"
