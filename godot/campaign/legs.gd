extends RefCounted
## Stores independent mission boundaries. Only an explicit retry may consume one.
const LIMITS={3:2,4:5}
var records:={}
var pending:=-1
var active:=-1
var restoring:=false

func read(cfg:ConfigFile):
	records.clear()
	for mission in LIMITS:
		var key:=str(mission)
		var data=cfg.get_value("legs_v1",key,"")
		if not data is String or data.is_empty():continue
		if data.sha256_text()!=cfg.get_value("legs_v1",key+"_hash",""):continue
		var d=Marshalls.base64_to_variant(data,false)
		if d is Dictionary and d.get("mission")==mission and d.get("leg",0) in range(1,LIMITS[mission]+1):
			records[mission]=d

func write(cfg:ConfigFile):
	for mission in records:
		var data:=Marshalls.variant_to_base64(records[mission],false)
		cfg.set_value("legs_v1",str(mission),data)
		cfg.set_value("legs_v1",str(mission)+"_hash",data.sha256_text())

func label(mission:int)->String:
	return "%02d-%02d"%[mission,records[mission].leg+1]

func ready(mission:int)->bool:
	return active==mission and records.has(mission)

func capture(a,n:int):
	var g=a.game
	if restoring or not g or g.down or g.health<=0. or g.mission!=a.mission:return
	if n<1 or n>LIMITS.get(g.mission,0):return
	var d:Dictionary=g.ferry.snapshot(g) if g.mission==3 else g.solstice.snapshot(g)
	d.mission=g.mission
	d.leg=n
	d.flight=a.flight_record(n)
	d.special=a.sp_mode
	records[g.mission]=d.duplicate(true)
	active=g.mission
	a.save()

func select(a):
	if not records.has(a.mission):return
	var d:Dictionary=records[a.mission]
	a.start_at=0
	a.plane=d.flight.plane
	a.pilot=d.flight.pilot
	a.difficulty=d.flight.difficulty
	a.sp_mode=d.special
	pending=a.mission

func begin(a):
	active=-1
	var consume:bool=pending==a.mission and records.has(pending)
	pending=-1
	if not consume:return
	restoring=true
	var g=a.game
	var d:Dictionary=records[g.mission].duplicate(true)
	var flight:Dictionary=d.flight
	if g.cut=="takeoff":g.skip()
	g.calls.pending.clear()
	g.calls.seen.clear()
	g.target=null
	g.lock=0.
	g.scan=0.
	g.duo.focus(null)
	g.selection.clear()
	g.selection.pinned=null
	g.apply_flight_record(flight)
	for u in g.friends.duplicate():
		if u.kind!="FALCON":continue
		var hp:float=flight.wing[u.site]
		if hp>0.:
			u.hp=hp
		else:
			u.alive=false
			u.body.queue_free()
			g.friends.erase(u)
			g.sound.remove_wing(u.site)
	if g.mission==3:
		g.pos=Vector3(0.,1140.,d.lane+1450.)
		g.hero.position=g.pos
		g.hero.basis=Basis.IDENTITY
		g.front=Vector3.FORWARD
		g.up=Vector3.UP
		g.velocity=g.front*g.speed
		g.control.reset(g)
		g.ferry.restore(g,d)
	else:
		g.solstice.restore(g,d)
	g.duo.pod_rotation=g.hero.basis
	g.pilot.position=g.hero.to_global(g.duo.offset)
	g.pilot.basis=g.hero.basis
	g.rider.basis=g.hero.basis
	g.orders.setup(g)
	g.camera_reset=true
	g.camera_view(0.)
	active=g.mission
	restoring=false
