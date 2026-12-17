extends RefCounted
## One visible warning at a time for the air campaign. Other flights can
## continue their own duels during its one-second animation.
var t:=0.
var next_pair:=.94
var next_shot:=1.18
var next_curtain:=1.75
var wave:=0
var tempo:=1.
var source
var progress:=0.
var paused:=false
var occupied:=0

func reset(g):
	source=null
	progress=0.
	g.inbound.clear()
	g.lock_progress=0.

func begin(g,dt:float):
	t+=dt
	tempo=[.82,1.,1.24][g.host.difficulty]
	occupied=0
	for s in g.projectiles:
		if s.side==2 and not s.who and s.guided and not s.cold:
			occupied+=1
	paused=g.phase_done or g.air.pending or g.down or g.pulse>0. or g.beam_time>0. or g.special_attack.live or g.air.rivals.live
	if source and (paused or not source.alive or source.retreat or source.armor_time>0. or not in_range(g.aim(source).distance_to(g.pos))):
		source=null
		progress=0.

func in_range(d:float):
	return d>=390. and d<=3430.

func delay(u):
	return randf_range(1.48,2.19) if u.important else randf_range(2.65,4.25) if u.aux else randf_range(1.92,2.73)

func mount(g,u,dt:float):
	if g.bastion.open>0. or g.storm_pattern.pattern:
		if source==u: source=null
		return
	u.cued=true
	turn(g,u,dt)

func turn(g,u,dt:float):
	if paused or u.armor_time>0. or u==g.fairies.carrier: return
	if g.mission==0 and u.air and u.important and u!=source and not g.training_active():
		if not g.squad.can_offer(u,t-next_pair>.95):return
	var origin:Vector3=g.aim(u) if not u.air else u.pos
	var dist:float=g.pos.distance_to(origin)
	if dist>3590. or dist<112.: return
	var ally=u.motion.partner if u.motion else null
	if ally and not ally.alive: ally=null
	var core:bool=u.kind=="FORTRESS"
	var mount_:bool=core or u.kind in ["SEAL","GATE"]
	var busy:bool=u.aux and ally!=null and u.beat%3!=2
	var free:bool=occupied<=g.host.difficulty
	if not u.cued:
		# Keep the opening dialogue and the tutorial's first warning in sync.
		u.cued=true
		u.delay=[1.21,1.75,2.14][u.site] if g.mission==0 and g.phase==0 and g.part==0 and not u.aux and u.site in [0,1,2] else randf_range(.9,3.3)
	u.delay-=dt*tempo
	if u==source:
		if busy:
			source=null
			return
		u.delay=maxf(.24,u.delay)
		progress+=dt
		if progress>=.999999:
			source=null
			if free and g.clear_path(origin,g.pos):
				cast(g,u,null)
				occupied+=1
		else:
			g.lock_warning=u
			g.lock_progress=progress
		return
	if u.delay>0.: return
	if not busy and not source and t>=next_pair and dist>=408. and in_range(dist) and free and g.clear_path(origin,g.pos):
		g.lock_warning=u
		g.lock_progress=0.
		source=u
		progress=0.
		next_pair=t+maxf(1.24,(2.8 if g.mission==1 and not u.air else 2.28 if core else 3.32 if mount_ else 2.11 if u.important else 3.32)/tempo)
		u.delay=.88 if core else randf_range(1.92,2.73) if mount_ else delay(u)
		return
	if g.mission==1 and not u.air: return
	if (mount_ or u.important and u.beat%3==2) and t>=next_curtain and dist>265.:
		curtain(g,u)
		next_curtain=t+(2.43 if core else 3.65)/tempo
	elif mount_:
		u.delay=.26 if u.kind=="GATE" else .22
		return
	elif not busy and dist<2140. and t>=next_shot:
		streak(g,u,null)
		next_shot=t+(1.04 if u.important else 1.8)/tempo
	else:
		if not ally and g.friends:
			ally=g.friends[posmod(u.site+u.beat*3,g.friends.size())]
		if not ally or not ally.alive or ally.kind!="FALCON":
			u.delay=.26
			return
		var d:float=u.pos.distance_to(ally.pos)
		if u.beat%2==0 and in_range(d): cast(g,u,ally)
		elif d<1860.: streak(g,u,ally)
		else:
			u.delay=.26
			return
	u.delay=.88 if core else randf_range(1.92,2.73) if mount_ else delay(u)

func cast(g,u,ally):
	var origin:Vector3=g.aim(u) if not u.air else u.pos
	var ray:Vector3=(ally.pos if ally else g.pos)-origin
	g.launch_shot(origin,ray,ally,"MSL",2,8.4)
	var s=g.projectiles.back()
	s.pattern=true
	s.phase=u.phase+u.beat*2.4
	s.v=ray.normalized()*(540. if ally else 475.)
	s.left=6.95
	s.radius=5.4
	s.color=Color("ff4114")
	u.beat+=1
	g.fx.orb(origin,12.,Color("ff9930"))
	if not ally or u.pos.distance_to(g.pos)<1700.: g.sound.play("missile",-19 if ally else -14,.9)

func streak(g,u,ally):
	var delta:Vector3=(ally.pos if ally else g.pos)-u.pos
	var dir:=delta.normalized()
	var across:=dir.cross(Vector3.RIGHT if absf(dir.y)>.999 else Vector3.UP).normalized()
	var n:=5 if u.important else 3
	for i in n:
		var beam:=delta+across*(15. if u.beat%2==0 else -15.)*(i-(n-1)*.5)
		g.launch_shot(u.pos-dir*28.*i,beam,ally,"AA",2,3.35)
		var s=g.projectiles.back()
		s.v=beam.normalized()*795.
		s.left=3.2
		s.radius=2.25
		s.color=Color("ffac48")
	u.beat+=1
	if g.aa_sfx<=0. and u.pos.distance_to(g.pos)<1500.:
		g.sound.play("gun",-17,.77)
		g.aa_sfx=.105

func curtain(g,u):
	var origin:Vector3=g.aim(u) if not u.air else u.pos
	var line:Vector3=g.pos-origin
	var a:float=[-.37,.68,.12,1.24][wave%4]
	wave+=1
	var dir:=line.normalized()
	var side:=dir.cross(Vector3.RIGHT if absf(dir.y)>.999 else Vector3.UP).normalized()
	var v:=side*cos(a)+side.cross(dir)*sin(a)
	var pace:=clampf(190.+line.length()*.061,236.,369.)
	for sign_ in [-1.,1.]:
		for i in (8 if u.kind=="FORTRESS" else 6 if u.kind=="SEAL" else 4):
			var lane:Vector3=line+v*sign_*(44.+21.*i if u.kind=="FORTRESS" else 57.+27.*i)
			g.launch_shot(origin,lane,null,"RIBBON",2,5.2)
			var s=g.projectiles.back()
			s.v=lane.normalized()*pace
			s.radius=6.45
			s.left=minf(11.,line.length()/pace+2.1)
			s.color=Color("9844fd") if sign_<0. else Color("ff2360")
	u.beat+=1

func animate(g,s,dir:Vector3,d:float,dt:float):
	# The last arc of this pattern is committed. A dash should clear it.
	if d<295. or s.age>4.9 or not s.who and (g.pulse>0. or (g.dash_time>0. and g.dash>g.rider.REARM-g.rider.EVADE) or g.control.high>.62 and d<630.):
		s.cold=1.
	if s.cold: return
	var sweep:=.23*sin(s.age*3.32+s.phase)*smoothstep(320.,1240.,d)
	var tangent:=dir.cross(Vector3.RIGHT if absf(dir.y)>.999 else Vector3.UP).normalized()
	var pace:=540. if s.who else 475.
	s.v=s.v.lerp((dir+tangent*sweep).normalized()*pace,1.-exp(-4.25*dt)).normalized()*pace
