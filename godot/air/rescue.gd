extends RefCounted
## A pursuit borrows two live aircraft. Neither the clock nor the call itself
## deals damage, changes the current target or adds a mission objective.
const M=preload("res://air/motion.gd")
const ALERT=Color("ffd386")
const CLEAR=Color("89efc2")
var wing
var foe
var active:bool:
	get: return wing!=null
var next_check:=11.
var since:=0.
var fire_at:=0.
var damage:=0.
var saved:=0
var serial:=0
var previous:=-1
var section:=-1
var notice:=""
var notice_end:=0.

func _valid(g)->bool:
	return active and wing.alive and foe.alive and not foe.retreat and not foe.offline and foe in g.enemies and wing in g.friends and not g.down and not g.cut and not g.phase_done and not g.air.pending and section==g.phase*32+g.part and g.time<since+17.

func focus(g):
	if not _valid(g):
		g.announced("目前没有友机呼救",.92)
		return
	if g.target!=foe:
		g.target=foe
		g.lock=0.
		g.duo.focus(foe)
	g.sound.play("move",-10,1.15)

func _cue(g,clear:bool):
	var audio=g.sound
	audio.play("ok" if clear else "danger",-11 if audio.duration>0 else -7,1.16 if clear else .85)
	# Only Falcon 02 has these two lines. Never delay the scripted channel.
	if wing.site!=1 or audio.duration>0. or audio.spoken or audio.shout_time>0. or g.host.radio_level<=0.: return
	var key:="clearOne" if clear else "warn"
	if not audio.available(key): return
	var waiting:Array=g.calls.pending
	if waiting and waiting[0][0]-(g.stage_time-g.calls.began)<audio.airtime(key)+.4: return
	for cue in waiting:
		if cue[1]==key:return
	for line in g.host.waves.entries.slice(-12):
		if line.get("key","")==key:return
	audio.voice(key)

func end(g,clear:=false):
	if not active:return
	var flight:Dictionary=foe.motion
	if flight and flight.partner==wing: flight.partner=null
	if clear:
		if flight and foe.hp>0:
			flight.stage="cross"
			flight.age=0.
			flight.heading=flight.yaw
			flight.climb=flight.pitch
			flight.sweep=-1 if wing.site%2 else 1
			flight.duration=2.1
			foe.delay=maxf(foe.delay,2.35)
		# Do not mutate the array while the collision integrator is iterating it.
		for s in g.projectiles:
			if s.pursuit==serial:s.left=0.
		g.orders.thanks(g,wing)
		saved+=1
		var old:float=g.duo.sync
		g.duo.charge(g,25.)
		var credit:=roundi(g.duo.sync-old)
		notice=wing.name_+"  ·  已脱险"+("    共鸣 +%d"%credit if credit else "")
		notice_end=g.time+2.45
		_cue(g,true)
		if g.host.album.game==g:g.host.album.events.append([g.time,wing.name_+" 脱险",false])
	wing=null
	foe=null

func hit(g,unit,value:float,own:bool,assistance:bool):
	if unit!=foe or assistance or not own and g.orders.target!=foe:return
	if not _valid(g):return
	damage+=value
	if damage>=34. or unit.hp<=0.:end(g,true)

func step(g):
	if active:
		if not _valid(g):end(g)
		else:foe.motion.partner=wing
		return
	if g.record_mode!="air" or g.phase>=6 or g.air.pending or g.phase_done or g.cut or g.down or g.time<next_check or g.stage_time<7.:return
	next_check=g.time+.9
	if g.air.age<3. or g.air.scene in ["convoy","recon"] or g.storm_pattern.pattern or g.clearance.alert or g.health<=25. or g.order==1 or g.detach>0. or g.return_t>0. or g.duo.recall or g.warning_eta<1.8:return
	var best:=INF
	for u in g.enemies:
		if not u.alive or u.retreat or u.offline or not u.motion or u.launch>0. or u.motion.runner or u.important or u.raider or u.hp<.57*u.health:continue
		if u==g.fairies.carrier or u==g.target or u==g.orders.target or u==g.cues.source or u==g.sigil.active.get("source") or u.alert>0. or u.motion.stage=="entry":continue
		if not (u.aux or u.kind=="BANDIT"):continue
		var distance:float=u.pos.distance_to(g.pos)
		if distance>2700. or distance<320.:continue
		for a in g.friends:
			if a.kind!="FALCON" or not a.alive or g.time<a.hit_at+1.2 or g.orders.wing[a.site].under_fire>g.duo.simulation_time or a.hp<=22. or a.pos.distance_squared_to(g.pos)>1580.*1580.:continue
			var line:Vector3=a.pos-u.pos
			var d:=line.length()
			if d<350. or d>1910.:continue
			var cost:=absf(d-950.)+distance*.19-210.*line.normalized().dot(u.vel.normalized())
			cost+=(-305. if u.motion.partner==a else 0.)+(-96. if a.site==1 else 0.)+(900. if a.site==previous else 0.)
			if cost<best:
				best=cost
				wing=a
				foe=u
	if not active:return
	serial+=1
	previous=wing.site
	section=g.phase*32+g.part
	since=g.time
	next_check=since+68.
	fire_at=since+6.
	damage=0.
	foe.motion.partner=wing
	_cue(g,false)

func run_in(g)->Vector3:
	var age:float=g.time-since
	var right:float=(1. if wing.site%2 else -1.)*cos(minf(3.14,age*.47))
	var frame:=M.attitude(M.bearing(g.front),clampf(asin(clampf(g.front.y,-1.,1.)),-.32,.32))
	var path:Vector3=(g.pos+frame*Vector3(175.*right,85.+55.*sin(age*.81),-610.)-wing.pos)*.78+g.velocity
	return path.normalized()*clampf(path.length(),125.,g.duo.CRUISE[g.host.plane]*1.22)

func fire(g):
	if g.time<fire_at or g.cues.paused or foe.alert>0. or not wing.alive:return
	var line:Vector3=wing.pos-foe.pos
	var d:=line.length()
	if d<110. or d>1700. or line.normalized().dot(foe.vel)<.52*foe.vel.length():return
	var start:int=g.projectiles.size()
	if g.cues.in_range(d):g.cues.cast(g,foe,wing)
	else:g.cues.streak(g,foe,wing)
	for i in range(start,g.projectiles.size()):g.projectiles[i].pursuit=serial
	fire_at=g.time+3.18
	foe.delay=g.cues.delay(foe)

func draw(h,g):
	if g.mission!=0 or g.cut or g.map_open:return
	var text:=""
	var color:=ALERT
	if g.time<notice_end:
		text=notice
		color=CLEAR
	elif _valid(g):
		var pad:bool=g.host.pad
		var hint:="[视图+→] 锁定追兵" if pad else "[7] 锁定追兵"
		if g.target==foe:hint="齐攻追兵中" if g.orders.target==foe else "[视图+↑] 齐攻" if pad else "[6] 齐攻"
		if g.recharge<=0. and wing.pos.distance_to(g.pos)<=(610. if g.human else 1030.):
			hint+=("    [↑]" if pad else "    [R]")+(" 结界掩护" if g.human else " 干扰掩护")
		text=wing.name_+" 求援    "+hint
	else:return
	var width:float=h.heavy.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+38.
	h.box(800.-width*.5,817.,width,35.,Color("031923df"))
	h.center(841,text,18,color,true)
