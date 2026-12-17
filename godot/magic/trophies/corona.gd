extends Node3D
## 日冕「双镜交辉」. The two heliographs forecast a crossing in space.
## Passing through the pilot's cyan mirror amplifies both arms. It never
## recentres a committed cast or turns a miss into direct target damage.
const Dial=preload("res://magic/trophies/corona/dial.gd")
const RANGE:=3600.
const RADIUS:=71.
const LOCK:=2.28
const FIRE:=[3.,3.16]
const END:=3.86
const GOLD:=Color(1.,.175,.035)
const JADE:=Color(.015,.641,1.)
const HEART:=Color("fff8d3")

var live:=false
var hits:=0
var reflected:=false
var committed:=false
var elapsed:=0.
var center:=Vector3.ZERO
var gate:=Vector3.ZERO
var normal:=Vector3.ZERO
var side:=1.
var previous:=Vector3.ZERO
var origin:=Vector3.ZERO
var basis_:Basis
var marked
var lines:Array=[]
var fired:=0
var reflected_at:=-1.
var ring
var lenses:Array=[]

func _init():
	name="SunLens"
	hide()

func clear():
	hits=0
	fired=0
	elapsed=0.
	reflected_at=-1.
	reflected=false
	committed=false
	_close()

func _close():
	live=false
	marked=null
	lines.clear()
	hide()

func begin(g)->bool:
	if live or g.down or g.cut or g.phase_done:return false
	if not g.human or g.duo.recall or g.return_t>0. or g.detach>0.:
		g.announced("切换到搭档再展开双镜",1.3)
		return false
	if not g.selection.valid(g,g.target):
		g.announced("双镜交辉    /    先选择敌人",1.3)
		return false
	if g.pos.distance_to(g.aim(g.target))>RANGE:
		g.announced("双镜交辉    /    接近至 3600 米",1.45)
		return false
	if not g.visible_contact(g.pos,g.target):
		g.announced("双镜交辉    /    光路被遮挡",1.3)
		return false
	origin=g.pos
	previous=origin
	var axis:Vector3=g.front.normalized()
	basis_=Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.982 else Vector3.BACK)
	var found:=false
	for sign_ in [1.,-1.]:
		side=sign_
		gate=origin+axis*182.+basis_.x*side*106.
		if gate.y<g.sky.height_at(gate.x,gate.z)+40. or gate.y>7115.:continue
		if g.clear_path(origin,gate):
			found=true
			break
	if not found:
		g.announced("青镜无处展开    /    转向开阔空域",1.45)
		return false
	normal=origin.direction_to(gate)
	clear()
	marked=g.target
	live=true
	_forecast(g)
	g.sound.play("magic",-6.,.77)
	return true

func _crossed(g,dt:float)->bool:
	var before:float=(previous-gate).dot(normal)
	var after:float=(g.pos-gate).dot(normal)
	if before>=0. or after<0. or previous.distance_to(g.pos)>455.:return false
	var crossed:float=-before/(after-before)
	if elapsed-dt*(1.-crossed)>LOCK:return false
	var p:=previous.lerp(g.pos,crossed)
	return p.distance_to(gate)<=RADIUS and g.clear_path(previous,p) and g.clear_path(p,gate)

# Clip the visible stroke at the same scenery the physical test uses.
func _tip(g,a:Vector3,b:Vector3)->Vector3:
	var span:=a.distance_to(b)
	var solid:float=minf(g.scenery_fraction(a,b),1.)
	var end:=a.lerp(b,solid)
	var count:=maxi(1,ceili(span*solid/65.))
	for k in count+1:
		var p:=a.lerp(end,float(k)/count)
		if p.y>=g.sky.height_at(p.x,p.z):continue
		if not k:return a
		var lo:=a.lerp(end,float(k-1)/count)
		var hi:=p
		for j in 5:
			var q:=lo.lerp(hi,.5)
			if q.y<g.sky.height_at(q.x,q.z):hi=q
			else:lo=q
		return lo
	return end

func _forecast(g):
	# Continue aiming only while the original contact is visible.
	if not g.selection.valid(g,marked) or not g.visible_contact(g.pos,marked):return
	var at:Vector3=g.aim(marked)
	var delta:Vector3=marked.vel.limit_length(385.)*minf(1.18,3.08-minf(LOCK,elapsed))
	center=at+delta
	var span:=clampf(g.pos.distance_to(center)*.248,108.,735.)
	var ray:Vector3=g.pos.direction_to(center)
	if ray.is_zero_approx():ray=-basis_.z
	var plane:=Basis.looking_at(ray,Vector3.UP if absf(ray.y)<.98 else Vector3.FORWARD)
	lines.clear()
	for sign_ in [1.,-1.]:
		var chord:Vector3=(plane.x*sign_+plane.y*.72+plane.z*.36)*span
		var a:=center+chord
		var b:=center-chord
		lines.append([a,_tip(g,a,b)])

func _strike(g,id:int):
	var a:Vector3=lines[id][0]
	var b:Vector3=_tip(g,a,lines[id][1])
	lines[id][1]=b
	g.sound.play("beam",-5.,(.87 if id==0 else 1.08)+(.17 if reflected else 0.))
	if a.distance_squared_to(b)<.1:return
	var best
	var cost:=INF
	# One contact per arm. A crossing wingman may catch a ray even if the
	# original contact has already evaded or been destroyed.
	for u in g.enemies:
		if not g.selection.valid(g,u):continue
		var p:Vector3=g.aim(u)
		var reach:float=49.+u.radius
		var q:=Geometry3D.get_closest_point_to_segment(p,a,b)
		if q.distance_squared_to(p)>reach*reach:continue
		var dist:=center.distance_squared_to(p)
		if dist>=cost or not g.visible_contact(a,u) or not g.visible_contact(g.pos,u):continue
		if not g.clear_path(a,q):continue
		best=u
		cost=dist
	if best:
		var value:float=best.hp+best.guard
		g.hurt(best,92. if reflected else 66.,true)
		if value>best.hp+best.guard:hits+=1

func advance(g,dt:float,_held:bool):
	if not live:return
	if not g.human or g.down or g.cut or g.duo.recall:
		clear()
		return
	elapsed+=dt
	if not committed:
		if not reflected and _crossed(g,dt):
			reflected=true
			reflected_at=elapsed
			g.sound.play("ok",-3.,1.37)
		_forecast(g)
		if elapsed>=LOCK:
			committed=true
			g.sound.play("pulse",-9.,1.17)
	previous=g.pos
	while live and fired<FIRE.size() and elapsed>=FIRE[fired]:
		fired+=1
		_strike(g,fired-1)
	if elapsed>=END:_close()

func hint(_g)->String:
	if not live:return ""
	if fired:return "双镜反射  ·  命中 %d"%hits if reflected else "交叉聚光  ·  命中 %d"%hits
	if committed:return "反射交点固定" if reflected else "交点固定"
	if reflected:return "穿镜成功  ·  双光强化"
	return "%s斜冲穿镜  %.1f s"%["右前" if side>0. else "左前",LOCK-elapsed]

func _rig():
	ring=Dial.new()
	add_child(ring)
	ring.build(true)
	for j in 2:
		var lens:=Dial.new()
		add_child(lens)
		lens.build(false)
		lenses.append(lens)

func _stroke(g,i:int):
	var a:Vector3=lines[i][0]
	var b:Vector3=lines[i][1]
	var near:float=clampf(g.pos.distance_to(center)/1650.,.116,1.48)
	var t:float=elapsed-FIRE[i]
	var heat:=smoothstep(.0,.33,elapsed)*(1.-smoothstep(.32,.68,t))
	var flash:=0. if t<0. else 1.-smoothstep(.075,.52,t)
	var tint:=JADE if reflected else GOLD
	var lens=lenses[i]
	lens.visible=a.distance_squared_to(b)>.1 and heat>.01
	if not lens.visible:return
	lens.orient(a,g.pos,elapsed,near*65.*heat,reflected,flash)
	g.fx._sprite(1,a,near*(86.+flash*98.),Color(tint,.56*heat),.0,.0)
	g.fx._sprite(1,a,near*(35.+flash*53.),Color(HEART,heat),3.,.0,1.,elapsed*(1. if i else -1.))
	var line:Vector3=b-a
	var edge:=line.cross(origin-center).normalized()
	var width:=near*(2.+flash*16.)
	g.fx._line(0,a,b,width*2.6,width*2.,Color(tint,(.44+flash*.31)*heat),1.32)
	g.fx._line(0,a,b,width*.46,width*.42,Color(HEART,heat*.79),1.63)
	for sign_ in [-1.,1.]:
		var span:Vector3=edge*(near*(14.+flash*49.)*sign_)
		for j in 10:
			var f:=fposmod(j*.1+elapsed*(.33+flash),1.)
			var ph:=sin(f*PI)
			var u:=a+line*f+span*ph
			var v:=a+line*minf(1.,f+.048)+span*sin(minf(1.,f+.048)*PI)
			g.fx._line(0,u,v,near*(2.3+flash*5.),.3,Color(tint,heat*ph),2.28)
	if t>.0 and t<.46 and Geometry3D.get_closest_point_to_segment(center,a,b).distance_to(center)<.1:
		g.fx._sprite(1,center,near*161.,Color(tint,flash*.36),.0,.0)
		g.fx._sprite(1,center,near*91.,Color(HEART,flash*.64),3.,.0,.62,float(i)*1.56+.74)

func render(g):
	if not live:return
	if not ring:_rig()
	show()
	var after:=elapsed-reflected_at if reflected else elapsed-LOCK
	var fade:=smoothstep(.0,.21,elapsed)*(1.-smoothstep(.0,.37,after))
	ring.visible=fade>.01 and g.pos.distance_to(gate)>18.
	if ring.visible:
		ring.orient(gate,origin,elapsed,RADIUS*fade,true,1.-smoothstep(.0,.24,after) if reflected else .0)
	if reflected and after<.72:
		for line in lines:
			var p:Vector3=line[0]
			var q:=_tip(g,gate,p)
			var u:=gate.lerp(q,smoothstep(.0,.54,after))
			g.fx._line(0,gate,u,1.4,7.,Color(JADE,1.-smoothstep(.43,.72,after)),2.)
			g.fx._sprite(1,u,39.,Color(JADE,.74),3.,.0)
	for i in lines.size():_stroke(g,i)
