extends Node3D
## 極夜折扇. Steering on the draw turns the cutting plane. Each reflection
## makes its own commitment, so a crossing target can evade a released edge.
const Theatre=preload("res://magic/trophies/aurora/theatre.gd")
const Edge=preload("res://magic/trophies/aurora/edge.gd")
const REACH:=2700.
const OPEN:=.34
const HOLD:=1.10
const STEP:=.52
var live:=false
var hits:=0
var age:=.0
var drawn:=.0
var released:=-1.
var power:=.0
var tilt:=.0
var side:=1.
var origin:=Vector3.ZERO
var frame:=Basis.IDENTITY
var heading:=Vector3.FORWARD
var cuts:Array[Edge]=[]
var art:=Theatre.new()
var _focus
var _tap:=false

func _init():
	name="PolarFan"
	add_child(art)
	hide()

func clear():
	live=false
	hits=0
	age=.0
	drawn=.0
	released=-1.
	power=.0
	tilt=.0
	side=1.
	_tap=false
	_focus=null
	cuts.clear()
	art.reset()
	hide()

func _fail(g,msg:String)->bool:
	g.announced(msg,1.24)
	return false

func begin(g)->bool:
	if live or g.down or g.cut or g.phase_done:return false
	if not g.human or g.duo.recall or g.return_t>0. or g.detach>0.:return _fail(g,"切换至搭档后展开折扇")
	if not Edge.valid(g.target) or g.target not in g.enemies:return _fail(g,"先选定目标")
	var d:Vector3=g.aim(g.target)-g.pos
	if d.length_squared()>REACH*REACH:return _fail(g,"接近目标至 2700 m")
	if not g.visible_contact(g.pos,g.target):return _fail(g,"折扇路径受阻")
	clear()
	live=true
	_focus=g.target
	origin=g.pos
	heading=d.normalized() if d.length_squared()>.0001 else g.front
	frame=basis_for(heading)
	art.start(g)
	show()
	return true

static func basis_for(dir:Vector3)->Basis:
	return Basis.looking_at(dir,Vector3.UP if absf(dir.y)<.989 else Vector3.FORWARD)

# One near-field transform for both the animated source and its collision
# origin. The camera and its frame rate never influence a cut.
func mirror(g,hand:float)->Vector3:
	var x:=smoothstep(.0,OPEN,age)
	var swing:=clampf(.0 if released<0. else (age-released)*.72,.0,1.)
	var bank:=tilt*.46
	var radius:float=1.98+power*1.17
	return g.pos+g.pilot.basis*Vector3(hand*x*radius*cos(bank),x*(.27+hand*radius*sin(bank)+.15*sin(3.9*age+hand)),x*(-.82-.78*swing))

func _draw(g):
	var delta:Vector3=g.pos-origin
	var horizontal:=delta.dot(frame.x)
	var rise:=delta.dot(frame.y)
	drawn=Vector2(horizontal,rise).length()
	power=smoothstep(4.,74.,drawn)
	side=-1. if horizontal<.0 else 1.
	tilt=clampf(atan2(rise,absf(horizontal)+18.)*1.22,-1.36,1.36)
	if horizontal< -7.:tilt=-tilt

func _send(g):
	var slot:=cuts.size()
	var hand:float=[-side,side,.0][slot]
	var p:Vector3=mirror(g,hand) if hand!=.0 else g.pos
	# Switching a contact between cuts can divide them between opponents.
	# Losing a contact leaves the last heading, never a new auto-lock.
	if Edge.valid(g.target) and g.target in g.enemies:_focus=g.target
	if Edge.valid(_focus):
		var delta:Vector3=g.aim(_focus)-p
		if delta.length_squared()>.0001 and delta.length_squared()<=REACH*REACH and g.visible_contact(p,_focus):
			var lead:Vector3=_focus.vel.limit_length(360.)*minf(delta.length()/Edge.SPEED,.92)*.82 if _focus.air else Vector3.ZERO
			var dir:Vector3=delta+lead
			if dir.length_squared()>.0001:heading=dir.normalized()
	var plane:=basis_for(heading)
	var span:=plane.x.rotated(heading,-tilt-hand*.11)
	var edge:=Edge.new(released+slot*STEP,p,heading,span,slot,power)
	if not g.clear_path(g.pos,p):edge.stop(.0)
	cuts.append(edge)
	art.strike(slot)

func advance(g,dt:float,held:bool):
	if not live:return
	if not g.human or g.cut or g.down or g.phase_done or g.duo.recall or g.return_t>.0:
		clear()
		return
	if dt<=.0:return
	age+=dt
	if released<.0:
		_draw(g)
		if not held:_tap=true
		if (_tap and age>=OPEN) or age>=HOLD:released=clampf(age,OPEN,HOLD)
	if released<.0:return
	while cuts.size()<3 and age+.00001>=released+cuts.size()*STEP:_send(g)
	for edge in cuts:
		if edge.done:continue
		var u=edge.advance(g,age,dt)
		if not u:continue
		var before:float=u.hp+u.guard
		g.hurt(u,edge.damage,true)
		if not live:return
		if g.cut or g.down or g.phase_done:
			clear()
			return
		if u.hp+u.guard<before:hits+=1
	if age>=released+2.*STEP+Edge.LIFE+.14:
		live=false
		_focus=null
		cuts.clear()
		art.reset()
		hide()

func render(g):
	if live:art.draw(g,self)

func hint(_g)->String:
	if not live:return ""
	if released<.0:return "松开出刃  ·  展扇 %d%%"%roundi(power*100.) if power>.02 else "横移展扇  ·  松开出刃"
	return "波刃  %d/3    命中  %d"%[cuts.size(),hits]
