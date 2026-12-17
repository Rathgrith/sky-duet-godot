extends RefCounted
## One fairy sortie, one announcement and a single spell. A hit on the
## caster cancels both the visual and the collision through clear().
const Effects=preload("res://shade/pattern_light.gd")
const LOCK:=[2.35,2.2]
const FIRE:=[5.8,5.4]
const END:=[8.,9.3]
const LAST:=7.1
const SPAN:=1460.
const WIDTH:=1010.
const PAGES:=575.
const TALL:=237.
const DEPTH:=455.
const PANEL:=601.
var hint:=""
var power:=.0
var fired:=false
var done:=false
var hit:=false
var age:=.0
var id:=-1
var locked:=false
var level:=.0
var left:=.0
var aim:=Vector3.ZERO
var center:=Vector3.ZERO
var facing:=Vector3.FORWARD
var side:=Vector3.RIGHT
var up:=Vector3.UP
var bias:=1.
var gap:=165.
var radius:=95.
var beam:=Vector3.ZERO
var tip:=Vector3.ZERO
var visible:=false
var _previous:=Vector3.ZERO
var _art:=Effects.new()

func conceal():
	_art.hide_cast()

func clear():
	_art.clear()
	hint=""
	power=.0
	fired=false
	done=false
	hit=false
	age=.0
	id=-1
	locked=false
	level=.0
	left=.0
	visible=false
	aim=Vector3.ZERO
	beam=Vector3.ZERO
	tip=Vector3.ZERO

func _track(g,u,point:Vector3):
	# The warning follows the player for two seconds. Once fixed, turning
	# back, taking cover or leaving the marked volume is always valid.
	var face:Vector3=g.front
	if id==1:face.y=.0
	if absf(face.normalized().y)>.992 or face.is_zero_approx():face=Vector3.FORWARD
	facing=face.normalized()
	side=facing.cross(Vector3.UP).normalized()
	up=side.cross(facing).normalized()
	var drift:Vector3=g.velocity.limit_length(445.)
	if id==0:
		level=point.y
		gap=134. if g.human else 165.
		var shift:=194. if g.human else 249.
		var base:=point+drift*(FIRE[0]-LOCK[0])
		# Keep the opening ahead of a hovering fairy or a braking aircraft.
		base+=facing*maxf(.0,212.-(base-point).dot(facing))
		if age<=.001:bias=-1. if side.dot(u.pos-point)>0. else 1.
		center=base+side*shift*bias
		if not g.clear_path(point,center) and g.clear_path(point,base-side*shift*bias):
			bias=-bias
			center=base+side*shift*bias
		aim=center
	else:
		level=point.y
		radius=78. if g.human else 95.
		drift.y=.0
		center=point+drift*((FIRE[1]+LAST)*.5-LOCK[1])
		# A low approach always recommends climbing, never diving into terrain.
		var height:float=g.sky.height_at(center.x,center.z)
		bias=-1. if level>6490. or (g.velocity.y< -22. and level>height+520.) else 1.
		aim=center+Vector3.UP*bias*(radius+142.)+facing*205.

func _damage(g,u,p:Vector3,source:Vector3):
	if hit or g.invulnerable>0. or g.duo.recall or g.return_t>0. or g.detach>0. or g.down:return
	if not g.clear_path(source,p) or not g.clear_path(u.pos,p):return
	var hp:float=g.health
	g.damaged(4.,"FIELD",source)
	hit=g.health<hp

func _paper(g,u,old:float):
	var panel:=center+facing*PANEL
	visible=g.clear_path(u.pos,panel) and g.clear_path(center,panel)
	var lateral:float=(g.pos-center).dot(side)
	if not fired:
		if not locked:hint="红白夹符　寻找白缝"
		elif absf(lateral)<gap:hint="白缝内　保持航向"
		else:hint="向右穿白缝" if lateral<.0 else "向左穿白缝"
	elif old<FIRE[0] and visible:
		var at:=_previous.lerp(g.pos,clampf((FIRE[0]-old)/(age-old),0.,1.))
		var local:=at-center
		var x:float=local.dot(side)
		if absf(x)>gap and absf(x)<gap+PAGES and absf(local.dot(up))<TALL and absf(local.dot(facing))<DEPTH:
			var source:=panel+side*x+up*local.dot(up)
			if g.clear_path(panel,source):_damage(g,u,at,source)
	if fired:hint=""
	_art.paper(g,u,self)

func _clip(g,a:Vector3,b:Vector3)->Vector3:
	if g.clear_path(a,b):return b
	var lo:=.0
	var hi:=1.
	for j in 9:
		var mid:=(lo+hi)*.5
		if g.clear_path(a,a.lerp(b,mid)):lo=mid
		else:hi=mid
	return a.lerp(b,lo)

func _emitter(t:float)->Vector3:
	return center+facing*SPAN+side*lerpf(-WIDTH,WIDTH,clampf((t-FIRE[1])/(LAST-FIRE[1]),.0,1.))

func _stars(g,u,old:float):
	beam=_emitter(age)
	visible=g.clear_path(u.pos,beam)
	tip=_clip(g,beam,beam-facing*SPAN*2.) if visible else beam
	hint="星束横扫　上升或俯冲" if age<LAST else ""
	if fired and old<LAST and visible and not hit:
		# Intersect the moving player with the moving column over the live
		# part of the frame. Ignore motion before release and after fade.
		var first:=maxf(FIRE[1],old)
		var last:=minf(LAST,age)
		var p:=_previous.lerp(g.pos,(first-old)/(age-old))
		var q:=_previous.lerp(g.pos,(last-old)/(age-old))
		var from:=_emitter(first)
		var to:=_emitter(last)
		var h:=(p-from).slide(facing)
		var slope:=(q-to).slide(facing)-h
		var k:=clampf(-h.dot(slope)/maxf(.00001,slope.length_squared()),.0,1.)
		var contact:=p.lerp(q,k)
		var source:=from.lerp(to,k)
		var near:=Geometry3D.get_closest_point_to_segment(contact,source,source-facing*SPAN*2.)
		if near.distance_squared_to(contact)<radius*radius and g.clear_path(u.pos,source):
			_damage(g,u,contact,source)
	_art.stars(g,u,self)

func advance(g,u,variant:int,dt:float):
	if done:return
	if not u or not u.alive or u.retreat or g.down:
		clear()
		done=true
		return
	if g.cut:
		conceal()
		return
	if dt<=.0:return
	if id<0:
		id=clampi(variant,0,1)
		_previous=g.pos
		g.sound.play("move",-11.,1.34 if id==0 else .84)
	var old:=age
	if not locked:
		var w:=clampf((LOCK[id]-old)/dt,.0,1.)
		_track(g,u,_previous.lerp(g.pos,w))
		if old+dt>=LOCK[id]:
			locked=true
			g.sound.play("danger",-12.,1.25 if id==0 else .76)
	age=minf(END[id],old+dt)
	if age>=END[id]:
		_art.clear()
		done=true
		hint=""
		power=.0
		left=.0
		visible=false
		return
	if not fired and age>=FIRE[id]:
		fired=true
		g.sound.play("magic" if id==0 else "beam",-9.,1.18 if id==0 else .89)
	left=maxf(.0,(LAST if fired and id==1 else FIRE[id])-age)
	power=smoothstep(.0,FIRE[id],age)*(1.-smoothstep(FIRE[id] if id==0 else LAST,END[id],age))
	if id==0:_paper(g,u,old)
	else:_stars(g,u,old)
	if not visible and hint:hint="地形遮蔽"
	_previous=g.pos
