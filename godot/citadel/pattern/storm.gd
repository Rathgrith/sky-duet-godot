extends Node3D
## The spell is a finite plane perpendicular to the announced course. Its
## axes never follow subsequent steering, even while the citadel turns.
const NAMES={"cross":"绯线十字","halo":"月轮","tide":"双潮","arc":"雷光横扫"}
const ORDER=["cross","halo","tide","arc","cross","tide","arc","halo"]
const TEMPO=[.82,1.,1.24]
var pattern:Dictionary={}
var charge:=0.
var display=preload("res://citadel/pattern/display.gd").new()
var voice=preload("res://citadel/pattern/voice.gd").new()

func _init():
	name="SpellCurtain"
	add_child(display)
	add_child(voice)
	hide()

func _ready_to_cast(g)->bool:
	return g.mission==0 and g.phase==6 and g.boss and g.boss.alive and g.boss.kind=="FORTRESS" and not g.bastion.lost and not g.phase_done and not g.down

func _cancel(g):
	pattern={}
	charge=0.
	g.beam_time=0.
	voice.stop()
	hide()

func clear(g):
	_cancel(g)
	g.bastion.open=0.
	g.bastion.phrase=0
	g.ruptured=0.

func reset(g):
	clear(g)
	# The mission opens with a sweep, distinct from the free encounter.
	g.bastion.phrase=3
	g.bastion.next=2.3

func breach(g):
	_cancel(g)
	g.bastion.open=9.
	g.bastion.next=10.
	g.ruptured=9.

static func arc_y(p:Dictionary,x:float,j:=0.)->float:
	return p.hand*.26*x+j*260.

static func tide_y(p:Dictionary,x:float)->float:
	return p.shift*(1.+.53*sin(x*.0064*p.hand))

static func safe_at(p:Dictionary,x:float,y:float)->bool:
	match p.kind:
		"arc":
			if absf(x)>p.radius: return true
			var dy:=y-arc_y(p,x)
			return absf(dy-clampf(roundf(dy/260.),-1.,1.)*260.)>p.width
		"cross":
			return x*x+y*y>p.radius*p.radius or absf(absf(x)-absf(y))>p.width*sqrt(2.)
		"halo":
			var d:float=x*x+(y-p.shift)*(y-p.shift)
			return d<p.width*p.width or d>p.radius*p.radius
	return absf(x)>p.radius or absf(y)>p.height or absf(y-tide_y(p,x))<p.width

func _begin(g):
	var ship=g.bastion
	var serial:int=ship.phrase
	var level:=clampi(g.host.difficulty-1,-1,1)
	var kind:String=ORDER[serial%ORDER.size()]
	var hand:=1. if serial%2 else -1.
	var rise:=1. if serial%4<2 else -1.
	if g.pos.y<2100.: rise=1.
	if g.pos.y>6500.: rise=-1.
	var windup:=3.08-.24*level
	var flight:=1.65-.1*level
	var normal:=Vector3(g.front.x,0.,g.front.z).normalized()
	if normal.is_zero_approx(): normal=Vector3.FORWARD
	var side:=normal.cross(Vector3.UP)
	var approach:=maxf(0.,g.velocity.dot(normal))
	var depth:=maxf(830. if g.human else 1890.,approach*(windup+flight)+flight*380.)
	var speed:=(depth-approach*(windup+flight))/flight
	var width:=45.+level*4. if kind=="arc" else 48.+level*5. if kind=="cross" else 117.-8.*level if kind=="halo" else 92.-7.*level
	var shift:=rise*(130. if kind=="arc" else 189. if kind=="halo" else 151.)
	pattern={"kind":kind,"name":NAMES[kind],"hand":hand,"sign":rise,"normal":normal,"side":side,
		"origin":g.pos,"windup":windup,"age":0.,"depth":depth,"center":g.pos+normal*depth,"speed":speed,
		"width":width,"shift":shift,"radius":820. if kind=="arc" else 735. if kind=="cross" else 533. if kind=="halo" else 761.,
		"height":544. if kind=="arc" else 464.,"power":0.,"limit":(208. if kind=="arc" else 108.)*(1.+.19*level),
		"previous":g.pos,"human":g.human}
	ship.phrase+=1
	voice.start(g,pattern)

func _finish(g,result:String):
	_cancel(g)
	g.bastion.next=(9.4+.9*(g.bastion.phrase%3))/TEMPO[clampi(g.host.difficulty,0,2)]
	if result=="hit":
		g.damaged(8.)
	elif result in ["break","dodge"]:
		var broken:=result=="break"
		g.bastion.open=5.2 if broken else 2.8
		g.ruptured=g.bastion.open
		g.score+=420 if broken else 240
		g.duo.charge(g,8. if broken else 4.)
		g.announced("CANCEL    /    蓄力打断    +420" if broken else "GRAZE    /    成功穿越    +240")
		voice.award(g,broken)

func disrupt(g,u,damage:float)->bool:
	if not pattern or g.cut or not _ready_to_cast(g) or damage<=0. or not u.alive: return false
	if u.kind not in ["SEAL","FORTRESS"] or pattern.age>=pattern.windup: return false
	pattern.power+=damage
	if pattern.power<pattern.limit: return false
	_finish(g,"break")
	return true

func tick(g,dt:float):
	if dt<=0. or g.cut:
		refresh(g)
		return
	if not _ready_to_cast(g):
		if pattern or visible: clear(g)
		return
	var ship=g.bastion
	ship.open=maxf(0.,ship.open-dt)
	g.ruptured=ship.open
	if not pattern:
		if g.special_attack.live and ship.next<1.25:return
		ship.next-=dt
		if ship.next<=0. and g.detach<=0. and g.return_t<=0. and g.boss.pos.distance_squared_to(g.pos)<4300.*4300.:
			_begin(g)
			refresh(g)
		return
	var p:=pattern
	var previous:float=p.depth
	p.age+=dt
	p.depth-=p.speed*minf(dt,maxf(0.,p.age-p.windup))
	p.center=p.origin+p.normal*p.depth
	var delta:Vector3=g.pos-p.origin
	var gap:float=p.depth-delta.dot(p.normal)
	if gap<=0.:
		# A frame may span the entire plane. Sample its intersection, but
		# never bridge the two distinct flight paths during a hand-off.
		if p.age<p.windup or p.human!=g.human:
			_finish(g,"pass")
			return
		var from:Vector3=p.previous-p.origin
		var before:=previous-from.dot(p.normal)
		var hit:=from.lerp(delta,clampf(before/maxf(.000001,before-gap),0.,1.))
		var safe:=safe_at(p,hit.dot(p.side),hit.y)
		_finish(g,"dodge" if safe else "pass" if g.invulnerable>0. else "hit")
		return
	p.previous=g.pos
	p.human=g.human
	if p.depth< -1250. or p.age>p.windup+5.5:
		_finish(g,"pass")
		return
	voice.advance(g,p)
	refresh(g)

func refresh(g):
	visible=not pattern.is_empty() and not g.cut and _ready_to_cast(g)
	if not visible: return
	charge=smoothstep(0.,pattern.windup,pattern.age)
	g.beam_time=_eta(g,pattern)
	display.draw_spell(g,pattern)

static func _eta(g,p:Dictionary)->float:
	var windup:=maxf(0.,p.windup-p.age)
	var speed:float=g.velocity.dot(p.normal)
	var distance:float=p.depth-(g.pos-p.origin).dot(p.normal)
	return windup+minf(5.5,maxf(0.,distance-windup*speed)/maxf(1.,p.speed+speed))

func guide(g)->Dictionary:
	if not pattern or g.cut or not _ready_to_cast(g): return {}
	var p:=pattern
	var here:Vector3=g.pos-p.origin
	var x:=here.dot(p.side)
	var y:=here.y
	var safe:=safe_at(p,x,y)
	var rise:float=1. if g.pos.y<2100. else -1. if g.pos.y>6500. else p.sign
	var hint:="保持通道"
	if not safe:
		match p.kind:
			"cross":
				var move:float=p.width*sqrt(2.)+44.
				if absf(x)>absf(y)+14.: x=signf(x)*(absf(y)+move)
				else: y=(signf(y) if absf(y)>14. and g.pos.y>2100. and g.pos.y<6500. else rise)*(absf(x)+move)
			"arc":
				var offset:=y-arc_y(p,x)
				var band:=clampf(roundf(offset/260.),-1.,1.)
				var dist:=offset-band*260.
				var side:=signf(dist) if absf(dist)>12. and g.pos.y>2100. and g.pos.y<6500. else rise
				y=arc_y(p,x,band)+130.*side
			"tide":
				y=tide_y(p,x)
			"halo":
				var d:=Vector2(x,y-p.shift).length()
				if d>(p.width+p.radius)*.5:
					x*=(p.radius+45.)/d
					y=p.shift+(y-p.shift)*(p.radius+45.)/d
				else:
					x=0.
					y=p.shift
		var steering:Basis=g.rider.attitude if g.human else g.hero.basis
		var turn:Vector3=p.side*(x-here.dot(p.side))+Vector3.UP*(y-here.y)
		var h:=turn.dot(steering.x)
		var v:=turn.dot(steering.y)
		hint=("向上避开" if v>=0. else "向下避开") if absf(v)>=absf(h) else ("向右避开" if h>=0. else "向左避开")
	return {"name":p.name,"hint":hint,"safe":safe,"eta":_eta(g,p),
		"charge":clampf(p.power/p.limit,0.,1.) if p.age<p.windup else null,
		"point":p.center+p.side*x+Vector3.UP*y}
