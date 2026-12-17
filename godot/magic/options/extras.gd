extends RefCounted
## Optional aircraft spells. State is local to one sortie. No Node,
## camera or timer survives a cut, and all durations use simulation time.
const NAMES:=["七曜扇","霜痕","雷网","花葬","星巡猎团","轨道星雨","长夜彗星","月蚀涡流"]
const NOTES:=["沿机翼展开七刃，滚转调整扇面，无制导","飞行铺设冰痕，再按引爆，最多保留 4.5 秒","首击落在标记处，邻近目标可接力五次","定点延时绽放，再按提前引爆，威力降低",
	"追击四机，末段直飞，目标丢失可转移一次","按住用机头移动落点，松开沿航向落下五星","穿透直线上的五个目标，提前锁死方向","吸引附近机群，再按提前收束引爆"]
const CODES:=["FAN","RIM","ARC","BLM","HNT","ORB","CMT","VTX"]
const COOLDOWNS:=[6.4,9.,10.,11.,15.,14.,17.,16.]
const FROST:=Color(.15,.73,1.)
const MIRROR:=Color(.4,1.,.88)
const VIOLET:=Color(.56,.27,1.)
const ROSE:=Color(1.,.14,.39)
const AMBER:=Color(1.,.62,.14)
const HOPS:=[148.,122.,106.,86.,68.]
const PETAL_RADIUS:=335.
const BLOOM:=1.04
var arsenal:=preload("res://magic/options/arsenal.gd").new()
var path:Array[Vector3]=[]
var blades:Array=[]
var exploded:=false
var _bloom_gain:=1.
var anchor:=Vector3.ZERO
var _seen:Dictionary={}
var _arcs:Array=[]
var _seed
var _center:=Vector3.ZERO
var _frame:=Basis.IDENTITY
var _age:=0.
var _mode:=0
var _count:=0
var _next:=0.
var _chapter:=-1

func clear()->void:
	arsenal.clear()
	_mode=0
	_seed=null
	_age=0.
	_count=0
	_next=0.
	path.clear()
	blades.clear()
	exploded=false
	_bloom_gain=1.
	_arcs.clear()
	_seen.clear()

func self_cast(g)->bool:
	return g.host.sp_mode in [3,4,8]

func _live(u)->bool:
	return u and u.alive and not u.offline and not u.retreat and not u.friend

# Prefer the selected contact. Only check occlusion on candidates that
# improve the current choice, especially above the crowded valley.
func _pick(g,source:Vector3,reach:float,arc:float,prefer:bool):
	var nearest
	var best:=reach*reach
	if prefer and _live(g.target) and g.target in g.enemies:
		var chosen:Vector3=g.aim(g.target)-source
		if chosen.length_squared()<=best and chosen.dot(g.front)>=arc*chosen.length() and g.visible_contact(source,g.target):
			return g.target
	for u in g.enemies:
		if not _live(u) or _seen.has(u) or prefer and u==g.target:continue
		var delta:Vector3=g.aim(u)-source
		var r:=delta.length_squared()
		if r>best:continue
		if arc> -1. and delta.dot(g.front)<arc*sqrt(r):continue
		if not g.visible_contact(source,u):continue
		best=r
		nearest=u
	return nearest

func candidates(g)->Array:
	if self_cast(g) or g.human or g.duo.recall or g.phase_done or g.cut:return []
	if g.host.sp_mode>=7:return arsenal.candidates(self,g)
	var u=_pick(g,g.pos,2580. if g.host.sp_mode==6 else 2150.,.66,true)
	return [u] if u else []

func cast(g,units:Array)->void:
	clear()
	if not units and not self_cast(g):return
	_mode=g.host.sp_mode
	_chapter=g.phase
	_frame=g.hero.basis.orthonormalized()
	_center=g.pos
	if _mode>=7:
		arsenal.cast(self,g,units)
		return
	match _mode:
		3:
			for i in range(-3,4):
				var dir:Vector3=g.front.rotated(_frame.y,i*.081)
				blades.append({"pos":g.pos+dir*7.,"dir":dir})
			g.sound.play("switch",-9.,1.3)
		4:
			path.append(g.pos)
			g.sound.play("pulse",-10,.68)
		5:
			_seed=units[0]
			anchor=g.aim(_seed)
			_next=.39
			g.sound.play("beam",-14,1.31)
		6:
			var u=units[0]
			_center=g.aim(u)
			# A grounded blossom lies on the hillside. The airborne seal
			# faces the caster and stays put even if the contact moves.
			if not u.air:_frame=Basis(Vector3.RIGHT,-PI*.5)
			g.sound.play("magic",-11,.76)

func tick(g,dt:float)->void:
	if not _mode:return
	if g.down or g.cut or g.phase_done or _chapter!=g.phase or _mode!=g.host.sp_mode:
		clear()
		return
	_age+=dt
	if _mode>=7:
		arsenal.tick(self,g,dt)
		return
	match _mode:
		3:_fan(g,dt)
		4:_winter(g)
		5:_storm(g)
		6:_blossom(g)
	if _mode and _arcs:_draw_arcs(g)
	if _mode and _age>[1.61,5.1,1.53,2.15][_mode-3]:clear()

func _rim(fx,p:Vector3,b:Basis,r:float,angle:float,extent:float,steps:int,w:float,c:Color):
	var tip:=p+b.x*(cos(angle)*r)+b.y*(sin(angle)*r)
	for i in range(1,steps+1):
		var a:=angle+extent*i/steps
		var end:=p+b.x*(cos(a)*r)+b.y*(sin(a)*r)
		fx._line(0,tip,end,w,w,c,2.25)
		tip=end

func _star(fx,p:Vector3,r:float,c:Color,alpha:float,rotation:float):
	fx._sprite(1,p,r,Color(c,alpha),3.,3.,1.,rotation,1.74)

# Thin kite facets sit in the cast plane. Their white core contracts
# before the coloured frame so they stay legible against bright clouds.
func _gem(fx,p:Vector3,axis:Vector3,side:Vector3,ink:Color,glow:float):
	var w:=axis.length()*.062
	for sign_ in [-1.,1.]:
		var point:Vector3=p+side*sign_
		fx._line(0,p-axis,point,w,w*1.4,Color(ink,glow),2.7)
		fx._line(0,p+axis,point,w,w*1.4,Color(ink,glow),2.7)
	fx._line(0,p+axis*.59,p-axis*.59,w*3.,w*3.,Color(ink,.8*glow),2.8)

func _arc(start:Vector3,end:Vector3,ink:Color,wide:float):
	_arcs.append([_age,start,end,ink,wide])

func _draw_arcs(g):
	for i in range(_arcs.size()-1,-1,-1):
		var pulse:Array=_arcs[i]
		var t:float=(_age-pulse[0])/.39
		if t>=1.:
			_arcs.remove_at(i)
			continue
		var c:Color=pulse[3]
		var width:float=pulse[4]*(.6+.4*(1.-t))
		var a:Vector3=pulse[1]
		var b:Vector3=pulse[2]
		var from:=a
		var swell:=minf(a.distance_to(b)*.061,36.)
		var offset:float=pulse[0]*47.+(floor(t*6.) if g.host.hud_shake else 0.)
		var fade:float=(1.-t)*(1.-t)
		for j in range(1,17):
			var k:=j/16.
			var wiggle:Vector3=_frame.x*sin(offset+j*2.13+j*j*.31)+_frame.y*cos(offset*.71-j*3.85+j*j*.51)
			var to:=a.lerp(b,k)+swell*sin(k*PI)*wiggle
			g.fx._line(0,from,to,width*3.8,width*3.8,Color(c,fade*.38),2.1)
			g.fx._line(0,from,to,width,width,Color(.8,.94,1.,fade),2.9)
			if g.host.quality and _mode==5 and j in [4,10,13]:
				var fork:Vector3=to+wiggle*swell*.66+(b-a)*.045
				var tip:Vector3=fork+(b-a)*.102+_frame.x*swell*cos(j*1.7)
				g.fx._line(0,to,fork,width*.97,width*.52,Color(c,fade),3.7)
				g.fx._line(0,fork,tip,width*.52,width*.13,Color(c,fade),3.2)
			from=to
		_star(g.fx,b,width*31.,c,fade,t*2.)
		g.fx._sprite(1,b,width*(6.+44.*t),Color(c,.43*fade),5.,2.)

# Seven blades follow the aircraft's bank at cast time. Each trajectory
# stops at the first contact or occluder and never turns after release.
func _fan(g,dt:float):
	var stroke:float=1230.*dt
	for i in range(blades.size()-1,-1,-1):
		var v=blades[i]
		var p:Vector3=v.pos
		var tip:Vector3=p+v.dir*stroke
		var victim
		var nearest:=INF
		for u in g.enemies:
			if not _live(u):continue
			var center:Vector3=g.aim(u)
			var point:=Geometry3D.get_closest_point_to_segment(center,p,tip)
			var dist:float=point.distance_squared_to(p)
			if dist>=nearest or point.distance_squared_to(center)>pow(20.+u.radius,2.):continue
			if not g.visible_contact(p,u):continue
			victim=u
			nearest=dist
		if victim:
			var center:Vector3=g.aim(victim)
			var power:=44. if _seen.has(victim) else 107.
			_seen[victim]=true
			_count+=1
			blades.remove_at(i)
			g.fx.burst(center,7.)
			g.hurt(victim,power,false,true,false,false,false,center)
			if not _mode or g.cut:return
			continue
		if not g.clear_path(p,tip) or _age>=1.57:
			blades.remove_at(i)
			continue
		v.pos=tip
		var wide:Vector3=_frame.y.rotated(v.dir,_age*12.+i)*11.
		_gem(g.fx,tip,v.dir*20.,wide,MIRROR,1.)
		_star(g.fx,tip,14.,MIRROR,.77,_age)
		g.fx._line(0,tip,tip-v.dir*minf(158.,_age*1220.),3.,.11,Color(MIRROR,.88),2.5)
	if not blades:
		if not _count:_miss(g)
		clear()

func _miss(g):
	g.feedback="MISSED"
	g.hit_time=.6

func trigger(g)->bool:
	if _mode==4 and _age>=.19 and not exploded:
		_end_ice(g)
		return true
	if _mode==6 and _age>=.21 and _age<BLOOM:
		_bloom_gain=clampf(_age/BLOOM,.42,1.)
		_age=BLOOM
		return true
	if _mode==10 and _age>=.43 and _age<arsenal.FALL:
		_age=arsenal.FALL
		return true
	return false

func status()->String:
	if _mode==4 and not exploded:return "引爆 %.1f"%maxf(.0,4.5-_age)
	if _mode==6 and _age<BLOOM:return "早爆 %d%%"%roundi(100.*_age/BLOOM)
	if _mode==8 and not arsenal.fired:return "松开"
	if _mode==9 and _age<arsenal.NOVA:return "蓄力"
	if _mode==10 and _age<arsenal.FALL:return "收束"
	return ""

func _end_ice(g):
	if exploded:return
	exploded=true
	_next=_age
	g.sound.play("pulse",-7.,1.22)
	for point in path:g.fx.burst(point,13.)
	# A contact can touch multiple segments but only scores one hit.
	for u in g.enemies.duplicate():
		if not _live(u):continue
		var target:Vector3=g.aim(u)
		var close:=INF
		var from:Vector3=path[0]
		for i in range(path.size()):
			var foot:Vector3=path[i] if not i else Geometry3D.get_closest_point_to_segment(target,path[i-1],path[i])
			var d:=target.distance_squared_to(foot)
			if d<close:
				close=d
				from=foot
		if close>pow(232.+u.radius,2.) or not g.visible_contact(from,u):continue
		_count+=1
		_arc(from,target,FROST,2.45)
		g.hurt(u,232.-91.*smoothstep(62.,238.,sqrt(close)),false,true,false,false,false,target)
		if not _mode or g.cut:return
	if not _count:_miss(g)

func _winter(g):
	if not exploded:
		if g.pos.distance_squared_to(path[-1])>64.*64. and path.size()<40 and g.clear_path(path[-1],g.pos):path.append(g.pos)
		if _age>=4.5 or g.human:_end_ice(g)
	if not _mode or g.cut:return
	var glow:=1.-smoothstep(.0,.44,_age-_next) if exploded else 1.
	for i in path.size():
		var c:Vector3=path[i]
		var angle:=i*1.23+_age
		var col:=FROST.lerp(AMBER,smoothstep(3.55,4.48,_age))
		_star(g.fx,c,21.,col,glow,angle)
		if i:g.fx._line(0,path[i-1],c,2.,2.,Color(col,glow*.83),2.)
		if i%3==0:
			for j in 6:
				var edge:=_frame.x.rotated(_frame.z,angle+j*TAU/6.)
				_gem(g.fx,c+edge*18.,edge*9.,edge.cross(_frame.z)*3.,col,glow)
			_rim(g.fx,c,_frame,232.,angle,TAU,28,1.,Color(col,glow*.45))
	if exploded and glow<=0.:clear()

func _storm(g):
	# Each beat searches afresh. A downed aircraft cannot receive another
	# hop and a ridge between the two contacts interrupts propagation.
	if _count==0 and is_finite(_next):
		_rim(g.fx,anchor,_frame,46.,_age*6.,TAU,24,2.,VIOLET)
		if _age>=_next and _live(_seed) and g.aim(_seed).distance_to(anchor)>_seed.radius+34.:
			_arc(anchor+Vector3.UP*541.,anchor,VIOLET,2.4)
			_next=INF
			_miss(g)
	while _next<=_age and _count<HOPS.size():
		var u=_seed if _count==0 else _pick(g,_center,726.,-1.,false)
		if not _live(u) or not g.visible_contact(_center,u):
			_next=INF
			break
		var point:Vector3=g.aim(u)
		if not _count:
			_arc(point+Vector3(75.,815.,-54.),point,VIOLET,3.5)
			_arc(g.pos+g.front*17.,point,VIOLET,.87)
		else:_arc(_center,point,VIOLET,2.32)
		_center=point+Vector3.UP*(0. if u.air else maxf(17.,u.radius))
		_seen[u]=true
		var damage:float=HOPS[_count]
		_count+=1
		_next+=.153
		g.sound.play("beam",-15,.72+_count*.128)
		g.hurt(u,damage,false,true,false,false,false,point)
		if not _mode or g.cut:return

func _blossom(g):
	var burst:=clampf((_age-BLOOM)/.74,0.,1.)
	var opening:=smoothstep(0.,1.,burst)
	var opacity:=smoothstep(.0,.26,_age)*(1.-smoothstep(.52,1.,burst))
	var r:=lerpf(53.+21.*sin(_age*2.),PETAL_RADIUS,opening)
	var angle:=_age*1.4+opening*.62
	if _age>=BLOOM and not _count:
		_count=1
		g.sound.play("pulse",-8,1.32)
		g.fx.burst(_center,22.)
		var nearby:Array=[]
		for u in g.enemies:
			if _live(u) and g.aim(u).distance_squared_to(_center)<=PETAL_RADIUS*PETAL_RADIUS:nearby.append(u)
		nearby.sort_custom(func(a,b):return g.aim(a).distance_squared_to(_center)<g.aim(b).distance_squared_to(_center))
		for u in nearby:
			if not _live(u):continue
			var point:Vector3=g.aim(u)
			if point.distance_to(_center)>u.radius and not g.visible_contact(_center+Vector3.UP*19.,u):continue
			var damage:=(195.-132.*smoothstep(48.,PETAL_RADIUS,point.distance_to(_center)))*_bloom_gain
			g.hurt(u,damage,false,true,false,false,false,point)
			if not _mode or g.cut:return
			_count+=1
			if _count>7:break
		if _count==1:
			g.feedback="MISSED"
			g.hit_time=.65
	if opacity<=.001:return
	var w:=1.2+2.47*opening
	_star(g.fx,_center,r*.37,AMBER,.7*opacity,angle)
	g.fx._sprite(1,_center,r*1.8,Color(ROSE,.14*opacity),0.,2.,1.,angle,1.29)
	if burst>0.:
		g.fx._sprite(1,_center,PETAL_RADIUS*1.28*sqrt(burst),Color(ROSE,.45*opacity),5.,2.)
		_rim(g.fx,_center,_frame,r*.66,angle,TAU,38,w*.62,Color(AMBER,.79*opacity))
	_rim(g.fx,_center,_frame,r,angle,TAU,54,w*.77,Color(ROSE,.53*opacity))
	for i in 5:
		var a:=angle+TAU*i/5.
		var axis:=_frame.x*cos(a)+_frame.y*sin(a)
		var side:=_frame.x*sin(a)-_frame.y*cos(a)
		var lift:Vector3=_frame.z*(.21*r*sin(a+_age*1.3))
		var tip:=_center
		for j in range(1,17):
			var step:=j*TAU/16.
			var p:=_center+(axis*r+lift)*(.5-.5*cos(step))+side*r*.215*sin(step)*(1.-.54*cos(step))
			g.fx._line(0,tip,p,w,w,Color(ROSE.lerp(AMBER,.6*absf(cos(step*.5))),opacity),2.)
			tip=p
		_star(g.fx,_center+axis*r+lift,r*.184,ROSE,opacity,a)
		if g.host.quality:
			# Shed curled petals at different heights after the central flash.
			for j in 6:
				var u:=fposmod(_age*.94+j*.18+i*.42,1.)
				var v:=u*1.4+j*2.7
				var fill:=opacity*sin(PI*u)
				var bud:=_center+axis*r*(.34+.94*u)+side*r*sin(v)*.35+lift*u
				var stem:=axis*cos(v)+side*sin(v)
				var wedge:=side*cos(v)-axis*sin(v)
				_gem(g.fx,bud,stem*(r*.044),wedge*(r*.023),ROSE,fill)
				_star(g.fx,bud,r*.047,AMBER,fill,a)
