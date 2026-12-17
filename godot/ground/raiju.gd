extends RefCounted
## An optional duel in the two long valley sorties. The player can also
## turn the moving storm into a shortcut through a cluster of emplacements.
const Motion=preload("res://air/motion.gd")
const Evasion=preload("res://air/evasion.gd")
const VIOLET=Color("c2a4ff")
const GOLD=Color("ffd687")
const RADIUS=320.
const DRAW=4.6
const WAIT=3.2
var ace
var approach:=Vector3.ZERO
var point:=Vector3.ZERO
var altitude:=.0
var guiding:=false
var locked:=false
var left:=.0
var rest:=5.8
var flash:=.0
var counters:=0
var casts:=0
var grounded:=0
var pulse:=false
var intro_age:=0.
var last:=-10.
var nearby:=0
var exposed:=.0
var started:=false

func _launch(g):
	ace=g.new_unit("GUARD",approach,4,false,4)
	ace.name_="RAIJU 01"
	ace.value=2550
	ace.guard=214.
	ace.armor=ace.guard
	var exercise:bool=g.host.practice or g.rival.practice or g.host.intel.flight.active
	ace.health=650. if exercise else [745.,950.,1200.][g.host.difficulty]
	ace.hp=ace.health
	ace.radius=25.
	ace.cued=true
	ace.delay=4.8
	var axis:=Motion.bearing(g.pos-approach)
	Motion.enter(ace,axis,-.06,264.,axis,1,4)
	ace.motion.stage="pursuit"
	var material:ShaderMaterial=ace.body.get_meta("deck_finish")
	material.set_shader_parameter("tempest",true)
	material.set_shader_parameter("tailArt",g.host.waves.portrait("raiju"))
	g.foreshadow.reveal(g,1)
	g.sound.say("stormDraw")
	if g.host.highlights:g.movie("raiju",3.12,approach,ace.name_)

func tick(g,dt:float):
	if g.host.assault==2 or g.down or g.phase_done:return
	if not ace:
		if not started:
			# A last pass at the quota is never held open by an introduction.
			if g.ridge.express.notice>0. or g.sound.current.begins_with("rail"):return
			if g.ridge.age<24. or g.ridge.points<g.quota*.17 or g.ridge.points>=g.quota*.82:return
			if g.ridge.pulse or g.sigil.active or g.incoming or g.cut:return
			started=true
			var axis:=Motion.route(g.pos,Motion.bearing(g.front),"climb")
			approach=Motion.local(g.pos,axis,-1080.,450.,3930.)
			approach.y=clampf(approach.y,g.sky.height_at(approach.x,approach.z)+940.,5800.)
		if not g.foreshadow.begin(g,1,approach):_launch(g)
		return
	flash=maxf(.0,flash-dt)
	if not ace.alive or ace.retreat:return
	exposed=maxf(.0,exposed-dt)
	var jam:bool=g.pulse>0. and not pulse
	pulse=g.pulse>0.
	if guiding:
		if ace.guard<=0. or ace.armor_time>0.:
			cancel(g,true)
			return
		left-=dt
		if not locked:
			_follow(g)
			if jam or left<=0.:
				locked=true
				left=WAIT
				g.sound.play("lock",-9.,.88)
		elif left<=0.:
			strike(g)
		elif ceili(left*2.)!=ceili((left+dt)*2.) and _distance(g.pos)<RADIUS:
			g.sound.play("danger",-15.,1.26-left*.1)
		return
	rest-=dt
	if rest>0. or ace.guard<=0. or g.ridge.pulse or g.sigil.active or g.incoming.size()>1:return
	if ace.pos.distance_squared_to(g.pos)>5200.*5200.:return
	if g.pos.y>4550. or not g.clear_path(ace.pos,g.pos):return
	guiding=true
	g.flourish.begin(g,1,ace)
	locked=false
	casts+=1
	left=DRAW
	_follow(g)
	ace.delay=2.
	g.sound.play("pulse",-9.,.82)

func _distance(p:Vector3)->float:
	return Vector2(p.x-point.x,p.z-point.z).length()

func _follow(g):
	point=g.pos
	altitude=point.y
	point.y=maxf(g.sky.water_level,g.sky.height_at(point.x,point.z))+7.
	if g.time-last<.12:return
	last=g.time
	nearby=0
	for u in g.enemies:
		if not u.air and u.alive and not u.offline and _distance(u.pos)<RADIUS:nearby+=1

func cancel(g,broken:=false):
	if guiding and broken:
		g.announced("击穿雷兽架势    /    雷云消散",1.9)
		g.sound.play("pulse",-10.,1.34)
	guiding=false
	locked=false
	rest=12.
	left=0.
	nearby=0

func retire(g):
	cancel(g)
	flash=0.
	if g.foreshadow.sector==1:g.foreshadow.sector=-1

func strike(g):
	cancel(g)
	flash=.65
	g.sound.play("explosion",-5.,.66)
	g.fx.burst(point,86.)
	var gap:=_distance(g.pos)
	if gap<RADIUS and g.pos.y<altitude+540.:
		g.damaged(11.,"FIELD",point)
		if g.down:return
	var hits:=0
	var before:int=g.score
	for u in g.enemies.duplicate():
		if not u.alive or u.offline or u.air or _distance(u.pos)>RADIUS:continue
		# From the sky to each physical installation. A cliff can shield
		# the far side of a ridge from the secondary discharge.
		var top:=point+Vector3.UP*375.
		if not g.visible_contact(top,u):continue
		var damage:=480. if u.kind=="CORE" else 245.
		g.hurt(u,damage,true,true)
		hits+=1
		if g.cut or g.ridge.points>=g.quota:break
	if hits:
		if g.ridge.points<g.quota and not g.flourish.counter(g,1,ace):g.calls.once(g,"stormReturn")
		g.cards.mark(g,ace,1)
		counters+=1
		grounded+=hits
		exposed=4.5
		ace.alert=0.
		ace.delay=4.5
		g.duo.charge(g,12.)
		g.announced("引雷命中 ×%d    +%d    /    雷兽失衡"%[hits,g.score-before],2.1)
	elif gap>=RADIUS or g.pos.y>=altitude+540.:
		g.announced("脱离雷区    /    CLEAR",1.15)

func fly(g,u,dt:float):
	Evasion.step(g,u,dt)
	var yaw:float=Motion.bearing(g.pos-u.pos)
	var gap:float=u.pos.distance_to(g.pos)
	var flank:=1. if casts%2==0 else -1.
	var slow:bool=exposed>0. or u.armor_time>0.
	var goal:Vector3=g.pos+Vector3.UP*426.
	if slow:
		u.alert=0.
		goal=u.pos+Motion.direction(u.motion.yaw)*1630.
	elif u.alert>0.:
		goal=u.pos+Motion.direction(u.motion.escape,u.motion.rise)*1540.
	elif guiding or gap<1300.:
		goal=Motion.local(g.pos,yaw,flank*1240.,980.,610.)
	elif gap>5100.:goal=g.pos+g.velocity*1.8
	g.steer_plane(u,goal,dt,151. if slow else 324. if gap>3900. else 221.,.65 if slow else 2.12)
	u.motion.yaw=Motion.bearing(u.vel)
	u.motion.pitch=asin(clampf(u.vel.normalized().y,-1.,1.))
	if not guiding and not slow and not u.retreat:g.cues.turn(g,u,dt)

func _fork(g,top:Vector3,base:Vector3,scale:float,seed_:float):
	var prev:=top
	for i in range(1,16):
		var t:=float(i)/15.
		var next:=top.lerp(base,t)
		var z:=i+seed_+floorf(g.time*19.)
		next+=Vector3(sin(z*53.36),0.,cos(z*8.45))*sin(t*PI)*scale*15.
		g.fx.streak(prev,next,scale*3.7,Color(VIOLET,.48))
		g.fx.streak(prev,next,scale,Color("eeffff"))
		prev=next

func render(g):
	if flash>0.:
		var top:=point+Vector3.UP*4400.
		_fork(g,top,point,flash*17.,23.)
		for i in 3:
			_fork(g,point+Vector3.UP*1060.,point+Motion.direction(i*2.1)*182.,flash*7.,i*17.)
		g.fx.orb(point+Vector3.UP*85.,330.*flash,Color(VIOLET,flash))
	if not guiding:return
	var col:=GOLD if locked else VIOLET
	var height:=altitude+540.
	var top:=Vector3(point.x,height,point.z)
	var start:=point+Vector3.UP*9.
	for i in 40:
		var n:=Motion.direction(i*TAU/40.)
		var b:=Motion.direction((i+1)*TAU/40.)
		g.fx.streak(start+n*RADIUS,start+b*RADIUS,6.,col)
		g.fx.streak(top+n*RADIUS,top+b*RADIUS,3.,Color(col,.68))
	# Leave the center of the sightline clear while banking in the field.
	var eye:Vector3=g.planar(-g.cam.global_basis.z)
	var level:=Vector3(point.x,altitude,point.z)
	for i in 8:
		var t:=fposmod(g.time*.56+i*.37,1.)
		var angle:float=deg_to_rad(53.+(i%4)*27.+9.*t)*(1. if i<4 else -1.)
		var anchor:=level+eye.rotated(Vector3.UP,angle)*RADIUS
		var a:=anchor+Vector3.UP*lerpf(-150.,98.,t)
		var bend:=eye.rotated(Vector3.UP,angle+PI*.5)*7.
		var mid:=a+bend+Vector3.UP*18.
		g.fx.streak(a,mid,.72,Color(col,.47))
		g.fx.streak(mid,a-bend*.65+Vector3.UP*41.,.68,Color(col,.42))
	if locked:
		_fork(g,top+Vector3.UP*900.,top,3.,13.)
		if left<1.5:_fork(g,top,top.lerp(point,.4),.9,71.)
	else:
		var ring:Vector3=g.pos+Vector3.DOWN*3.
		for i in 6:
			var heading:float=g.time*1.75+TAU*i/6.
			g.fx.streak(ring+Motion.direction(heading)*32.,ring+Motion.direction(heading+.51)*32.,.21,Color(VIOLET,.55))

func hud(h,g):
	if not guiding or g.map_open or g.cut:return
	var safe:bool=locked and (_distance(g.pos)>RADIUS or g.pos.y>=altitude+540.)
	var ink:=Color("8af4da") if safe else GOLD if locked else VIOLET
	var text:="已脱离" if safe else "加速离开雷圈" if locked else "覆盖 %d    干扰可定点"%nearby if nearby else "引雷至敌阵"
	var y:=165.
	h.box(647,y,306,35,Color("051529ce"))
	h.txt(800,y+23.,"雷兽    /    "+text+"    %.1f"%left,17,ink,true,1)
	h.box(647,y+35.,306.*left/(WAIT if locked else DRAW),2.,ink)

func cinema(g):
	var t:=clampf(1.-g.cut_left/g.cut_duration,0.,1.)
	var sweep:=smoothstep(0.,1.,t)
	var at:Vector3=ace.pos
	var basis:Basis=ace.body.basis
	var eye:Vector3=at+basis*Vector3(lerpf(-44.,-31.,sweep),9.+sweep*9.,lerpf(-46.,24.,sweep))
	g.cam.position=eye
	g.cam.look_at(at+basis*Vector3(-6.,.0,-2.))
	g.cam.rotate_object_local(Vector3.BACK,.07-.14*sweep)
	g.cam.fov=37.+11.*(1.-sweep)
	for s in [-1,1]:
		var wing:Vector3=at+basis*Vector3(10.3*s,.0,4.5)
		g.fx.orb(wing,.41,Color(VIOLET,.63))
		_fork(g,wing,wing+basis*Vector3(s*2.6,sin(t*18.)*2.,8.),.041,11.*s)

func title(h,g):
	h.box(0,0,1600,90,Color("030c19"))
	h.box(0,810,1600,90,Color("030c19"))
	h.accent(73,57,"MISSION  02    /    SUMMIT SIEGE",VIOLET)
	h.txt(1528,57,"A    跳过" if g.host.pad else "ENTER    跳过",16,Color.WHITE,true,2)
	h.draw_texture_rect(g.host.waves.portrait("raiju"),Rect2(116,417,180,180),false)
	h.txt(105,672,"RAIJU  01",44,Color.WHITE,true)
	h.txt(107,718,"雷兽一号    /    引雷",22,VIOLET,true)
	h.radio(873)
