extends RefCounted
## One order for automatic acquisition and the first deliberate tap.
## Never swap a manual selection as a side effect of sorting other units.
var serial:=-1
var last:=-10.
var visited:={}
var history:=[]
var previous
var switched:=-10.
var hidden_since:=-1.
var form:=false
var pinned
var check_at:=-1.
var as_pilot:=false
var last_pick

func clear():
	visited.clear()
	last=-10.
	previous=null

func valid(g,u)->bool:
	return u and u.alive and not u.offline and not u.retreat and not u.friend and u in g.enemies

func in_range(g,u)->bool:
	var r:float=g.reach(u)
	return g.pos.distance_squared_to(g.aim(u))<=r*r

func rank(g,u,rel:Vector3,d:float)->float:
	# Physical metres, not a fraction of lock range. The maximum penalty
	# for a contact directly behind is 60 m in the jet, 24 m on foot.
	var cosine:float=clampf(g.front.dot(rel)/maxf(1.,d),-1.,1.)
	var tie:float=(1.-cosine)*.5
	if g.objective(u):tie-=.12
	if u.important:tie-=.09
	if u.kind=="JAMMER" or u==g.link or u==g.cues.source:tie-=.13
	if g.human and u.armor>0. and u.guard<=0.:tie-=.18
	if g.mission==3 and g.ferry and g.ferry.danger==u:tie-=.2
	return d+tie*(24. if g.human else 60.)

func nearby(g):
	var best=null
	var cost:=INF
	for u in g.enemies:
		if not u.alive or u.offline or u.retreat or u.friend:continue
		var rel:Vector3=g.aim(u)-g.pos
		var cap:float=g.reach(u)
		if rel.length_squared()>cap*cap:continue
		var value:=rank(g,u,rel,rel.length())
		if value>=cost or not g.visible_contact(g.pos,u):continue
		cost=value
		best=u
	return best

func remember(g,old,undo:bool):
	if not undo and valid(g,old):
		history.push_back(old)
		if history.size()>32:history.pop_front()
	switched=g.time
	hidden_since=-1.
	pinned=g.target

func back(g):
	while history:
		var u=history.pop_back()
		if u!=g.target and valid(g,u) and g.visible_contact(g.pos,u):
			clear()
			return u
	return null

func sight(g):
	# The centre of the view is also usable with a freely rotated camera.
	var aim:Vector3=-g.cam.global_basis.z
	var best=null
	var cost:=INF
	for u in g.enemies:
		if not u.alive or u.offline or u.retreat or u.friend:continue
		var delta:Vector3=g.aim(u)-g.cam.global_position
		var dot_:float=aim.dot(delta.normalized())
		if dot_<.9744:continue
		var value:float=1.-dot_+minf(.0015,delta.length()*.00000022)
		if value<cost and g.visible_contact(g.pos,u):
			cost=value
			best=u
	if best:clear()
	return best

func choose(g):
	# Refresh distances, reach and line of sight every time. A roll or
	# crossing flight cannot bring back a unit just passed in this burst.
	var now:float=g.time
	if now<last or now-last>2.25 or previous!=g.target or serial!=g.phase or form!=g.human:
		clear()
	serial=g.phase
	form=g.human
	if valid(g,g.target):visited[g.target.slot]=true
	var list:=[]
	for u in g.enemies:
		if not u.alive or u.offline or u.retreat or u.friend or u==g.target:continue
		var rel:Vector3=g.aim(u)-g.pos
		var d:=rel.length()
		var escort:bool=g.mission==1 and not g.expert and not g.human and g.target and g.target.kind=="CORE" and u.kind=="INTERCEPTOR" and u.site==g.target.site and rel.normalized().dot(g.front)>.74
		var tier:int=-1 if escort else int(d>g.reach(u))
		list.append([int(visited.has(u.slot)),tier,rank(g,u,rel,d),u.slot,u])
	list.sort_custom(func(a,b):
		for i in 4:
			if a[i]!=b[i]:return a[i]<b[i]
		return false)
	for row in list:
		var u=row[4]
		if not g.visible_contact(g.pos,u):continue
		if row[0]:
			visited.clear()
			if valid(g,g.target):visited[g.target.slot]=true
		last=now
		previous=u
		visited[u.slot]=true
		return u
	return null

func assist(g,preferred=null):
	clear()
	pinned=null
	var candidate=nearby(g)
	if not candidate and valid(g,preferred) and g.visible_contact(g.pos,preferred):candidate=preferred
	if not candidate:candidate=choose(g)
	if not candidate and valid(g,preferred):candidate=preferred
	clear()
	hidden_since=-1.
	if candidate!=g.target:
		g.target=candidate
		g.lock=0.
		g.scan=0.
		g.duo.focus(candidate)
	last_pick=g.target
	check_at=g.time+.26
	as_pilot=g.human

func update(g):
	if not valid(g,g.target):
		g.target=null
		pinned=null
		if g.enemies and not g.phase_done:assist(g)
		return
	if pinned==g.target or g.lock_cam or g.tracking or g.duo.recall or g.phase_done:return
	# The assisted ground approach actually steers the aircraft. Don't
	# jerk it across a mountain when something else pops into range.
	if not g.expert and not g.human and g.mission==1:return
	if last_pick==g.target and as_pilot==g.human and g.time<check_at:return
	last_pick=g.target
	as_pilot=g.human
	check_at=g.time+.26
	if in_range(g,g.target):
		if g.visible_contact(g.pos,g.target):
			hidden_since=-1.
			return
		# Ignore a brief terrain crossing. Never take over a manual pin.
		if hidden_since<0.:hidden_since=g.time
		if g.time-hidden_since<.55:return
	assist(g,g.target)
