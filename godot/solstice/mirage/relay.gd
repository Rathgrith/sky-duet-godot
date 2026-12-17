extends RefCounted
## The relay is a patrol plane revealing its second role. It never counts
## as a fifth courier, a mission pickup, or a fragment loss.
const Art=preload("res://solstice/mirage/glass.gd")
const AQUA=Color("65ffef")
const GOLD=Color("ffde63")
var carrier
var activated:=false
var vane:Dictionary={}
var captured:=false
var folds:Array=[]
var transits:=0
var bypassed:=0
var returning:Array=[]
var dash:=false

func reveal(g,s,p):
	if activated:return
	activated=true
	var next:Dictionary=p._pick(g,false)
	if not next or next.pair.size()<2:return
	carrier=next.first
	carrier.name_="RELAY"
	s.halo.outfit(carrier,"RELAY")
	g.calls.once(g,"sunRelay")
	s.tell(g,"中继日鸟    /    抢下光羽可瓦解远端光链",4.)

func _skip(g,s,p,site:Dictionary):
	if site==p.chosen:
		p.chosen={}
		s.cancel_route()
	for other in site.pair:
		p.actors.erase(other)
		s.field.escape(g,other.pos)
		s._retire(g,other)
	site.pair.clear()
	site.first=null
	site.clear=true
	p.cleared+=1

func capture(g,s,p,origin:Vector3,source:int):
	if captured:return
	captured=true
	var saved:=0
	for site in p.sites:
		if site.clear or site.id==source:continue
		saved+=site.pair.size()
		if site.pair.size()==2:p.cuts+=1
		_skip(g,s,p,site)
	if carrier and carrier.alive and carrier in p.actors:
		var site:Dictionary=p.actors[carrier].site
		p.actors.erase(carrier)
		site.pair.erase(carrier)
		s._retire(g,carrier)
		if site.pair:
			site.first=site.pair[0]
			p.cuts+=1
		else:p._clear(g,s,site)
	carrier=null
	s.field.pickup(g,origin)
	s.cancel_route()
	g.duo.charge(g,22.)
	g.bonus+=1200
	s.tell(g,"光羽逆流    /    %d 架幻日撤离    +1200"%saved if saved else "光羽回收    /    同调 +22",3.)

func fall(g,s,p,u,site):
	if carrier!=u:return
	carrier=null
	# A destroyed relay releases a free-flying feather. This route is optional.
	if p.cleared>=2:return
	var token:=Art.cache()
	s.add_child(token)
	token.position=u.pos
	token.get_child(0).material_override.set_shader_parameter("glass",GOLD)
	token.scale=Vector3.ONE*1.45
	vane={"pos":u.pos,"node":token,"life":15.,"source":site.id,"velocity":u.vel*.42}
	s.tell(g,"光羽脱落    /    截获金色光羽可跳过远端光链",3.)

func route(g,s,p)->bool:
	# Priority cycles through an optional intercept before the next sector.
	if s.route.has("vane") or s.route.has("slip") or s.route.has("cache"):
		s.cancel_route()
		p.guide(g,s,false)
		return true
	if vane:s.route={"vane":true,"pos":vane.pos}
	elif folds and p.kind==4:s.route={"slip":true,"pos":folds.back().pos}
	elif p.rescue and p.kind==4 and p.cleared>0:s.route={"cache":true,"pos":p.rescue.back().pos}
	else:return false
	s.manual=false
	return true

func link(g,s,p,dt:float):
	if carrier and carrier.alive:
		var d:float=g.pos.distance_to(carrier.pos)
		if d<6800.:
			var b:Basis=carrier.body.basis
			for sign_ in [-1.,1.]:
				for i in 6:
					var t:=fposmod(p.clock*1.3+i*.1667,1.)
					var at:Vector3=carrier.pos+b*Vector3(sign_*(17.+25.*sin(t*PI)),0.,t*96.)
					g.fx.streak(at,at+b*Vector3(-sign_*14.,4.,13.),4.,GOLD)
		if (d<=1550. and g.pulse>0. or g.human and d<1150.) and g.clear_path(g.pos,carrier.pos):
			capture(g,s,p,carrier.pos,p.actors[carrier].site.id)
	if not vane:return
	vane.life-=dt
	vane.pos+=vane.velocity*dt
	vane.velocity*=exp(-1.25*dt)
	vane.node.position=vane.pos
	vane.node.rotation.y+=dt*3.
	if s.route.has("vane"):s.route.pos=vane.pos
	if g.pos.distance_to(vane.pos)<(1300. if g.human else 590.) and g.clear_path(g.pos,vane.pos):
		capture(g,s,p,vane.pos,vane.source)
		vane.life=.0
	if vane.life<=0.:
		if s.route.has("vane"):s.cancel_route()
		vane.node.queue_free()
		vane={}

func fold(g,s,at:Vector3,exit:Vector3,u):
	var mirror:=Art.lens()
	s.add_child(mirror)
	mirror.position=at
	if at.distance_to(g.pos)>1.:mirror.look_at(g.pos,Vector3.UP)
	folds.append({"pos":at,"exit":exit,"unit":u,"turn":0.,"hue":1.,"core":mirror,"left":13.})
	Art.spin(folds.back(),.0)
	g.calls.once(g,"sunSlipgate")
	s.tell(g,"尾镜开启    /    穿过青镜，跟随棱翼折跃",3.)

func _cross(g,s,p,ring):
	# Exit on the same flight vector. Keep the formation and the magic pod
	# in their relative positions. Never split a reunion in progress.
	var subject=ring.unit
	var mark:Vector3=subject.pos if subject.alive else ring.exit
	var landing:Vector3=mark-g.front*1910.
	var horizontal:=Vector2(landing.x,landing.z).limit_length(13750.)
	landing.x=horizontal.x
	landing.z=horizontal.y
	landing.y=clampf(landing.y,g.sky.height_at(landing.x,landing.z)+850.,5920.)
	var shift:Vector3=landing-g.pos
	g.pos=landing
	p.previous=landing
	s.previous_player=landing
	g.hero.position+=shift
	g.hero.position.y=maxf(g.hero.position.y,g.sky.height_at(g.hero.position.x,g.hero.position.z)+280.)
	g.pilot.position+=shift
	for wing in g.friends:
		if wing.alive and wing.pos.distance_to(ring.pos)<1700.:
			wing.pos+=shift
			wing.pos.y=maxf(wing.pos.y,g.sky.height_at(wing.pos.x,wing.pos.z)+380.)
	g.camera_reset=true
	g.wake.last=-1.
	g.invulnerable=maxf(g.invulnerable,1.5)
	g.duo.charge(g,12.)
	g.bonus+=380
	s.field.pickup(g,landing)
	if subject.alive:
		g.target=subject
		g.selection.pinned=subject
		g.duo.focus(subject)
	transits+=1
	s.tell(g,"折跃追击    /    已咬住棱翼    +380",2.)

func _close(g,s,p):
	# Harvesting a wake in partner mode or pressing jam is an explicit
	# trade. Skip the remaining hunt, but its survivors escort the couriers.
	for site in p.sites:
		if not site.clear:
			returning.append({"id":site.id,"hp":site.first.hp})
			bypassed+=1
			_skip(g,s,p,site)

func pursuit(g,s,p,dt:float):
	for ring in folds.duplicate():
		ring.left-=dt
		Art.spin(ring,dt)
		var near:float=g.pos.distance_to(ring.pos)
		var active:bool=near<=(790. if g.human else 392.) and g.return_t<=0. and not g.duo.recall and g.detach<=.0
		if not ring.unit.alive:ring.left=.0
		if ring.left>0. and active:
			_cross(g,s,p,ring)
			ring.left=.0
		if ring.left<=.0:
			if s.route.has("slip") and s.route.pos==ring.pos:s.cancel_route()
			ring.core.queue_free()
			folds.erase(ring)
	for item in p.rescue:
		if p.cleared==0 or item.age>29.:continue
		if g.pos.distance_to(item.pos)<=(1600. if g.human else 910.) and (g.human or g.pulse>0. and item.age>.62 or s.route.has("cache")):
			_close(g,s,p)
			break
	if s.route.has("cache") and (not p.rescue or p.rescue.back().age+dt>29.):s.cancel_route()

func escort(g,s):
	if not returning:return
	var count:=0
	for r in returning:
		var bird=s.runs.keys()[count%s.runs.size()]
		var route=s.runs[bird]
		var unit=route.relay
		if not unit:continue
		unit.name_="PRISM 0%d"%(r.id+1)
		unit.hp=minf(unit.hp,r.hp)
		s.halo.outfit(unit,"PRISM")
		route.prism=true
		route.prism_id=r.id
		count+=1
	g.calls.once(g,"sunRear")

func clear():
	if vane and is_instance_valid(vane.node):vane.node.queue_free()
	vane={}
	carrier=null
	for ring in folds:
		if is_instance_valid(ring.core):ring.core.queue_free()
	folds.clear()
