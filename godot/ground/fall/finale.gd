extends Node3D
## A summit highlight runs a private rupture clock. Resuming returns just
## that station to world time without advancing the rest of the cascade.
const Shrine:=preload("res://ground/fall/shrine.gd")
const Effects:=preload("res://ground/fall/ash.gd")
const Glass:=preload("res://ground/fall/glass.gd")
var sites:Dictionary={}
var summit:Shrine
var active:=false
var hidden:Array[Node3D]=[]
var effects:Effects
var glass:=Glass.new()
var motor=preload("res://ground/garage/court.gd").new()
var satellites:=preload("res://ground/fall/camp.gd").new()
var slow:=0.

func setup(g):
	effects=Effects.new()
	add_child(effects)
	effects.setup(g)
	glass.build(self)
	add_child(motor)
	motor.setup(g)
	add_child(satellites)
	satellites.setup(g)
	var discs:=[ImageTexture.create_from_image(Shrine.Seal.INNER),ImageTexture.create_from_image(Shrine.Seal.OUTER)]
	var index:=0
	for u in g.enemies:
		if u.kind not in ["CORE","RELAY"]:continue
		var s:=Shrine.new()
		add_child(s)
		s.build(g,u,index,discs[1 if u.site==3 else 0])
		if not s.core:index+=1
		if s.summit:summit=s
		sites[u]=s
	advance(g,.0)

func strike(_g,u):
	if sites.has(u):sites[u].hit=1.

func drop(_g,u):
	if not sites.has(u):return
	var s:Shrine=sites[u]
	s.source=null
	s.loss=1.
	s.age=.0
	s.hit=.0

func _frame(g,reel:float):
	effects.begin(g,g.time+slow)
	effects.eye=g.cam.position
	glass.batch.visible_instance_count=0
	for s:Shrine in sites.values():
		var feature:bool=active and s==summit
		var windup:=.0
		if g.ridge.pulse.get("site")==s.source and s.source:
			windup=smoothstep(.0,1.,1.-g.ridge.pulse.time/g.ridge.pulse.duration)
		s.pose(g.time,reel if feature else .0,windup)
		if s.age>=.0:effects.wreck(s,feature)
		else:effects.jewel_glow(s,g.time,s.center.distance_to(g.cam.position))
	if active:glass.sample(effects,summit.center,reel)
	motor.advance(g,effects)
	satellites.sample(g.time,effects)
	effects.flush()

func advance(g,dt:float):
	if not effects or active:return
	for s:Shrine in sites.values():
		if s.age>=.0:s.age+=dt
		s.hit=maxf(.0,s.hit-3.7*dt)
	_frame(g,.0)

func sample(g,_dt:float):
	if not summit:return
	if not active:
		active=true
		var actors:=[g.fx,g.hero,g.pilot,g.magic]
		for u in g.enemies+g.friends:
			if u.air and u.alive:actors.append(u.body)
		for node in actors:
			if is_instance_valid(node) and node.visible:
				hidden.append(node)
				node.hide()
	var u:=clampf(1.-g.cut_left/g.cut_duration,.0,1.)
	slow=g.cut_duration*u
	summit.age=slow-.24*g.cut_duration
	var aspect:float=g.cam.get_viewport().get_visible_rect().size.aspect()
	var arc:=u if g.host.hud_shake else .32+.34*u
	var eye:=Vector3(-363.+693.*arc,198.+192.*u,465.+212.*u)*maxf(1.,1.52/aspect)
	g.cam.position=summit.center+eye
	g.cam.look_at(summit.center+Vector3.UP*15.)
	if g.host.hud_shake:g.cam.rotate_object_local(Vector3.BACK,.09-.15*u)
	g.cam.fov=43.+8.*u
	_frame(g,u)

func clear(g):
	if not active:return
	active=false
	for node in hidden:
		if is_instance_valid(node):node.show()
	hidden.clear()
	summit.age=maxf(.0,summit.age)
	slow=.0
	_frame(g,.0)
