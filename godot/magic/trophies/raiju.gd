extends Node3D
## A thunder drum projects the selected point onto the landscape. The
## strike is committed on release, including when the contact is lost.
const RANGE:=3200.
const WINDOW:=1.36
const OVER:=1.91
const DELAY:=.46
const HEAVY:=Color("ffe18c")
const INK:=Color("b191ff")
const WHITE:=Color("fff6fc")
var live:=false
var hits:=0
var released:=false
var perfect:=false
var struck:=false
var age:=0.
var after:=0.
var center:Vector3
var foot:Vector3
var radius:=0.
var crown:Node3D
var seals:Array[Node3D]=[]
var arcs:Array[Vector3]=[]
var tracking:=false
var spark:StandardMaterial3D
var lock_cue:=false

func _paint(tint:Color,strength:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=tint
	m.metallic=.63
	m.roughness=.27
	m.emission_enabled=true
	m.emission_energy_multiplier=strength
	m.emission=tint
	return m

func _piece(node:Node3D,mesh:Mesh,m:Material,p:Vector3)->MeshInstance3D:
	var inst:=MeshInstance3D.new()
	inst.mesh=mesh
	inst.material_override=m
	inst.position=p
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(inst)
	return inst

func _build():
	crown=Node3D.new()
	add_child(crown)
	var gold:=_paint(Color("ffac4f"),.47)
	var iris:=_paint(Color("331e61"),.14)
	spark=_paint(INK,1.2)
	var drum:=CylinderMesh.new()
	drum.radial_segments=20
	drum.top_radius=12.
	drum.bottom_radius=12.
	drum.height=6.
	var rim:=TorusMesh.new()
	rim.inner_radius=10.35
	rim.outer_radius=12.52
	rim.rings=24
	rim.ring_segments=6
	var gem:=PrismMesh.new()
	gem.size=Vector3(4.9,2.25,7.65)
	for i in 7:
		var node:=Node3D.new()
		crown.add_child(node)
		seals.append(node)
		_piece(node,drum,iris,Vector3.ZERO)
		for sign_ in [-1.,1.]:
			_piece(node,rim,gold,Vector3.UP*3.*sign_)
			for j in 3:
				var phi:=TAU*j/3.
				var p:=Vector3(4.7,4.*sign_,0.).rotated(Vector3.UP,phi)
				_piece(node,gem,spark,p).rotation.y=phi+.61

func _valid(g)->bool:
	var u=g.target
	return u and u.alive and not u.offline and not u.friend and not u.retreat and g.pos.distance_squared_to(g.aim(u))<=RANGE*RANGE and g.visible_contact(g.pos,u)

func _track(g):
	var u=g.target
	center=g.aim(u)+u.vel.limit_length(310.)*(.30 if u.air else .41)
	foot=Vector3(center.x,maxf(g.sky.water_level,g.sky.height_at(center.x,center.z))+16.,center.z)
	center.y=maxf(center.y,foot.y+8.)

func begin(g)->bool:
	if live or not g.human or g.cut or g.down or g.duo.recall or g.detach>0. or g.return_t>0.:return false
	if not _valid(g):
		g.announced("鸣雷天鼓    /    选择 3200 米内可见目标",1.15)
		return false
	if not crown:_build()
	hits=0
	released=false
	perfect=false
	struck=false
	lock_cue=false
	age=.0
	after=.0
	radius=122.
	arcs.clear()
	live=true
	tracking=true
	_track(g)
	_pose(g)
	g.sound.play("magic",-7.,.8)
	show()
	return true

func _pose(_g):
	crown.position=center+Vector3.UP*285.
	var charge:=clampf(age/WINDOW,0.,1.)
	var flare:=smoothstep(DELAY,DELAY+.57,after)
	var armed:bool=perfect if released else age>=WINDOW and age<=WINDOW+.34
	spark.emission=HEAVY if armed else INK
	spark.emission_energy_multiplier=1.3+charge*.6
	crown.scale=Vector3.ONE*(1.-flare*.97)
	for i in seals.size():
		var n:=seals[i]
		var phi:=TAU*i/7.+age*(.84+charge*.48)
		n.position=Vector3(cos(phi),.16*sin(phi*3.),sin(phi))*(108.-charge*49.+flare*105.)
		n.rotation=Vector3(.37+sin(phi)*.38,-phi,.7+after*2.)
		n.scale=Vector3.ONE*(1.02+.3*charge+(.48 if armed else 0.))

func _release(g):
	released=true
	perfect=age>=WINDOW and age<=WINDOW+.34
	radius=232. if perfect else 122.+38.*minf(1.,age/WINDOW)
	g.sound.play("lock",-6.,1.48 if perfect else .84)

func _strike(g):
	struck=true
	g.fx.burst(foot,57. if perfect else 28.)
	g.sound.play("impact",-3.,.65)
	g.sound.play("pulse",-4.,.9)
	if g.host.hud_shake:g.shake=maxf(g.shake,.12 if perfect else .059)
	var summit:Vector3=center+Vector3.UP*535.
	var candidates:Array=[]
	for u in g.enemies:
		if not u.alive or u.friend or u.offline or u.retreat:continue
		var p:Vector3=g.aim(u)
		var near:=Geometry3D.get_closest_point_to_segment(p,summit,foot)
		var gap:=maxf(0.,p.distance_to(near)-minf(u.radius,54.))
		if gap>radius or not g.visible_contact(near+Vector3.UP*54.,u):continue
		candidates.append([u,gap,p])
	candidates.sort_custom(func(a,b):return a[1]<b[1])
	for row in candidates:
		var u=row[0]
		if not u.alive:continue
		var fall:=1.-.55*smoothstep(16.,radius,row[1])
		arcs.append(row[2])
		hits+=1
		g.hurt(u,(184. if perfect else 126.)*fall*(1. if hits==1 else .57),true)
		if hits>=5 or g.cut or g.down:break

func advance(g,dt:float,held:bool):
	if not live:return
	if not g.human or g.duo.recall or g.cut or g.down:
		clear()
		return
	if not released:
		age+=dt
		tracking=_valid(g)
		if tracking:_track(g)
		if not lock_cue and age>=WINDOW:
			lock_cue=true
			g.sound.play("move",-3.,1.67)
		if not held or age>=OVER:_release(g)
	else:
		after+=dt
		if not struck and after>=DELAY:_strike(g)
		if after>=DELAY+.58:
			clear()
			return
	_pose(g)

func _bolt(g,a:Vector3,b:Vector3,j:float,width:float,color:Color):
	var prev:=a
	for k in range(1,16):
		var t:=k/15.
		var side:=Vector3(sin(j*3.71+k*17.2),0.,cos(j*8.6+k*3.1))
		var next:=a.lerp(b,t)+side*minf(a.distance_to(b)*.075,40.)*sin(t*PI)
		g.fx.streak(prev,next,width*2.,Color(color,.67))
		g.fx.streak(prev,next,width,WHITE)
		prev=next

func render(g):
	if not live:return
	var fire:=perfect if released else age>=WINDOW and age<=WINDOW+.34
	var tone:Color=HEAVY if fire else INK
	var r:=radius if released else 226.-104.*clampf(age/WINDOW,0.,1.)
	var base:Vector3=center if center.y-foot.y>140. else foot
	if not struck:
		for k in 32:
			var angle:=TAU*k/32.+age*.42
			var next:=angle+TAU/32.*.85
			var a:=base+Vector3(sin(angle),0.,cos(angle))*r
			var b:=base+Vector3(sin(next),0.,cos(next))*r
			g.fx.streak(a,b,3.7 if fire else 1.75,tone)
			if not k%4:g.fx.streak(a,a+Vector3.UP*(60. if fire else 27.),2.,tone)
		g.fx.streak(foot,crown.position,1.6,Color(tone,.72))
		if released:
			_bolt(g,center+Vector3.UP*615.,crown.position,after*17.,2.9,tone)
	else:
		var f:=1.-smoothstep(.05,.58,after-DELAY)
		var seed_:float=floorf(after*30.)
		_bolt(g,center+Vector3.UP*760.,foot,seed_,7.4*f,tone)
		for i in arcs.size():
			var p:=arcs[i]
			_bolt(g,Vector3(foot.x,p.y+102.,foot.z),p,seed_+i,3.4*f,tone)
		g.fx.orb(foot,42.*f,Color(WHITE,.75))

func hint(_g)->String:
	if struck:return "鸣雷天鼓    命中 ×%d"%hits if hits else "鸣雷天鼓    落空"
	if released:return "落雷    %.1f 秒"%maxf(0.,DELAY-after)
	if not tracking:return "遮挡   已保留上个落点"
	if age>=WINDOW and age<=WINDOW+.34:return "金环合拢    立即松开"
	return "鸣雷天鼓   %.1f 秒合环"%(WINDOW-age) if age<WINDOW else "过载   即将落雷"

func clear():
	live=false
	arcs.clear()
	hide()
