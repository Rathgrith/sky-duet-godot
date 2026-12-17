extends Node3D
## 黑冠 · 追星金羽. Tap to concentrate, hold to spread the six feathers,
## release during the gold flash for a stronger cast. Every aim point
## freezes on release. The simulation never consults the renderer.
const Path=preload("res://magic/trophies/crown/choreography.gd")
const Feathers=preload("res://magic/trophies/crown/feathers.gd")
const REACH:=2200.
const CONE:=.342
const OPEN:=.27
const MARK_INTERVAL:=.42
const GOLD_START:=1.14
const GOLD_END:=1.71
const AUTO:=1.92
const TAIL:=.32
const FADE:=.73
const STAGGER:=.156
var live:=false
var hits:=0
var marks:Array=[]
var flight:Array[Dictionary]=[]
var age:=.0
var launch:=-1.
var gold:=false
var released:=false
var art:Node3D
var _next:=.0
var _wing:=0
var _missed:=false

func _close():
	live=false
	marks.clear()
	flight.clear()
	if art:art.hide()
	hide()

func clear():
	_close()
	hits=0
	age=.0
	launch=-1.
	gold=false
	released=false
	_wing=0
	_next=MARK_INTERVAL
	_missed=false

func _enemy(u)->bool:
	return u and u.alive and not u.offline and not u.retreat and not u.friend

func _pick(g):
	var best=null
	var cost:=INF
	for u in g.enemies:
		if not _enemy(u) or u in marks:continue
		var v:Vector3=g.aim(u)-g.pos
		var d:=v.length()
		if d>REACH or d<.01:continue
		var facing:float=v.dot(g.front)/d
		if facing<CONE:continue
		# A deliberate selection always wins. Otherwise sweep outward
		# from the pilot's sight line, with preference for nearer marks.
		var score:float=-1. if u==g.target else 1.-facing+.29*d/REACH
		if score>=cost or not g.visible_contact(g.pos,u):continue
		if u==g.target:return u
		best=u
		cost=score
	return best

func begin(g)->bool:
	if live or g.cut or g.down:return false
	if not g.human or g.detach>0. or g.return_t>0. or g.duo.recall:
		g.announced("搭档离机后可用",1.2)
		return false
	clear()
	var first=_pick(g)
	if not first:
		g.announced("前方 2200 米内无可见目标",1.35)
		return false
	live=true
	marks.append(first)
	g.sound.play("switch",-10.,1.19)
	show()
	return true

func _available(g,u)->bool:
	if not _enemy(u) or u not in g.enemies:return false
	var v:Vector3=g.aim(u)-g.pos
	return v.length_squared()<=REACH*REACH and v.dot(g.front)>.0 and g.visible_contact(g.pos,u)

func _collect(g,until:float):
	for j in range(marks.size()-1,-1,-1):
		if not _enemy(marks[j]):marks.remove_at(j)
	if until+.00001<_next or marks.size()>=3:return
	var count:=mini(3,1+floori((until+.00001)/MARK_INTERVAL))
	while marks.size()<count:
		var u=_pick(g)
		if not u:break
		marks.append(u)
		g.sound.play("lock",-14.,.78+.19*marks.size())
	_next=MARK_INTERVAL*marks.size() if marks.size()==count else until+.13

func _commit(g,held_for:float):
	# Sample the same state the player saw just before releasing.
	gold=held_for>=GOLD_START and held_for<=GOLD_END
	launch=age
	var current:Array=[]
	for u in marks:
		if _available(g,u):current.append(u)
	if not current:
		g.announced("金羽失去目标",1.1)
		_close()
		return
	marks=current
	var b:=Path.frame(g.front)
	for i in 6:
		var pair:=i>>1
		var side:=2.*(i%2)-1.
		var u=marks[i%2 if marks.size()==2 else pair%marks.size()]
		var origin:Vector3=g.pos+b*Path.perch(i,age)
		var from:Vector3=g.aim(u)
		var d:=origin.distance_to(from)
		var delay:=STAGGER*pair
		var travel:=.52+.000115*d
		var goal:Vector3=from+u.vel*(delay+travel)
		var bank:=Path.frame(goal-origin)
		var fan:=clampf(d*.17,49.,298.)
		var bow:=bank.x*(side*fan*(.86+.18*pair))+bank.y*(fan*(.24+.31*pair))
		var curl:=bank.y*(side*fan*.32)+bank.x*((1.-pair)*fan*.17)
		var sweep:=bank.x*side*delay*29.+bank.y*delay*(pair-1.)*19.-bank.z*delay*47.
		flight.append({"u":u,"origin":origin,"goal":goal,"previous":from,"sweep":sweep,
			"bow":bow,"curl":curl,"delay":delay,"travel":travel,"stop":INF,"impact":false})
	g.sound.play("magic",-7.,1.28 if gold else .96)

func _sweep(g,f:Dictionary,old:float,t:float):
	var u=f.u
	if not _enemy(u) or u not in g.enemies:
		f.stop=old
		return
	var next:Vector3=g.aim(u)
	var last:float=minf(t,f.delay+f.travel+TAIL)
	var step:=old
	var radius:float=u.radius+(39. if gold else 19.)
	while step<last:
		var end:=minf(last,step+1./60.)
		var a:=Path.point(f,step)
		var b:=Path.point(f,end)
		var p:Vector3=f.previous.lerp(next,(step-old)/(t-old))
		var q:Vector3=f.previous.lerp(next,(end-old)/(t-old))
		var offset:=a-p
		var delta:=b-q-offset
		var k:=clampf(-offset.dot(delta)/maxf(.000001,delta.length_squared()),.0,1.)
		var near:=(offset+k*delta).length_squared()
		# Resolve the first intersection rather than the center. Hills in
		# front block the spell; the target's own solid surface does not.
		if end>=f.delay and near<=radius*radius:
			var contact:=maxf(.0,k-sqrt((radius*radius-near)/maxf(.000001,delta.length_squared())))
			f.stop=lerpf(step,end,contact)
			if not g.clear_path(a,a.lerp(b,contact)) or not g.visible_contact(a,u):return
			var old_hp:float=u.hp
			var old_guard:float=u.guard
			g.hurt(u,30. if gold else 25.,true)
			if not live:return
			if u.hp<old_hp or u.guard<old_guard or not u.alive:
				hits+=1
				f.impact=true
			return
		if not g.clear_path(a,b):
			f.stop=step
			return
		step=end
	f.previous=next
	if last<t:f.stop=last

func _fly(g,old:float,t:float):
	while _wing<3 and t>=STAGGER*_wing:
		g.sound.play("beam",-13.,1.02+.14*_wing)
		_wing+=1
	var visible:=false
	var moving:=false
	for f in flight:
		if not is_finite(f.stop):
			_sweep(g,f,old,t)
			if not live:return
			if g.cut or g.down:
				_close()
				return
		moving=moving or not is_finite(f.stop)
		visible=visible or t<f.stop+FADE
	if not moving and hits==0 and not _missed:
		_missed=true
		if g.hit_time<=0.:
			g.feedback="MISSED"
			g.hit_time=.54
	if not visible:_close()

func advance(g,dt:float,held:bool):
	if not live:return
	if g.cut or g.down or not g.human or g.duo.recall:
		clear()
		return
	if dt<=0.:return
	var previous:=age
	age+=dt
	if launch<.0:
		if not held:released=true
		if not released:_collect(g,age)
		if not released and previous<GOLD_START and age>=GOLD_START:g.sound.play("switch",-8.,1.53)
		if age>=AUTO or released and age>=OPEN:_commit(g,previous if released else age)
		return
	_fly(g,previous-launch,age-launch)

func hint(_g)->String:
	if not live:return ""
	if launch>=.0:return "追星金羽　命中 %d/6"%hits
	if age>=GOLD_START and age<=GOLD_END:return "金冠 ×%d　松开增伤"%marks.size()
	return "金羽 %d/3　松开齐射"%marks.size()

func render(g):
	if not live or g.cut or g.down:return
	if not art:
		art=Feathers.new()
		add_child(art)
	art.show()
	art.draw(g,self)
