extends RefCounted
## All sites are live simultaneously. Their disappearance is determined by
## contacts and physical crossings, never by a timer or a hidden spawn queue.
const Frame=preload("res://solstice/wings/frame.gd")
var reflex=preload("res://solstice/wings/reflex.gd").new()
const M=preload("res://air/motion.gd")
const Art=preload("res://solstice/mirage/glass.gd")
const MIRRORS=[Vector3(12150.,4670.,-4800.),Vector3(-11980.,2340.,6330.)]
const LINKS=[Vector3(13100.,3410.,3100.),Vector3(-12950.,4150.,3620.),Vector3(-330.,2370.,-12990.)]
const COVERS=[Vector3(-8550.,2790.,-9820.),Vector3(11240.,3900.,-6100.),Vector3(-1050.,3160.,12070.)]
const EXITS=[Vector3(-12250.,4350.,5700.),Vector3(6820.,2970.,10000.),Vector3(7160.,5180.,-10990.)]
const SKY=Color("78f7ff")
const HOT=Color("ff693a")
var shutter=preload("res://solstice/mirage/shutter.gd").new()
var current=preload("res://solstice/mirage/current.gd").new()
var relay=preload("res://solstice/mirage/relay.gd").new()
var kind:=0
var sites:Array=[]
var actors:Dictionary={}
var rescue:Array=[]
var chosen:Dictionary={}
var cleared:=0
var clock:=0.
var previous:=Vector3.ZERO
var broken:=0
var caches:=0
var jumps:=0
var locks:=0
var synced:=0
var flare:Dictionary={}
var dodged:=0
var cuts:=0
var timeout:=.0

func start(g,s,id:int):
	kind=id
	clock=.0
	previous=g.pos
	cleared=0
	chosen={}
	var map:Array=MIRRORS if id==1 else LINKS if id==3 else COVERS
	for i in map.size():
		var p:Vector3=map[i]
		var site={"id":i,"pos":p,"pair":[],"clear":false,"open":false,"first":null,"shock":.0,
			"core":null,"jumped":false,"alarm":-1.,"turn":.0,"hue":.0,"fired":false}
		if id==1:
			site.core=Art.lens()
			s.add_child(site.core)
			site.core.position=p
			site.core.look_at(Vector3(0.,2450.,0.))
		var number:=2 if kind!=4 else 1
		for n in number:
			var sign_:=1 if n==0 else -1
			var at:=p+Vector3(sign_*783.,sign_*142.,-500.+n*910.)
			var role:="GLASS" if id==1 else "SUNDOG" if id==3 else "PRISM"
			var actor=s._spawn(g,role,at,p,i,sign_)
			actor.aux=false
			actor.raider=true
			actor.value=920 if kind==4 else 620
			actor.name_=role+" 0%d"%[i*number+n+1]
			actors[actor]={"site":site,"side":sign_}
			site.pair.append(actor)
		site.first=site.pair[0]
		sites.append(site)
	if kind==1:
		s.speak(g,"sunMirror sunAlign")
		s.tell(g,"守卫占据两座日镜    /    清场后穿过蓝色镜心",5.)
		g.sound.score.cue(g.sound,5)
	elif kind==3:
		s.speak(g,"sunNet sunPrism")
		s.tell(g,"幻日双机    /    先追亮翼，近身干扰可同时破链",5.)
		g.sound.score.cue(g.sound,6)
	else:
		s.speak(g,"sunPack")
		s.tell(g,"拦截棱翼游猎队    /    跃迁前近身干扰可截断退路",5.)
		g.sound.score.cue(g.sound,5)
	guide(g,s,false)

func _pick(g,alternate:bool):
	var best:=INF
	var nearest:Dictionary={}
	if alternate and chosen:
		for i in range(1,sites.size()):
			var other:Dictionary=sites[(chosen.id+i)%sites.size()]
			if not other.clear:return other
	for site in sites:
		if site.clear:continue
		var d:float=g.pos.distance_squared_to(site.pos)
		if d<best:
			nearest=site
			best=d
	return nearest

func guide(g,s,alternate:bool):
	var next:Dictionary=_pick(g,alternate)
	if not next:return
	chosen=next
	s.cancel_route()
	if not next.pair:
		s.route={"mirror":next.id,"pos":next.pos}
		g.target=null
	else:
		var target=next.first
		if not target or not target.alive:target=next.pair[0]
		g.target=target
		g.selection.pinned=target
	g.lock=0.
	g.scan=0.
	g.duo.focus(g.target)

func name_for(site:Dictionary)->String:
	return ("日镜" if kind==1 else "光链" if kind==3 else "猎场")+"  0%d"%(site.id+1)

func task()->String:
	if relay.carrier:return "截获中继日鸟"
	if relay.vane:return "夺取光羽或清场"
	var text:="校准日镜" if kind==1 else "切断光链" if kind==3 else "拦截棱翼游猎队"
	return text+"    %d / %d"%[cleared,sites.size()]

func advice()->String:
	if shutter.hint:return "避开镜翼，或切换搭档，在 2120 米内面向镜核持续开火。反射会击伤出迎的镜卫。"
	if reflex.emitter:return "镜卫聚光时，战机 2360 米内干扰，或搭档靠近至 1240 米可反射。"
	if relay.carrier:return "干扰中继日鸟，或用搭档夺取光羽。击落后也可回收。"
	if relay.vane:return "飞近金色光羽，让远端光链撤离。错过就继续清场。"
	if relay.folds:return "穿过棱翼留下的青镜，跟随折跃。切换任务目标可选中镜心。"
	if kind==4 and rescue:return "用搭档回收余光，或靠近余光并干扰，可跳过余下追击。"
	if kind==1:return "清除日镜守卫。战机穿过蓝环，或让搭档靠近到 1150 米内校准。"
	if kind==3:return "亮蓝翼是发光源。先击落它，或用近身干扰和魔法关闭光幕。"
	return "棱翼机正准备折跃。贴近干扰可封锁退路。靠近青光可以修复机体。"

func _break(g,s,site:Dictionary):
	if site.shock>0. or site.pair.size()<2:return
	site.shock=6.
	broken+=1
	for u in site.pair:
		u.alert=0.
		u.delay=maxf(u.delay,2.7)
		g.fx.orb(u.pos,78.,SKY)
	g.duo.charge(g,10.)
	s.tell(g,"光链中断    /    两架幻日同时暴露",2.)

func ward(g,s,u)->float:
	var site:Dictionary=actors[u].site
	if kind==4 and not site.jumped:
		if g.pos.distance_to(u.pos)>1690.:
			if timeout<=0.:
				g.fx.orb(u.pos,55.,SKY)
				s.tell(g,"折跃残像    /    接近至 1690 m 内追击实体",1.8)
				timeout=2.
			return .035
	if kind!=3 or site.pair.size()<2 or site.shock>0.:return 1.
	if u==site.first:return 1. if g.pos.distance_to(u.pos)<=2630. else .26
	if g.human and g.pos.distance_squared_to(u.pos)<1420.*1420.:
		_break(g,s,site)
		return 1.
	if timeout<=0.:
		g.fx.orb(u.pos,53.,SKY)
		s.tell(g,"折射光幕    /    先击落亮翼机，或贴近干扰",1.65)
		timeout=1.8
	return .12

func loss(g,s,u):
	if u==shutter.actor:shutter.stop()
	var site:Dictionary=actors[u].site
	if kind==3:relay.fall(g,s,self,u,site)
	actors.erase(u)
	site.pair.erase(u)
	if site.pair:
		site.first=site.pair[0]
		if kind==3:
			cuts+=1
			if not relay.vane:s.tell(g,"光源消失    /    击落剩余僚机",1.85)
			g.fx.orb(site.first.pos,41.,SKY)
		return
	site.first=null
	if kind==1:
		site.open=true
		s.tell(g,"镜心解锁    /    穿过蓝环，或切换搭档远距校准",3.7)
		g.sound.play("ok",-6.,1.16)
		return
	if kind==4:
		var orb:=Art.cache()
		s.add_child(orb)
		orb.position=u.pos
		rescue.append({"pos":u.pos,"age":.0,"orb":orb})
		if not cleared:s.speak(g,"sunEmber")
	_clear(g,s,site)

func _clear(g,s,site:Dictionary):
	site.clear=true
	cleared+=1
	if site==chosen:
		chosen={}
		s.cancel_route()
	if kind==1:
		synced+=1
		site.core.hide()
		s.field.pickup(g,site.pos)
		g.health=minf(100.,g.health+14.)
		g.duo.charge(g,23.)
		g.bonus+=820
		if cleared==1:s.speak(g,"sunGlass sunLook"+g.host.partner())
		s.tell(g,"日镜校准    %d / 2    机体修复 14%%"%cleared,2.8)
	elif kind==3:
		g.duo.charge(g,15.)
		g.bonus+=570
		if cleared==1:
			s.speak(g,"sunBreak"+g.host.partner())
			relay.reveal(g,s,self)
		elif cleared==2:s.speak(g,"sunArc")
		s.tell(g,"光链已断    %d / 3"%cleared,2.)

func _cache(g,s,dt:float):
	for item in rescue.duplicate():
		item.age+=dt
		item.orb.rotation.y+=dt*2.2
		var range_:=1600. if g.human else 910.
		var grab:bool=item.pos.distance_squared_to(g.pos)<range_*range_
		if grab:
			g.health=minf(100.,g.health+13.)
			g.special=maxf(0.,g.special-6.)
			g.bonus+=400
			caches+=1
			s.field.pickup(g,item.pos)
			s.tell(g,"吸收余光    /    修复 13%    特武冷却减少 6 秒",2.3)
		if grab or item.age>29.:
			item.orb.queue_free()
			rescue.erase(item)

func _align(g,s,site:Dictionary,dt:float):
	var near:Vector3=Geometry3D.get_closest_point_to_segment(site.pos,previous,g.pos) if g.pos.distance_squared_to(previous)<250000. else g.pos
	var r:=1150. if g.human else 392.
	site.hue=move_toward(site.hue,1. if site.open else .0,dt*2.)
	Art.spin(site,dt)
	if site.open and near.distance_squared_to(site.pos)<=r*r and g.clear_path(g.pos,site.pos):
		_clear(g,s,site)

func _lattice(g,s,site:Dictionary,dt:float):
	if site.pair.size()!=2:return
	site.shock=maxf(0.,site.shock-dt)
	var a=site.first
	var b=site.pair[1] if site.pair[0]==a else site.pair[0]
	var near:=minf(g.pos.distance_to(a.pos),g.pos.distance_to(b.pos))
	if near<1530. and (g.pulse>0. or g.human and near<960.):_break(g,s,site)
	if site.shock>0.:return
	if near<6100.:site.turn+=dt
	if site.turn>10.5 and near<3900. and a!=relay.carrier:
		site.turn=.0
		site.first=b
		if g.target==a and not s.manual:
			g.target=b
			g.selection.pinned=b
			g.lock=0.
			g.duo.focus(b)
	if near<7800.:
		g.fx.streak(a.pos,b.pos,2.1,Color(SKY,.63))
		for i in 4:
			var t:=fposmod(clock*.64+i*.25,1.)
			g.fx.streak(a.pos.lerp(b.pos,t),a.pos.lerp(b.pos,minf(1.,t+.096)),5.,SKY)

# The mirror focuses light on one point ahead of the formation. It never
# follows a pilot after the warning. Turn, change speed, or disperse with jam.
func _converge(g,s,dt:float):
	if kind not in [1,3]:return
	if not flare:
		if not chosen or chosen.open or chosen.fired:return
		var d:float=g.pos.distance_to(chosen.pos)
		if d<5050. or d>9600.:return
		var point:Vector3=g.pos+g.velocity*3.
		if not g.clear_path(chosen.pos,point):return
		chosen.fired=true
		flare={"source":chosen.pos,"point":point,"left":3.}
		g.sound.play("ok",-5.,.68)
	var p:Vector3=flare.point
	flare.left-=dt
	# The red ring shows the actual radius. Gold needles close in on it.
	var near:float=g.pos.distance_to(p)
	if g.pulse>0. and near<=1040. or flare.left<=.0:
		var safe:bool=near>220. or g.pulse>0.
		g.fx.orb(p,202.,SKY if safe else HOT)
		g.fx.streak(flare.source,p,21.,SKY if safe else HOT)
		if safe:
			dodged+=1
			g.duo.charge(g,7.)
			g.bonus+=140
			s.tell(g,"聚光消散    /    同调 +7",1.55)
		else:g.damaged(9.,"FIELD",flare.source)
		flare={}
		return
	g.fx.streak(flare.source,p,1.9,HOT)
	var r:float=220.+flare.left*87.
	var axis:Vector3=(p-flare.source).normalized()
	var edge:=Vector3.UP.cross(axis).normalized()
	for i in 20:
		var a:=i*TAU/20.+clock*.53
		var v:=edge.rotated(axis,a)
		g.fx.streak(p+v*220.,p+edge.rotated(axis,a+.266)*220.,2.35,HOT)
		if i%2==0:g.fx.streak(p+v*r,p+v*(r+41.),4.8,Color("ffbe61"))

func _escape(g,s,site:Dictionary,dt:float):
	if site.jumped or not site.pair:return
	var u=site.first
	var d:float=g.pos.distance_to(u.pos)
	if site.alarm<0. and d<4290.:
		site.alarm=[8.,10.4,8.6][site.id]
		s.tell(g,"棱翼折跃预告    /    近身干扰或直接拦截",3.)
	if site.alarm<0.:return
	var aim:Vector3=EXITS[site.id]
	site.alarm-=dt
	if d<1690. and (g.pulse>0. or g.human and d<1040.):
		site.jumped=true
		u.alert=0.
		u.delay=4.
		locks+=1
		g.bonus+=700
		g.fx.orb(u.pos,70.,SKY)
		s.tell(g,"折跃已封锁    +700",2.3)
		return
	for i in 6:
		var m:=fposmod(i/6.+clock*.61,1.)
		g.fx.streak(u.pos.lerp(aim,m),u.pos.lerp(aim,minf(1.,m+.023)),6.3,Color(SKY,.72))
	if site.alarm>0.:return
	s.field.escape(g,u.pos)
	relay.fold(g,s,u.pos,aim,u)
	site.pos=aim
	site.jumped=true
	jumps+=1
	u.pos=aim
	u.vel=aim.direction_to(g.pos)*228.
	u.body.basis=Basis.looking_at(u.vel.normalized(),Vector3.UP)
	u.alert=0.
	u.delay=1.8
	g.fx.orb(aim,117.,SKY)
	if g.target==u:
		g.lock=0.

func fly(g,s,u,dt:float):
	if u==shutter.actor:
		shutter.fly(g,s,dt)
		return
	var row:Dictionary=actors[u]
	var site:Dictionary=row.site
	var sign_:int=row.side
	var d:float=g.pos.distance_to(u.pos)
	var a:float=clock*.215+site.id*1.23
	var across:=Vector3(cos(a),.14*cos(2.*a),sin(a))
	var orbit:Vector3=site.pos+across*(1280.*sign_)
	var goal:=orbit
	var speed:=202.
	var turn:=1.18
	if kind==3 and relay.carrier and relay.carrier in site.pair:
		# The relay makes a crossing pass, then tries to reach a surviving
		# link. Its partner physically follows the changing tow point.
		var lead=relay.carrier
		if lead==u:
			var remote:=Vector3.ZERO
			for other in sites:
				if not other.clear and other.id!=site.id:remote=other.pos
			if d<4600.:relay.dash=true
			goal=g.pos+across*1400. if not relay.dash else remote+across*970.
			if relay.dash and u.pos.distance_to(remote)<1520.:relay.dash=false
			site.pos=u.pos
			speed=241.
		else:goal=lead.pos+lead.vel*1.87-across*620.
		if d<4300.:g.cues.turn(g,u,dt)
	elif d<5100.:
		if kind==1:
			goal=g.pos+g.velocity*1.23+across*sign_*1100. if d<2850. else orbit
		elif kind==3 and site.pair.size()==2:
			var center:Vector3=g.pos.lerp(site.pos,.29) if g.pos.distance_to(site.pos)<4300. else site.pos
			goal=center+across*1140.*sign_+Vector3.UP*sign_*422.
			if g.pulse>0.:goal=site.pos
		elif kind==4 and not site.jumped:
			# Cross the player's path before the fold, leaving a real denial window.
			goal=u.pos+g.pos.direction_to(u.pos).cross(Vector3.UP)*sign_*2010.+across*590.
			speed=250.
		else:
			goal=g.pos+g.velocity*.7+across*1320.*sign_
			speed=237.
			turn=1.48
		if u.pos.distance_squared_to(site.pos)>4200.*4200.:goal=orbit
		goal.y=clampf(goal.y,1540.,5400.)
		g.cues.turn(g,u,dt)
	s._drive(g,u,goal,dt,speed,turn)
	var lit:bool=u==site.first and site.shock<=.0
	var heat:=.0
	match kind:
		1:
			if u==reflex.emitter:heat=.35+.65*(1.-reflex.left/reflex.LENGTH)
		3:heat=.86 if lit else .04
		4:
			if not site.jumped and site.alarm>=0.:heat=1.-smoothstep(.0,11.5,site.alarm)
	Frame.animate(u,clock,heat,lit)

func advance(g,s,dt:float)->bool:
	if kind==4:relay.pursuit(g,s,self,dt)
	if kind==3:relay.link(g,s,self,dt)
	_cache(g,s,dt)
	if not kind:return false
	current.advance(g,s,self,dt)
	if kind==1:shutter.advance(g,s,self,dt)
	if not shutter.hint:_converge(g,s,dt)
	if not g.down and kind==1:reflex.advance(g,s,self,dt)
	if g.down:return true
	timeout=maxf(.0,timeout-dt)
	clock+=dt
	for site in sites:
		if site.clear:continue
		match kind:
			1:_align(g,s,site,dt)
			3:_lattice(g,s,site,dt)
			4:_escape(g,s,site,dt)
	previous=g.pos
	if cleared==sites.size():
		flare={}
		var previous_kind:=kind
		current.close()
		shutter.clear()
		reflex.clear()
		relay.clear()
		if previous_kind==4 and not relay.returning:s.speak(g,"sunSweep")
		for site in sites:
			if is_instance_valid(site.core):site.core.queue_free()
		sites.clear()
		s.cancel_route()
		kind=0
		s.leg_start(g,previous_kind+1)
		return true
	if s.route.has("vane") or s.route.has("slip") or s.route.has("cache"):return true
	if not chosen or chosen.clear:
		guide(g,s,false)
	elif chosen.open and not s.route:
		s.cancel_route()
		s.route={"mirror":chosen.id,"pos":chosen.pos}
		g.target=null
	elif not chosen.open and (not g.target or not g.target.alive or g.target.retreat):
		guide(g,s,false)
	return true

func clear():
	shutter.clear()
	reflex.clear()
	current.close()
	relay.clear()
	for site in sites:
		if is_instance_valid(site.core):site.core.queue_free()
	for item in rescue:
		if is_instance_valid(item.orb):item.orb.queue_free()
	flare={}
	actors.clear()
	sites.clear()
	rescue.clear()
	chosen={}
	kind=0
