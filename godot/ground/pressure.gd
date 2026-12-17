extends RefCounted
## Short-lived reservations keep the ribbons legible in a large roster.
## The same charge clock is shared with airborne patrols.
var until:=-1.
var subjects:={}
var selected:=[]
var camp_posts:=[]
var review:=-1.
var exchange:=[.5,1.1]
var turn:=[0,1]
var casters:=[]
var galleries:=[]
var lanterns:=[]
var serial:=0

func setup(g):
	var outpost:=0
	var camp:=0
	for u in g.enemies:
		if u.kind=="HANGAR" or u.air: continue
		if u.owner_ or u.kind=="RELAY":
			if u.owner_ and u.owner_.kind=="CORE":
				u.delay=.25+outpost*.16
				outpost+=1
			else:
				camp_posts.append(u)
				u.camp=camp>>2
				u.delay=.36+(camp%4)*.19+(u.camp%3)*.12
				camp+=1
		register(u)

func register(u):
	u.cued=true
	var type:String=u.kind
	if u.sail: type="AA" if u.radius==23 else "FLAK" if u.radius==35 else "SAM"
	if type=="RELAY": type=["AA","FLAK","SAM"][u.camp%3]
	if type in ["AA","CIWS"]: lanterns.append(u)
	elif type=="SAM": casters.append(u)
	else: galleries.append(u)

func cancel(g,u):
	if g.cues.source==u: g.cues.source=null
	if g.lock_warning==u:
		g.lock_warning=null
		g.lock_progress=0.
	subjects.erase(u)
	selected.erase(u)
	camp_posts.erase(u)
	lanterns.erase(u)
	casters.erase(u)
	galleries.erase(u)
	u.stream={}

func _visible(u):
	return u.alive and not u.offline and not u.retreat

func _open(g,u):
	return _visible(u) and (u.drive<0. or g.ridge.age-u.drive>=1.26)

func _assign(g):
	var near:=[]
	var wing:=[]
	var squad:=[]
	for f in g.friends:
		if f.alive and f.site>=2: squad.append(f)
	for u in lanterns:
		if not _open(g,u): continue
		var d:float=g.aim(u).distance_to(g.pos)
		if d>4380. or d<67.: continue
		var rank:float=d-(290. if u.stream else 0.)
		if d<2660.: near.append([rank,u])
		if squad: wing.append([rank,u])
	near.sort_custom(func(a,b):return a[0]<b[0])
	wing.sort_custom(func(a,b):return a[0]<b[0])
	var keep:=1 if near.size()>1 and wing.size()==near.size() else 0
	var count:=mini([2,4,5][g.host.difficulty],near.size()-keep)
	var next:={}
	for i in count: next[near[i][1]]=null
	for row in wing:
		if next.size()>=5: break
		var u=row[1]
		if next.has(u): continue
		var best
		var cost:=INF
		for f in squad:
			var d:float=f.pos.distance_to(g.aim(u))
			if d<120. or d>3940.: continue
			var priority:float=d-(650. if u.stream and u.stream.ally==f else 0.)+((f.site+u.slot)%6)*126.
			if priority<cost:
				cost=priority
				best=f
		if best: next[u]=best
	for u in subjects:
		if not next.has(u): u.stream={}
	subjects=next
	until=g.time+.22

func _review(g):
	selected.clear()
	# Floating shrines keep their physical anchor on the terrain. Their
	# visible crest is also the source of the warning and the range check.
	for u in camp_posts:
		if _open(g,u) and g.aim(u).distance_squared_to(g.pos)<12250000.:selected.append(u)
	selected.sort_custom(func(a,b):return g.aim(a).distance_squared_to(g.pos)<g.aim(b).distance_squared_to(g.pos))
	selected=selected.slice(0,[4,6,8][g.host.difficulty])
	review=g.time+.45

func _blooms(g,u,dt:float):
	u.delay=maxf(0.,u.delay-dt*g.cues.tempo)
	if not _open(g,u) or g.ridge.pulse or u.camp>=0 and not u in selected and not u.stream: return
	var p:Vector3=g.aim(u)
	var distance:=p.distance_to(g.pos)
	if distance<455. or distance>2050.:
		u.stream={}
		return
	if not u.stream:
		if u.delay>0. or g.cues.t<g.cues.next_curtain: return
		u.stream={"aim":g.pos,"time":.43}
		g.cues.next_curtain=g.cues.t+maxf(2.45,2.8/g.cues.tempo)
		u.delay=4.2
		u.flash=.7
		return
	u.flash=.65
	u.stream.time-=dt
	if u.stream.time>0.: return
	var dir:Vector3=(u.stream.aim-p).normalized()
	var shift:=dir.cross(Vector3.RIGHT if absf(dir.y)>.999 else Vector3.UP).normalized()*146.
	for side in [-1.,1.]:
		var d:Vector3=u.stream.aim-p+shift*side
		g.launch_shot(p,d,null,"DRUM",2,6.)
		var bead=g.projectiles.back()
		bead.color=Color("ff8530")
		bead.v=d.normalized()*435.
		bead.radius=12.
		bead.left=d.length()/435.
	g.fx.orb(p,17.,Color("ff8530"))
	u.flash=1.
	u.stream={}

func _backdrop(g,k:int):
	if exchange[k]>g.time: return
	exchange[k]=g.time+.78
	turn[k]+=1
	if turn[k]%3!=0 or casters.is_empty(): return
	var count:=0
	for s in g.projectiles:
		if s.side==2 and s.who and s.guided: count+=1
	if count>=2:return
	for i in casters.size():
		var u=casters[(i+turn[k]*5)%casters.size()]
		if g.cues.source==u or not _open(g,u) or (u.camp>=0)!=(k==1): continue
		for f in g.friends:
			if f.site<2 or not f.alive: continue
			if g.cues.in_range(g.aim(u).distance_to(f.pos)) and g.clear_path(g.aim(u),f.pos):
				g.cues.cast(g,u,f)
				return

func step(g,dt:float):
	if dt<=0. or g.ridge.complete: return
	for u in g.enemies:
		if u.flash>0.: u.flash=maxf(0.,u.flash-4.*dt)
	if g.cues.paused:
		for u in subjects: u.stream={}
		for u in galleries: u.stream={}
		subjects.clear()
		until=0.
		return
	if g.time>=until: _assign(g)
	if g.time>=review: _review(g)
	for u in subjects:
		var ally=subjects[u]
		if not _open(g,u) or ally and not ally.alive: continue
		g.bastion.lamps.stream(g,u,ally,u.kind=="CIWS",dt)
		if u.flash>.6: g.fx._sprite(1,g.aim(u),13.,Color("ffb854",u.flash*.73),3.,2.)
	for u in galleries:
		if g.aim(u).distance_squared_to(g.pos)>5600000.:
			u.stream={}
			u.delay=maxf(0.,u.delay-dt*g.cues.tempo)
			continue
		_blooms(g,u,dt)
	var reserved
	for u in casters:
		if not _open(g,u): continue
		var active:bool=g.cues.source==u
		if not active and (g.cues.source or g.cues.t<g.cues.next_pair or g.cues.occupied>g.host.difficulty or u.camp>=0 and not u in selected or not g.cues.in_range(g.aim(u).distance_to(g.pos))):
			u.delay=maxf(0.,u.delay-dt*g.cues.tempo)
			continue
		g.cues.turn(g,u,dt)
		if g.cues.source==u:
			u.flash=.25+.56*g.cues.progress
			if not active:reserved=u
		elif active:u.flash=1.
	if reserved:
		casters.erase(reserved)
		casters.append(reserved)
	for i in 2: _backdrop(g,i)
