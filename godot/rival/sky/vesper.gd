extends "res://rival/sky/swoop.gd"
## The three copper beacons define the actual triangle. Either fly outside it,
## reverse it at a beacon, or snatch a beacon while detached from the plane.
const LIFETIME:=4.64
const PULSE:=292.
const GRAB:=172.
const ARC:=343.
const DEPTH:=505.
var anchors:Array[Vector3]=[]
var radius:=ARC
var reflected:=false
var chosen:=-1
var nearby:=-1
var distance:=INF
var denied:=0

func setup(g,u):
	mount(g,u,true)

func _begin(g):
	launch(g,LIFETIME)
	reflected=false
	chosen=-1
	radius=286. if g.human else ARC
	# The three stars move together to clear the highest shoulder of a
	# ridge. Flying underneath this lifted constellation is a valid dodge.
	center=g.pos-aim.z*clampf(g.velocity.length()*3.23,163.,934.)
	anchors.clear()
	var rise:=0.
	for i in 3:
		var a:=TAU*i/3.
		var p:=center+radius*(aim.y*cos(a)+aim.x*sin(a))
		rise=maxf(rise,maxf(g.sky.water_level,g.sky.height_at(p.x,p.z))+89.-p.y)
		anchors.append(p)
	center.y+=rise
	for i in 3:anchors[i].y+=rise
	art.echo.show()
	g.sound.play("pulse",-10.,.84)

func _inside(point:Vector3)->bool:
	var offset:=point-center
	if absf(offset.dot(aim.z))>DEPTH:return false
	# In an equilateral triangle each side is perpendicular to the radius
	# of its opposite vertex and lies precisely half a radius from centre.
	for p in anchors:
		if offset.dot(p-center)<-radius*radius*.5:return false
	return true

func _nearest(g):
	nearby=-1
	distance=INF
	for i in 3:
		var d:float=g.pos.distance_to(anchors[i])
		if d<distance and (d>PULSE or g.clear_path(g.pos,anchors[i])):
			nearby=i
			distance=d

func _flip(g,u,id:int):
	reflected=true
	chosen=id
	end_cast(6.66)
	expose(g,u,5.12,18.)
	g.announced("三星反转    /    宵星失衡",1.45)
	g.sound.play("magic",-9.,1.44)
	side=-side

func jam(g,u):
	if not live or not casting or not u.alive or g.down or g.cut:return
	_nearest(g)
	if nearby>=0 and distance<=PULSE:_flip(g,u,nearby)

func hint(g,u)->String:
	if not live or not u.alive:return ""
	if recovery>0.:return "三星反转　攻击宵星"
	if not casting:return "宵星　击破架势" if u.guard>0. else "宵星　攻击本体"
	if distance<=PULSE:return "靠近夺星或干扰" if g.human else "铜星　立即干扰"
	var goal:="接近夺星" if g.human else "近星干扰"
	return "三星阵　%s %.1f"%[goal,time_left]

func _strike(g,u,dt:float):
	var point:=impact_point(g,dt)
	end_cast(5.9)
	side=-side
	g.sound.play("impact",-10.,.93)
	if not _inside(point):
		escapes+=1
		return
	# Terrain must never let the ground-side encounter damage a pilot
	# through a ridge. A blocked ray also cancels its own visual strand.
	if not g.visible_contact(point,u) or not g.clear_path(center,point):
		denied+=1
		return
	for p in anchors:
		if not g.clear_path(p,center):
			denied+=1
			return
	if g.invulnerable<=0. and not g.duo.recall:
		strikes+=1
		g.damaged(6.,"TRINITY",center)

func _render(g,u):
	var k:=1.-time_left/cast_time
	var flash:=.0 if casting else 1.-faded*2.
	var fade:=smoothstep(0.,.13,k)*(1.-flash)
	var tint:=Art.MINT if reflected else Art.BRASS.lerp(Art.EMBER,smoothstep(.61,.94,k))
	var to:Vector3=u.pos if reflected else center
	art.ghost.albedo_color=Color(1.,1.,1.,.91*fade)
	art.echo.show()
	for i in 3:
		var node:Node3D=art.stars[i]
		var p:=anchors[i]
		var q:=anchors[(i+1)%3]
		var selected:=i==nearby and distance<=PULSE
		var active:=selected or reflected
		var color:=Art.MINT if active else tint
		var scale:float=(13.5+3.1*sin(age*4.2+i)+3.*k)*smoothstep(.0,.13,k)
		var at:Vector3=p.lerp(to,smoothstep(.0,1.,flash))
		art.ring(g,i,p,aim,86. if selected else 63.,age,k,fade,active)
		node.visible=at.distance_to(g.cam.position)>37.
		node.transform=Transform3D(aim.rotated(aim.z,age*.95+i).scaled(Vector3.ONE*scale),at)
		node.get_child(1).rotation.y=1.96*age+i
		g.fx.orb(at,34.,Color(color,.77*fade))
		if not casting:
			if g.clear_path(p,at):
				g.fx._line(0,p,at,1.5,7.6,Color(color,fade),1.98)
			continue
		if g.clear_path(p,q):
			g.fx._line(0,p,q,2.5,2.5,Color(tint,fade*.74),1.5)
			for j in 5:
				var f:float=(j+fmod(age*1.9,1.))/5.
				var w:Vector3=p.lerp(q,f)
				var n:Vector3=(center-(p+q)*.5).normalized()
				g.fx._line(0,w+n*22.,w,1.43,4.,Color(tint,fade*.84),1.87)
				g.fx.orb(w,5.3,Color(tint,.79*fade))
		if k>.6 and g.clear_path(p,center):
			var b:Vector3=p.lerp(center,smoothstep(.6,1.,k))
			g.fx._line(0,p,b,1.,4.,Color(tint,fade*.68),1.62)
		elif k<.32 and g.visible_contact(p,u):
			g.fx._line(0,u.pos+u.pos.direction_to(p)*32.,p,.13,1.5,Color(tint,fade*.43),1.53)

func advance(g,u,dt:float):
	if not prepare(g,u,dt):return
	if can_cast(g,u):_begin(g)
	if casting:
		_nearest(g)
		var old:=time_left
		time_left-=dt
		if old>.99 and time_left<=.99:g.sound.play("lock",-12.,.93)
		if g.human and not g.duo.recall and g.detach<=0. and nearby>=0 and distance<=GRAB:
			_flip(g,u,nearby)
		elif time_left<=.0:_strike(g,u,dt)
	if not live or g.down:return
	var arc:=M.bearing(g.pos-u.pos)
	var goal:=M.local(g.pos,arc,side*(853.+sin(age*1.31)*247.),480.+315.*cos(age),-411.)
	if casting:goal=center+aim*Vector3(side*994.,394.+273.*cos(age*1.56),-412.)
	steer(g,u,dt,goal,195. if casting else 241.,1.51)
	if casting or faded>0.:_render(g,u)
	else:art.hide()
	before=g.pos
	was_pilot=g.human
