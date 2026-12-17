extends RefCounted
## Escort cover for ONE launch pass. The existing roster, HP and ship
## damage stay unchanged. No escort is spawned to fill an empty slot.
const REACH:=1550.
const OPEN:=1.32
const CYAN:=Color("10ab8e")
var kite
var hunter
var age:=.0
var starts:=0
var broken:=0
var blocked:=0
var next:=.0
var focus:=Vector3.ZERO

func clear():
	kite=null
	hunter=null
	age=.0

func _find(g,f):
	# The opening raid teaches the unprotected red line first.
	if f.finished or f.released or f.operations.active() or g.cut or f.wave<2:return
	var best:=2980.*2980.
	for u in f.skuas:
		var r=f.skuas[u]
		if not u.alive or u.retreat or r.state==2 or r.charge>5.8 or r.get("covered",-1)==r.number:continue
		if g.pos.distance_squared_to(u.pos)>7100.*7100.:continue
		for wing in g.enemies:
			if wing==g.fairies.carrier or not wing.alive or wing.retreat or wing.offline or not wing.name_.begins_with("KITE "):continue
			var d:float=wing.pos.distance_squared_to(u.pos)
			if d>=best:continue
			best=d
			kite=wing
			hunter=u
	if not kite:return
	starts+=1
	f.skuas[hunter].covered=f.skuas[hunter].number
	g.calls.once(g,"iceKite")

func _break(g,f):
	if not hunter:return
	var r=f.skuas.get(hunter)
	if r and r.state!=2:
		# A severed arc forces the raider to abort this pass. All timing
		# and re-entry are handled by its regular retreat state.
		r.state=2
		r.age=.0
		r.exit=f.ships[r.boat].pos+Vector3(r.wing*3290.,1550.,1260.)
		g.fx.burst(hunter.pos,33.)
		g.duo.charge(g,8.)
		g.bonus+=210
		f.stopped+=1
		g.sound.play("switch",-8.,1.17)
		broken+=1
	clear()
	next=2.3

func intercept(g,f,u,magic:bool,own:bool)->bool:
	if not hunter or u!=hunter and u!=kite or not own:return false
	if not hunter.alive or not kite.alive or not f.skuas.has(hunter) or f.skuas[hunter].state==2:return false
	if magic:
		_break(g,f)
		return false
	if age<OPEN or u!=hunter:return false
	# One ordinary impact spends the ward. There is no invisible second layer.
	g.fx.burst(focus,27.)
	g.sound.play("pulse",-10.,1.3)
	blocked+=1
	clear()
	next=2.3
	return true

func steer(g,f,dt:float):
	var side:float=kite.motion.side
	var at:Vector3=hunter.pos+hunter.body.basis*Vector3(245.*side,156.+74.*sin(age),-76.)
	f._turn(g,kite,at,dt,205. if kite.pos.distance_to(at)>600. else 154.,1.41)

func advance(g,f,dt:float):
	next=maxf(.0,next-dt)
	if dt<=0.:return
	if not kite:
		if next>.0:return
		_find(g,f)
		if not kite:
			next=.14
			return
	if not f.skuas.has(hunter) or not hunter.alive or hunter.retreat or f.skuas[hunter].state==2:
		clear()
		return
	if not kite.alive or g.pulse>0. and minf(g.pos.distance_to(kite.pos),g.pos.distance_to(hunter.pos))<=REACH:
		_break(g,f)
		return
	if kite.retreat or kite.pos.distance_squared_to(hunter.pos)>3880.*3880.:
		clear()
		return
	age+=dt
	var width:=smoothstep(.0,OPEN,age)
	var toward:Vector3=hunter.pos.direction_to(g.pos)
	if absf(toward.y)>.99 or toward.is_zero_approx():toward=Vector3.FORWARD
	focus=hunter.pos+toward*53.
	var frame:=Basis.looking_at(toward,Vector3.UP)
	var root:Vector3=kite.pos+kite.body.basis.y*6.
	var tint:=CYAN if age>=OPEN else Color("a9dcff")
	for i in 10:
		var q:=fposmod(i*.1+age*.48,1.)
		var end:=minf(q+.059,1.)
		var bend:=UPPER*sin(q*PI)
		g.fx.streak(root.lerp(focus,q)+bend,root.lerp(focus,end)+UPPER*sin(end*PI),2.45*width+.53,tint)
	for i in 6:
		var v:Vector3=frame*Vector3.RIGHT.rotated(Vector3.BACK,i*PI/3.+age*.57)
		var n:Vector3=frame*Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*PI/3.+age*.57)
		var a:=focus+v*(76.*width)-toward*25.
		var b:=focus+n*(76.*width)-toward*25.
		g.fx.streak(a,b,1.84,tint)
		g.fx.streak(a,focus+v*48.*width,1.2,tint)

const UPPER:=Vector3.UP*78.
