extends RefCounted
## Two pairs of magical lanterns. Each strand belongs to one lamp for
## instant cancellation when its node drops, even mid-frame.
var quiet_until:=0.
var sweep:=false

func stop(g,u):
	u.stream={}
	u.flash=0.
	for s in g.projectiles:
		if s.deck_id==u.deck_id: s.left=0.

func tick(g,dt:float):
	var active:bool=not g.storm_pattern.pattern.is_empty() or g.special_attack.live
	if active and not sweep:
		for s in g.projectiles:
			if s.deck_id>=0 and not s.who: s.left=0.
	sweep=active
	if active or g.pulse>0. or g.bastion.open>0.: quiet_until=g.time+.57
	var clear:bool=g.time>=quiet_until and g.detach<=0. and g.return_t<=0. and not g.duo.recall
	var best=[null,null]
	var ranks=[INF,INF]
	for u in g.bastion.watch:
		if not u.alive: continue
		if u.offline:
			u.fuse_left-=dt
			if u.fuse_left<=.000001: g.destroy(u,true)
			else: sparks(g,u)
			continue
		var close:int=int(u.deck_id>=2)
		var last:bool=not u.stream.is_empty() and not u.stream.ally
		var d:float=u.pos.distance_to(g.pos)
		var rank:float=d-(225. if last else 0.)
		if d>=88. and d<([2630.,1510.] if last else [2410.,1370.])[close] and rank<ranks[close]:
			best[close]=u
			ranks[close]=rank
		if g.target and g.target.kind=="SEAL" and g.target.socket==u.socket: sparks(g,u)
	for u in g.bastion.watch:
		if not u.alive or u.offline: continue
		var near:bool=u.deck_id>=2
		var d:float=u.pos.distance_to(g.pos)
		u.flash=maxf(0.,u.flash-5.*dt)
		if g.pulse>0 or d>(1700. if near else 4070.) or d<88. or g.bastion.age<.26+.13*u.deck_id:
			u.stream={}
			continue
		var chosen:bool=clear and (u==best[1] if near else u==best[0] and (not best[1] or g.host.difficulty>0))
		var ally
		if not chosen:
			for slot in [[4,5,2,3][u.deck_id],u.deck_id%2]:
				for friend in g.friends:
					if friend.alive and friend.site==slot and friend.kind=="FALCON":
						ally=friend
						break
				if ally: break
			if not ally or u.pos.distance_to(ally.pos)>(2120. if near else 4270.):
				u.stream={}
				continue
		stream(g,u,ally,near,dt)

func stream(g,u,ally,near:bool,dt:float):
	var origin:Vector3=g.aim(u)
	var slot:int=u.deck_id if u.deck_id>=0 else u.slot
	var goal:Vector3=ally.pos if ally else g.pos
	if not u.stream or u.stream.ally!=ally:
		u.stream={"ally":ally,"aim":goal,"next":.19+.022*(slot%7),"age":0.,"step":0,"sound":0.}
	var c=u.stream
	c.age+=dt
	c.aim=c.aim.lerp(goal,1.-exp(-3.75*dt))
	c.next-=dt
	u.flash=clampf(.43+.34*cos(c.age*18.)+.24*(1.-smoothstep(0.,.2,c.next)),0.,1.)
	if c.next>.000001: return
	var d:float=goal.distance_to(origin)
	var period:float=([.061,.044,.04] if near else [.092,.074,.063])[g.host.difficulty]
	if c.sound<=c.age:
		c.sound=c.age+.48
		var far:=smoothstep(240.,3650.,origin.distance_to(g.pos))
		g.sound.play("gun",-16.-19.*far,1.06 if near else .76)
	for n in 4:
		if c.next>.000001: break
		var phase:float=slot*2.412+c.age*2.13
		var delta:=Vector3(cos(phase)*18.,sin(phase*1.36)*13.,sin(phase)*18.)*clampf(d/820.,.36,1.)
		var v:Vector3=(c.aim-origin+delta).normalized()*833.
		g.launch_shot(origin-v*c.next,v,ally,"AA",2,2.25 if near else 2.7)
		var s=g.projectiles.back()
		s.v=v
		s.deck_id=u.deck_id
		s.ground_stream=g.mission==1
		s.close_lamp=near
		s.bead=c.step
		s.left=minf(5.18,(d+350.)/833.)
		s.radius=1.65
		s.color=Color("9cbdff" if near else "ff963e" if ally else "ffbc58")
		c.step+=1
		c.next+=period
	if c.next<0.: c.next=period
	u.flash=1.

func draw(g,s,p:Vector3):
	var d:float=p.distance_to(g.pos)
	var near:bool=s.deck_id>=2 or s.close_lamp
	var w:float=(1.61 if s.bead%5==0 else 1.23)*clampf(d/920.,.14,2.5)
	var fade:float=(.68 if s.who else 1.)*smoothstep(9.,65.,d)*smoothstep(0.,.18,s.left)
	if fade<.01: return
	var end:Vector3=p-s.v*minf(minf(s.age,.024 if near else .041),.00036*d)
	g.fx._line(0,p,end,w*2.25,.03,Color("7b22ff" if near else "ff4310",fade*.65),2.16)
	g.fx._line(0,p,end,w,.13*w,Color(s.color,fade),3.54)
	if s.bead%5==0: g.fx._sprite(1,p.lerp(end,.42),w*6.,Color(s.color,.58*fade),0.,1.)

func sparks(g,u):
	var a:Vector3=g.bastion.seals[u.socket].station
	var t:float=1.-u.fuse_left/(.17 if u.deck_id>=2 else .38) if u.offline else fposmod(g.time*.59,1.)
	var gain:float=1. if u.offline else .54
	var w:=clampf(g.pos.distance_to(u.pos)*.00087,.8,3.)
	var prev:Vector3=g.boss.body.transform*a
	for i in range(1,17):
		var v:=i/16.
		var point:Vector3=a.lerp(u.station,v)+Vector3(0,32 if u.deck_id<2 else -18,59)*(4.*v*(1.-v))
		var p:Vector3=g.boss.body.transform*point
		var h:=maxf(0.,1.-absf(v-t)*5.)
		g.fx._line(0,prev,p,w*(3.+3.*h),w*3.,Color("ff882a",gain*(.19+.35*h)),2.)
		g.fx._line(0,prev,p,w*(1.+h),w,Color("ffedac",gain*(.62+.38*h)),1.7)
		if absf(v-t)<.032: g.fx._sprite(1,p,46. if u.offline else 12.,Color("ff9c2f",gain*.69),0.,4.)
		prev=p
