extends RefCounted
## Cloud clearings are fixed to the deployment pose. Wind moves billows
## through the boundary, and an escort can turn across its own corridor.
const M = preload("res://air/motion.gd")
const OUT := 1.34
const IN := 2.05
const HARBOR := Vector4(-3690.,-14700.,.97014,-.24254)
const OFFSETS := [Vector3.ZERO,Vector3(-6400,0,10600),Vector3(-1450,-245,-2250),Vector3(9600,1660,-10400)]
const PARTS := [4,1,2,3,2,1,1,1]

# axis = centre XZ, crosswind normal. params = strength, radius, bank, type.
var axis:=Vector4(0.,0.,1.,0.)
var params:=Vector4.ZERO
var mix:=0.
var cover:=0.
var _inside:=0.
var _surface:ShaderMaterial
var _next_axis:=Vector4.ZERO
var _next_params:=Vector4.ZERO
var _pending:=false
var _phase:=-1
var _scene:=""
var _chapter:=-1
var _practice:=false
var _total:=1
var _fraction:=0.
var _depart:=0.
var _approach:=0.
var _age:=0.
var eye:=false
var origin:=Vector3.ZERO
var time:=0.
var heading:=0.
var flash:=0.
var rainfall:=0.
var strike:=Vector3.ZERO
var dim:=1.
const CELLS=[
	Vector4(2.08,-2420,2330,290),Vector4(7.54,2590,2620,-120),
	Vector4(13.11,-1880,3470,70),Vector4(19.02,3090,1430,410),
	Vector4(23.6,-2110,-2560,320),Vector4(30.47,-3520,60,-65),Vector4(35.57,2560,3140,90)]

var bolt:=-1
var age:=.0
var offshore:=false
var trial:=false

func storm(dt:float,player:Vector3,sky=null,game=null):
	if trial:
		eye=true
		cover=1.
		origin=Vector3(0,4150,-2510)
	if game and "host" in game and game.host: dim=1. if game.host.hud_shake else .23
	if not eye:
		flash=0.
		if cover>.001: time+=dt
		rainfall=lerpf(rainfall,.45*cover*cover*(1.-smoothstep(5290.,6460.,player.y)),1.-exp(-2.2*dt))
		return
	time+=dt
	var d:=player-origin
	var shower:=.5+.32*sin(.00193*d.x+.00211*d.z+.13*time)+.18*cos(.0009*d.z-.18*time)
	var radius:=Vector2(d.x,d.z).length()
	var rain:float=(1.-smoothstep(1360.,2290.,d.y))*clampf(.25+.56*shower+.36*smoothstep(600.,3740.,radius),0.,1.)
	rainfall=rain*cover*cover if trial or rain==0. else lerpf(rainfall,rain*cover*cover,1.-exp(-2.6*dt))
	var a:=fposmod(time,37.)
	var cell:Vector4=CELLS.back()
	var id:=floori(time/37.)*CELLS.size()+CELLS.size()-1
	for candidate in CELLS:
		if candidate.x>a: break
		cell=candidate
		id+=1
	var t:=fposmod(a-cell.x,37.)
	age=t
	if bolt!=id:
		bolt=id
		offshore=false
		var course:=M.bearing(game.front) if game and "front" in game else heading
		var ahead:=trial and radius>5400.
		strike=M.local(player if ahead else origin,course if ahead else heading,cell.y,cell.w,cell.z)
		if sky and game and player.y<1150. and not game.get("cut"):
			for dx in [cell.y*.41,-cell.y*.41,cell.y*.23]:
				var point:=M.local(player,course,dx,1340.-player.y,1910.+.29*absf(cell.z))
				if sky.height_at(point.x,point.z)>.0: continue
				offshore=true
				strike=point
				break
	flash=dim*smoothstep(.34,.97,cover)*smoothstep(0.,.082,t)*(1.-smoothstep(.17,.75,t))*(.76+.24*exp(-pow(t-.13,2.)*90.))

func setup(surface:ShaderMaterial,mission:int,area:int) -> void:
	_surface=surface
	trial=mission==2 and area==3
	if trial: _surface.set_shader_parameter("eye_active",true)
	if mission==0: _surface.set_shader_parameter("storm_cover",0.)
	if mission==2 and area==7:
		_request(HARBOR,7100.,.495,2,true)
	else:
		_request(Vector4.ZERO,0.,0.,0,true)

func _request(vector:Vector4,width:float,bank:float,kind:int,fresh:bool) -> void:
	_next_axis=vector
	_next_params=Vector4(0.,width,bank,kind)
	_pending=true
	if fresh:
		_adopt()
		mix=1. if width else 0.
		_upload()

func _adopt():
	axis=_next_axis
	params=_next_params
	_pending=false
	_surface.set_shader_parameter("lane_axis",axis)

func _upload():
	params.x=smoothstep(0.,1.,mix)
	_surface.set_shader_parameter("lane_params",params)

func set_scene(g,scene:String) -> void:
	var fresh:=_phase<0
	var chapter:int=g.drill.index if g.training_active() else 0 if g.phase<3 else 1 if g.phase<6 else 2 if g.phase==6 else 3
	_approach=0.
	_depart=0.
	_age=0.
	_phase=7 if g.training_active() and g.drill.index==3 else g.phase
	_scene=scene
	_practice=g.host.practice or g.training_active()
	if _chapter!=chapter:
		# Change the world tile only on the cut. Sliding a 10 km offset
		# across a live camera makes even stationary clouds race past it.
		var tile:Vector3=OFFSETS[chapter]
		eye=chapter==2
		_surface.set_shader_parameter("eye_active",eye)
		if eye:
			bolt=-1
			origin=g.bastion.center
			heading=g.bastion.yaw
			dim=1. if g.host.hud_shake else .23
			time=-g.cut_duration if g.cut else 0.
			tile=Vector3(-origin.x,4150.-origin.y,-origin.z)
			if fresh: rainfall=1.
		_surface.set_shader_parameter("deck",Vector2(tile.x,tile.z))
		_surface.set_shader_parameter("lift",-tile.y)
		if not fresh and not _practice: _approach=g.cut_duration
		_chapter=chapter
		if fresh:
			cover=1. if chapter==2 else 0.
			_inside=cover
			_surface.set_shader_parameter("storm_cover",cover)
	_total=maxi(1,_remaining(g))
	_fraction=0.
	progress(g)
	var yaw:=M.route(g.pos,M.bearing(g.front)+(.38 if scene=="pursuit" else 0.),scene)
	var anchor:Vector3=g.pos
	var width:=0.
	var bank:=0.
	match scene:
		"pursuit":
			width=1040.
			bank=.19
		"recon","convoy":
			if g.recon:
				anchor=g.recon.pos
				yaw=M.bearing(-g.recon.body.basis.z)
				width=1730. if scene=="recon" else 930.
				bank=.12 if scene=="recon" else .27
		"gate":
			if g.gate:
				anchor=g.gate.station
				width=1310.
				bank=.24
		"pass":
			width=1420.
			bank=.17
		"guard":
			anchor+=M.direction(yaw)*1670.
			width=-2210.
			bank=.215
		"knight":
			anchor+=M.direction(yaw)*1400.
			width=-2730.
			bank=.295
		"sentry":
			anchor+=M.direction(yaw)*2260.
			width=-3020.
			bank=.145
	_request(Vector4(anchor.x,anchor.z,cos(yaw),sin(yaw)),absf(width),bank,int(width<0.),fresh)

func release() -> void:
	_request(Vector4.ZERO,0.,0.,0,false)

func advance(dt:float) -> void:
	if dt<=0.: return
	_age+=dt
	if _chapter>=0: _advance_front(dt)
	var before:=mix
	var changed:=false
	if _pending:
		var wait:=mix*OUT
		mix=maxf(0.,mix-dt/OUT)
		if dt>=wait:
			changed=true
			_adopt()
			dt-=wait
			mix=0.
	if not _pending and params.y>0.:
		mix=minf(1.,mix+dt/IN)
	if mix!=before or changed:
		_upload()

func _remaining(g) -> int:
	var count:=0
	var escort:=_scene in ["recon","convoy"]
	for unit in g.enemies:
		if not unit.alive or unit.retreat: continue
		if escort and unit.raider or not escort and g.objective(unit): count+=1
	return count

func progress(g) -> void:
	if _phase<0: return
	# A skip consumes the last part of the incoming edit immediately.
	if not g.cut:
		_approach=0.
		if eye: time=maxf(0.,time)
	var part:=0.
	match _scene:
		"recon","convoy":
			var seconds:=58. if _scene=="recon" else 65.
			part=maxf(1.-g.escort_left/seconds,(g.wave_count-_remaining(g)*.5)/3.)
		"core":
			if g.boss: part=1.-g.boss.hp/maxf(1.,g.boss.health)
		_: part=1.-float(_remaining(g))/_total
	if g.phase_done: part=1.
	var section:float=(g.part+clampf(part,0.,1.))/PARTS[_phase]
	_fraction=(_phase%3+section)/3. if _phase<6 and not _practice else section
	# The sinking beat is still in the eye of the storm. Colour and cloud
	# density follow the radio interval once the escape flight is active.
	if _phase==6 and not g.bastion.regroup: return
	if g.phase_done and _phase in [2,5,6] and not _practice and _depart<=0.:
		_age=g.bastion.elapsed if _phase==6 else 0.
		_depart=maxf(.01,g.delay+_age)
		release()

func _color(region:int,p:float) -> Vector4:
	match region:
		0:
			var blush:=.32*smoothstep(.64,1.,p)
			return Vector4(1.-blush,blush,0.,0.)
		1:
			var front:=.42*smoothstep(.62,1.,p)
			return Vector4(.07,.93-front,front,0.)
		2:
			var edge:=.19*(1.-smoothstep(.0,.39,p))
			return Vector4(.04,edge,.96-edge,0.)
	var gold:=.52+.48*smoothstep(.04,.9,p)
	return Vector4(0.,0.,1.-gold,gold)

func _transition() -> float:
	if _depart>0.: return .71*smoothstep(0.,1.,_age/_depart)
	if _approach>0.: return .71+.29*smoothstep(0.,.77,_age/_approach)
	return 0.

func _advance_front(dt:float) -> void:
	# Storm coverage and cool atmospheric light are different channels.
	# In particular the first golden frame still carries blue skylight.
	var target:=1. if _chapter==2 else 0.
	if _depart>0. or _approach>0.:
		var destination:=_chapter+int(_depart>0.)
		target=_transition() if destination==2 else 1.-_transition() if destination==3 else 0.
	if target==cover and target==_inside: return
	var time:=dt*2.42
	var decay:=exp(-time)
	var carry:=time*decay
	cover=clampf(cover*decay+_inside*carry+target*(1.-decay-carry),0.,1.)
	_inside=lerpf(_inside,target,1.-decay)
	if absf(cover-target)<.0001 and absf(_inside-target)<.0001:
		cover=target
		_inside=target
	_surface.set_shader_parameter("storm_cover",cover)

func weather(fallback:Vector4) -> Vector4:
	if _phase<0: return fallback
	# 71 percent of each colour hand-off happens over regroup radio,
	# followed by the last 29 percent over the opening camera move.
	if _depart>0.:
		return _color(_chapter,1.).lerp(_color(_chapter+1,0.),_transition())
	if _approach>0.:
		return _color(_chapter-1,1.).lerp(_color(_chapter,0.),_transition())
	return _color(_chapter,_fraction)

func home():
	_chapter=3
	_phase=7
	_fraction=1.
	_approach=0.
	_depart=0.
	eye=false
	rainfall=0.
	cover=0.
	_inside=0.
	_surface.set_shader_parameter("eye_active",false)
	_surface.set_shader_parameter("storm_cover",0.)
	_surface.set_shader_parameter("deck",Vector2(OFFSETS[3].x,OFFSETS[3].z))
	_surface.set_shader_parameter("lift",-OFFSETS[3].y)
	release()

# Same 32-bit sequence as the web renderer. Keep weather independent
# of AI randomness and of the number of frames spent in a cut.
var _seed:int
func _random()->float:
	_seed=(_seed+0x6d2b79f5)&0xffffffff
	var x:=((_seed^(_seed>>15))*(1|_seed))&0xffffffff
	x=((x+(x^(x>>7))*(61|x))^x)&0xffffffff
	return float(x^(x>>14))/4294967296.

func drops(count:int)->PackedFloat32Array:
	_seed=40967
	var data:=PackedFloat32Array()
	data.resize(count*16)
	for i in range(0,data.size(),16):
		data[i]=1.
		data[i+5]=1.
		data[i+10]=1.
		for j in 4: data[i+12+j]=_random()
	return data

var _segments:=PackedFloat32Array()
var _cursor:=0

func _split(a:Vector3,b:Vector3,n:int,points:PackedVector3Array):
	if n==0:
		points.append(b)
		return
	var radius:=a.distance_to(b)*.56
	var p:=a.lerp(b,.41+.18*_random())+Vector3(_random()-.5,(_random()-.5)*.82,_random()-.5)*radius
	if offshore:p.y=maxf(-1331.,p.y)
	_split(a,p,n-1,points)
	_split(p,b,n-1,points)

func _fracture(a:Vector3,b:Vector3,n:int,width:float,delay:float,duration:float,trunk:bool):
	var points:=PackedVector3Array([a])
	_split(a,b,n,points)
	var steps:=points.size()-1
	for j in steps:
		var t:=float(j)/steps
		var p:=points[j]
		var delta:=points[j+1]-p
		# Instance transform followed by custom data. Only the origin
		# and the first scale coefficient are read in fulgur.gdshader.
		_segments[_cursor]=1.+delay+t*duration
		_segments[_cursor+3]=p.x
		_segments[_cursor+5]=1.
		_segments[_cursor+7]=p.y
		_segments[_cursor+10]=1.
		_segments[_cursor+11]=p.z
		_segments[_cursor+12]=delta.x
		_segments[_cursor+13]=delta.y
		_segments[_cursor+14]=delta.z
		_segments[_cursor+15]=width*(1.-(.46 if trunk else .82)*t)
		_cursor+=16
	if n<5:return
	var count:=15 if trunk else 3
	for j in count:
		var t:=(.24+.63*_random()+j)/count
		var start:=points[floori(steps*t)]
		var side:=-1. if _random()<.5 else 1.
		var span:=368.+964.*_random() if trunk else 56.+211.*_random()
		var tip:=start+Vector3(side*(.29+.57*_random()),-.24-.88*_random(),_random()-.5)*span
		if offshore:tip.y=maxf(-1316.+_random()*137.,tip.y)
		_fracture(start,tip,5 if trunk else 3,width*(.17+.34*_random()),delay+t*duration,duration*.44,false)

const SEGMENTS:=2080
func discharge()->PackedFloat32Array:
	_cursor=0
	_seed=714118+bolt*673
	_segments.resize(SEGMENTS*16)
	var side:=1. if _random()>.5 else -1.
	var start:=Vector3(-side*(280.+_random()*590.),1680.,_random()*250.)
	var mid:=Vector3(-side*222.,0.,0.) if offshore else Vector3.ZERO
	_fracture(start,mid,7,1.07,0.,.4,true)
	var hit:=Vector3(0.,-1340.,0.) if offshore else Vector3(side*(250.+_random()*500.),-2120.,-200.+400.*_random())
	_fracture(mid,hit,7,.83,.4,.48,true)
	_fracture(start,start+Vector3(-side*1270.,2090.,-241.),6,.81,0.,.13,false)
	_fracture(start,start+Vector3(side*940.,610.,-730.),5,.46,0.,.155,false)
	assert(_cursor==_segments.size())
	return _segments
