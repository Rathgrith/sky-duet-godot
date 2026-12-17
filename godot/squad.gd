extends RefCounted
## Formation controller for the original Sky Duet ace groups.
## The sortie still owns each aircraft's flight integration and evasion.
const TEMPO := [.82,1.,1.24]
const CROWN_PERIOD := [5.6,6.2,5.4]
const LINK_DISTANCE := 2050.
const OPENING := 4.

class PathState:
	var role := "solo"
	var buddy
	var side := 1.
	var index := 0
	var vertical := false
	var offset := 0.
	var age := 0.
	var passes := 0
	var leave := 0.
	var rejoin := 0.
	var exit_point := Vector3.ZERO
	var course := Vector3.FORWARD
	var cruise := 155.
	var turn_rate := 0.
	var level := 0.

# Exposed for the radio scheduler. Only a live Crown flight has a phase.
var phase := -1
var turn := 0
var wings := 0
var until := 0.
var directive := ""
var attacker
var marked

var _paths := {}
var _live := []
var _escorts := []
var _section := -1
var _orientation := Basis.IDENTITY
var _elapsed := 0.
var _step := 0.
var _broken_turn := -1
var _previous_guard := 0.
var _previous_hp := 0.
var _surge := -1.
var _rupture := -1.
var _break_from := Vector3.ZERO
var _break_to := Vector3.ZERO

func _unlink(g):
	g.link = null
	g.link_clock = 0.
	_previous_guard = 0.
	_previous_hp = 0.
	_surge = -1.

func _reset(g):
	_unlink(g)
	_live.clear()
	_escorts.clear()
	_paths.clear()
	attacker = null
	marked = null
	_section = g.phase
	_orientation = Basis.looking_at(g.planar(g.front),Vector3.UP)
	_elapsed = 0.
	_broken_turn = -1
	_rupture = -1.
	phase = -1
	turn = 0
	wings = 0
	until = 0.
	directive = ""

func _register(g,u) -> PathState:
	var f := PathState.new()
	# site is the fixed formation index. slot is a global entity id.
	f.index = maxi(0,u.site)
	f.side = 1. if f.index%2 else -1.
	if u.kind=="CROWN" and f.index>0:
		f.side = -1. if f.index==1 else 1.
	f.offset = f.index*(2.27 if u.kind=="CROWN" else 1.18)
	f.vertical = g.phase==3 or (g.phase==5 and f.index>=2) or u==g.boss
	f.course = g.planar(-u.body.basis.z)
	f.cruise = maxf(100.,u.vel.length())
	_paths[u] = f
	return f

func update(g,dt:float):
	if g.mission!=0 or g.down or g.phase_done:
		if not _paths.is_empty(): _reset(g)
		return
	if _section!=g.phase: _reset(g)
	_step = dt
	_elapsed += dt
	_live.clear()
	for u in g.enemies:
		if not u.alive or u.kind not in ["GUARD","CROWN"]: continue
		if g.air.vault and g.air.vault.actor==u:continue
		if _paths.is_empty():
			_orientation = Basis.looking_at(g.planar(g.front),Vector3.UP)
			_elapsed = 0.
		var f: PathState = _paths[u] if _paths.has(u) else _register(g,u)
		if u.alert<=0.: f.age += dt
		else:
			f.cruise = u.vel.length()
			f.turn_rate = 0.
		_live.append(u)
	if _live.is_empty():
		if not _paths.is_empty(): _reset(g)
		return
	until = maxf(0.,until-dt)
	var tempo: float = TEMPO[clampi(g.host.difficulty,0,2)]
	if _live[0].kind=="CROWN":
		_crown(g,tempo)
	else:
		_guards(g,tempo)

# Role membership, not link distance, determines which actor is occupied
# with the ward. A scheduled cue may finish even after roles change.
func holding_ward(u)->bool:
	var path:PathState=_paths.get(u)
	return path!=null and path.role=="ward"

func can_offer(u,late:bool)->bool:
	var path:PathState=_paths.get(u)
	if not path:return true
	if path.role in ["out","ward"]:return false
	return u==attacker or path.role in ["solo","pursue","cover"] or late

func _guards(g,tempo:float):
	var focus = g.target if g.target in _live else null
	var pressed: bool = focus!=marked and focus==attacker and until<3.5
	if attacker not in _live or until<=0. or pressed:
		var candidates := []
		for u in _live:
			if u!=attacker and u!=focus: candidates.append(u)
		if candidates.is_empty():
			for u in _live:
				if u!=attacker: candidates.append(u)
		attacker = candidates[turn%candidates.size()] if candidates else _live[0]
		turn += 1
		until = (6.4 if g.phase==2 else 5.3 if g.phase==3 else 4.65)/tempo
	marked = focus
	for u in _live:
		var f: PathState = _paths[u]
		f.buddy = null
		if _live.size()==1: f.role = "solo"
		elif u==attacker:
			if focus and focus!=u and focus.pos.distance_squared_to(g.pos)<1390.*1390.:
				f.role = "cover"
				f.buddy = focus
			else: f.role = "pursue"
		else: f.role = "break" if u==focus else "flank"

func _crown(g,tempo:float):
	var chief = g.boss
	if not chief or not chief.alive or chief not in _live:
		_unlink(g)
		phase = -1
		wings = 0
		directive = "撤离"
		for u in _live:
			_paths[u].role = "out"
			_paths[u].buddy = null
		return
	_escorts.clear()
	for u in _live:
		if u!=chief: _escorts.append(u)
	if wings!=_escorts.size():
		_unlink(g)
		phase = -1
		wings = _escorts.size()
	var lead: PathState = _paths[chief]
	lead.buddy = null
	if _rupture>=0. and _elapsed-_rupture<.65:
		_sever(g,chief)
	if not wings:
		lead.role = "solo"
		attacker = chief
		directive = "孤注一掷"
		until = 0.
		return
	if g.link and g.link.alive and g.link.guard<=0. and (_previous_guard>0. or g.link_clock<=0.):
		fracture(g,g.link)
	if phase<0 or until<=0.:
		phase = (phase+1)%3
		turn += 1
		until = CROWN_PERIOD[phase]/tempo
		directive = (["交叉掩护","金翼共鸣","轮番追击"] if wings==2 else ["双机交错","金翼共鸣","双机追击"])[phase]
	var cover = _escorts[turn%wings]
	var synced := phase==1 and _broken_turn!=turn
	attacker = chief if phase==2 else cover
	lead.role = "break" if synced else "pursue" if phase==2 else "break" if g.target==chief else "flank"
	for wing in _escorts:
		var f: PathState = _paths[wing]
		f.buddy = chief
		if wing==cover: f.role = "ward" if synced else "cover" if phase==0 else "flank"
		else: f.role = "flank" if phase==0 else "pursue"
	if not synced or cover.pos.distance_squared_to(chief.pos)>=LINK_DISTANCE*LINK_DISTANCE:
		_unlink(g)
		return
	if g.link==cover and cover.hp<_previous_hp: _surge = _elapsed
	g.link = cover
	g.link_clock = until
	_previous_guard = cover.guard
	_previous_hp = cover.hp
	_braid(g,cover,chief)

# Invoke after resolving the wing's posture and before removing a lethal hit.
# An already exposed wing may join, but the next hit breaks that same turn.
func fracture(g,wing):
	if not wing or wing!=g.link or not wing.alive or wing.guard>0.: return
	var chief = g.boss
	if not chief or not chief.alive: return
	_break_from = wing.pos
	_break_to = chief.pos
	_rupture = _elapsed
	_broken_turn = turn
	_unlink(g)
	directive = "金翼断裂"
	chief.guard = 0.
	chief.armor_time = maxf(chief.armor_time,OPENING)
	chief.alert = 0.
	chief.delay = maxf(chief.delay,1.8)
	if _paths.has(chief):
		var f: PathState = _paths[chief]
		f.level = _elapsed+1.25
		f.course = g.planar(-chief.body.basis.z)

func move(g,u) -> Array:
	var f: PathState = _paths[u] if _paths.has(u) else _register(g,u)
	var leader := f.index==0
	var speed := 214. if leader else 222.
	var dash := 325. if leader else 343.
	var limit := 2.12 if leader else 2.13
	var goal: Vector3 = g.pos
	var distance: float = u.pos.distance_to(goal)
	var base := speed
	var role := f.role
	var wave := sin(_elapsed*.65+f.offset)
	var height := 1. if f.index%2 else -1.
	var spread := 770. if f.vertical else 1200.
	var rise := 879. if f.vertical else 318.
	if distance>2740. and role!="out": role = "pursue"
	var threatened: bool = u==g.target and g.gun_delay>0.
	var entering := f.age<1.65+f.index*.7
	var level := f.level>_elapsed
	# Commit to a single exit arc. It stays fixed when the player turns.
	if not entering and not level and f.leave<=0. and _elapsed>=f.rejoin:
		if (role in ["break","solo"] and distance<1550.) or (threatened and distance<1900.):
			f.leave = _elapsed+(4.91 if f.vertical else 5.28)
			f.rejoin = f.leave+1.5
			var bend := f.side*(1. if f.passes%2 else -1.)
			f.passes += 1
			var lift := 1. if u.pos.y<2320. else -1. if u.pos.y>6000. else bend
			var away := Basis.looking_at(g.planar(u.pos-g.pos),Vector3.UP)
			f.exit_point = u.pos+away*Vector3(bend*(spread+960.),lift*(rise+820.),-2040.)
			f.exit_point.y = clampf(f.exit_point.y,1950.,6660.)
	if f.leave>0. and (_elapsed>=f.leave or distance>2370. or u.pos.distance_squared_to(f.exit_point)<57600.):
		f.leave = 0.
	if role=="out":
		goal = u.pos+g.planar(u.pos-g.pos)*1400.+Vector3.UP*460.
		speed = dash
	elif entering or level:
		var sway := sin(_elapsed*1.17+f.offset)
		var heading := f.course.rotated(Vector3.UP,f.side*.39-.065*sway) if not level else f.course
		goal = u.pos+heading*1200.+Vector3.UP*(54. if level else 104.)*sway
		if not level: speed = 144.
	elif f.leave>0.:
		goal = f.exit_point
		speed = dash
	elif role=="flank":
		var offset := Vector3(f.side*(spread+236.*wave),height*rise,660.*cos(_elapsed*.65+f.offset))
		goal += _orientation*offset.rotated(Vector3.UP,-turn*1.34)
		speed += 28.
	elif role=="ward" and f.buddy and f.buddy.alive:
		goal = f.buddy.pos+f.buddy.body.basis*Vector3(f.side*249.,98.,145.)
		speed = clampf(f.buddy.vel.length()+.65*(u.pos.distance_to(goal)-90.),133.,dash)
	elif role=="cover" and f.buddy and f.buddy.alive:
		goal = goal.lerp(f.buddy.pos,.55)
		goal.y += height*86.
		speed = dash
	else:
		goal.y += wave*92.
		speed += smoothstep(420.,1780.,distance)*(dash-base)
	# steer_plane supplies the actual banking, terrain clearance and gravity.
	var delta: Vector3 = goal-u.pos
	var floor_span := maxf(12.,Vector2(delta.x,delta.z).length())
	var pitch := clampf(atan2(delta.y,floor_span),-.82,.82)
	if u.pos.y<1940.: pitch = lerpf(.5,pitch,smoothstep(1560.,1940.,u.pos.y))
	goal = u.pos+g.planar(delta)*floor_span+Vector3.UP*floor_span*tan(pitch)
	var error: float = (-u.body.basis.z).angle_to((goal-u.pos).normalized())
	f.turn_rate = lerpf(f.turn_rate,minf(limit,2.85*error),1.-exp(-7.4*_step))
	var drag := .15*pow(f.turn_rate/limit,2.)
	f.cruise = lerpf(f.cruise,speed-base*drag,1.-exp(-2.23*_step))
	return [goal,f.cruise,f.turn_rate]

func _braid(g,wing,chief):
	var a: Vector3 = wing.pos
	var b: Vector3 = chief.pos
	var span := a.distance_to(b)
	if span<1.: return
	var axis := (b-a)/span
	var rise := Vector3.UP-axis*axis.y
	var side := axis.cross(Vector3.UP)
	var spread := smoothstep(.045,.24,(a-g.pos).normalized().cross((b-g.pos).normalized()).length())
	var pulse := (1.-smoothstep(.19,.55,_elapsed-_surge)) if _surge>=0. else 0.
	var run: float = _elapsed*.74 if g.host.hud_shake else .17
	var previous := a
	var left := a
	var right := a
	for i in range(1,21):
		var t := i*.05
		var arc := sin(PI*t)*spread
		var point := a.lerp(b,t)+rise*minf(span*.031,36.)*arc
		var angle := TAU*(1.41*t-.53*run)
		var weave := (rise*cos(angle)+side*sin(angle))*minf(span*.014,16.)*arc*(1.+.62*pulse)
		var distance := point.distance_to(g.pos)
		var width := clampf(distance*.001,.12,2.3)
		var opacity := smoothstep(45.,170.,distance)*(.5+.5*spread)
		if opacity>.01:
			g.fx.streak(previous,point,width*(4.5+4.*pulse),Color(1.,.46,.08,.27*opacity))
			g.fx.streak(previous,point,width*1.3,Color(1.,.74,.23,.88*opacity))
			if spread>.01:
				g.fx.streak(left,point+weave,width,Color(1.,.71,.18,.53*opacity))
				g.fx.streak(right,point-weave,width,Color(1.,.91,.64,.52*opacity))
			if g.host.hud_shake and fposmod(t-run,.333)<.05:
				g.fx.orb(point,width*9.,Color(1.,.79,.29,.63*opacity))
		previous = point
		left = point+weave
		right = point-weave

func _sever(g,chief):
	var age := _elapsed-_rupture
	var end := _break_to.lerp(chief.pos,smoothstep(.015,.38,age))
	var at := _break_from.lerp(end,smoothstep(0.,.414,age))
	var fade := 1.-smoothstep(.42,.65,age)
	g.fx.streak(at,end,4.*fade,Color(1.,.31,.49,.75*fade))
	g.fx.orb(at,36.*fade,Color(1.,.85,.45,.79*fade))
	if age>.28: g.fx.orb(end,68.*fade,Color(1.,.23,.56,.33*fade))
