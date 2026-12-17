extends RefCounted
## One connection per sortie, armed only when both contacts can be reached.
## A fatal first hit leaves charge on the other contact for the full window.
const Light=preload("res://ground/river/tandem_light.gd")
const WINDOW:=8.
const BONUS:=840
const SURGE:=92.
const SPAN:=4200.
var jet
var ship
var next
var left:=.0
var active:=false
var done:=false
var pending:=false
var result:=""
var _scan:=.0
var _intro:=.0

func assign(g,u):
	if jet or done or g.mission!=1 or g.host.assault==2 or u.name_!="SCRAMBLE E1":return
	if u.site==1 and u.sea_flight and u.kind=="INTERCEPTOR":jet=u

func clear():
	jet=null
	ship=null
	next=null
	left=.0
	active=false
	pending=false
	done=true

func _alive(u)->bool:
	return u and u.alive and not u.offline and not u.retreat

func _near(g,u)->bool:
	return _alive(u) and g.selection.in_range(g,u) and g.visible_contact(g.pos,u)

func _joined(g,boat)->bool:
	return g.aim(jet).distance_squared_to(g.aim(boat))<=SPAN*SPAN and g.clear_path(g.aim(jet),g.aim(boat))

func _choose(g):
	if not _near(g,jet):return
	var best:=INF
	for u in g.patrol:
		if u.site!=1 or not u.sail or not _near(g,u):continue
		var cost:float=u.pos.distance_to(jet.pos)+.45*u.pos.distance_to(g.pos)
		if cost<best and _joined(g,u):
			ship=u
			best=cost
	if not ship:return
	active=true
	_intro=4.6
	g.calls.once(g,"tideLink")

func _other():
	return ship if next==jet else jet

func ready(g)->bool:
	if not active or pending or done or not next or left<=0. or not _near(g,next):return false
	return not _alive(_other()) or _joined(g,ship)

func hit(g,u):
	if not active or done or pending or (u!=jet and u!=ship) or g.ridge.complete or g.down:return
	if not next:
		if not _near(g,jet) or not _near(g,ship) or not _joined(g,ship):return
		next=ship if u==jet else jet
		left=WINDOW
		g.sound.spoken.erase("tideLink")
		g.calls.once(g,"tideRelay")
		g.sound.play("move",-8.,1.18)
	elif u==next and ready(g):
		pending=true

func priority(g)->bool:
	if not ready(g) or g.target==next:return false
	g.ridge.focus(g,next)
	return true

func _settle(g):
	# Disarm before dealing damage. A second terminal hit may already have
	# removed either body from the scene as well as from the contact list.
	var pair:=[jet,ship]
	result="overload"
	clear()
	g.bonus+=BONUS
	g.duo.charge(g,14.)
	for u in pair:
		if not _alive(u):continue
		g.fx.burst(g.aim(u),14.)
		g.hurt(u,SURGE,u.last_attack==1)
	g.sound.spoken.erase("tideRelay")
	g.calls.once(g,"tideBreak")
	g.announced("潮汐接力    /    过载    +%d"%BONUS,2.)
	g.sound.play("ok",-7.,1.18)

func advance(g,dt:float):
	if done or not jet:return
	if g.ridge.complete or g.down or g.victory:
		clear()
		return
	if pending:
		_settle(g)
		return
	if not active:
		if not _alive(jet):
			clear()
			return
		_scan-=dt
		if jet.launch>0. or _scan>0.:return
		_scan=.24
		_choose(g)
		if not active:return
	_intro-=dt
	if not next:
		if not _alive(jet) or not _alive(ship):
			clear()
			return
		if not _near(g,jet) or not _near(g,ship) or not _joined(g,ship):return
		Light.draw(g,g.aim(ship),g.aim(jet),null,.0)
		return
	if not _alive(next):
		clear()
		return
	left=maxf(.0,left-dt)
	var linked:=_alive(_other()) and _joined(g,ship)
	if left<=.0:
		g.sound.spoken.erase("tideRelay")
		result="expired"
		if linked:
			for u in [jet,ship]:u.delay=minf(u.delay,.45)
			g.announced("潮汐接力    /    敌舰与编队完成充能",1.7)
		clear()
		return
	if not g.visible_contact(g.pos,next):return
	var p:Vector3=g.aim(next)
	Light.draw(g,g.aim(_other()) if linked else p,p,next,1.-left/WINDOW)

func warning(h,g):
	if not active or done or pending or g.map_open or g.down or g.cut or g.ridge.complete:return
	if not next and (_intro<=.0 or not _near(g,jet) or not _near(g,ship) or not _joined(g,ship)):return
	Light.hud(h,g,self)
