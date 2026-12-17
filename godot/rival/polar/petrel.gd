extends "res://rival/polar/pursuer.gd"
## PETREL / Fold a glacier across the flight path. A low sweep can be
## outrun, pierced at its green seam or simply evaded over either wing.
const SPAN:=660.
const RISE:=236.
var seam:=Vector3.ZERO
var width:=86.
var gap:=86.
var deadline:=3.5
var pressure:=.0
var speed:=.0
var previous_width:=.0

func setup(g,u):
	_setup(g,u,false)

func _start(g):
	_begin(g)
	deadline=3.42+(.6 if g.host.difficulty==0 else .0)
	var rate:=clampf(g.velocity.dot(-frame.z),.0,385.)
	# Even a hovering partner can thread the opening without moving ahead.
	speed=146.
	gap=74. if g.human else 101.
	pressure=gap+(.0 if g.host.difficulty==0 else 38.)
	origin=g.pos-frame.z*(rate+speed)*deadline
	seam=origin+frame.x*pressure*side
	width=gap
	previous_width=gap

func jam(g,u):
	if live and not diverted and _usable(g,u):
		diverted=true
		g.sound.play("move",-7.,1.39)

func advance(g,u,dt:float):
	if not _usable(g,u):
		if is_instance_valid(fx):fx.hide()
		live=false
		wait=maxf(wait,2.)
		recovery=.0
		return
	if dt<=0.:return
	_fly(g,u,dt)
	if not live:
		if recovery>0.:fx.ice(g,self)
		else:fx.hide()
		if not _ready(g,u):return
		var probe:Vector3=g.pos+g.velocity.limit_length(385.)*3.5
		if not g.clear_path(g.pos,probe):return
		_start(g)
	var start:=seam
	elapsed+=dt
	previous_width=width
	if diverted:width=move_toward(width,gap+91.,dt*265.)
	seam=origin+frame.x*pressure*side+frame.z*speed*elapsed
	var p:Vector3=frame.transposed()*(previous-start)
	var q:Vector3=frame.transposed()*(g.pos-seam)
	# Continuous relative-motion intersection, including a high-speed boost.
	if p.z>=0. and q.z<=0. and p.z>q.z:
		var f:=p.z/(p.z-q.z)
		var at:=p.lerp(q,f)
		var crossed:=absf(at.x)<=lerpf(previous_width,width,f) and absf(at.y)<RISE*.74
		var strike:=absf(at.x)>lerpf(previous_width,width,f) and absf(at.x)<SPAN and absf(at.y)<RISE*.68
		var continuous:=previous.distance_to(g.pos)<=maxf(180.,dt*640.)
		_end(g,u,crossed and continuous,strike and continuous)
	elif elapsed>=deadline+2.1:_end(g,u,false,false)
	previous=g.pos
	fx.ice(g,self)

func hint(g,u)->String:
	if not live:return _idle(g,u)
	if diverted:return "绿隙扩大 · 穿过缺口"
	return "绿隙在右 · 干扰可扩大" if side>0. else "绿隙在左 · 干扰可扩大"
