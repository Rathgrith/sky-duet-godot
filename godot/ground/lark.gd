extends RefCounted
## Skylark carries a single charged pearl. Its flight, free fall and
## recovery share one instance so shooting the courier cannot duplicate it.
const AMBER:=Color("ffd474")
const MINT:=Color("73f6ff")
const DROP:=13.
var pilot
var pod:Node3D
var air_time:=0.
var age:=0.
var capture:=0.
var drift:=Vector3.ZERO
var floor_y:=0.
var charge:=0.
var exercise:=false
var loose:=false
var taken:=false
var stolen:=false
var lost:=false
var done:=false
var point:Vector3
var level:float
var active:=false
var mount:Node3D

static func _part(base:Node3D,m:Mesh,c:Color,strength:float,p:Vector3)->MeshInstance3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=c
	material.metallic=.72 if strength==0. else .19
	material.roughness=.27
	material.emission_enabled=strength>0.
	material.emission=c
	material.emission_energy_multiplier=strength
	var part:=MeshInstance3D.new()
	part.mesh=m
	part.material_override=material
	part.position=p
	base.add_child(part)
	return part

static func jewel()->Node3D:
	var base:=Node3D.new()
	base.name="ThunderPearl"
	for i in 3:
		var hoop:=TorusMesh.new()
		hoop.inner_radius=1.53+i*.19
		hoop.outer_radius=hoop.inner_radius+.118
		hoop.rings=36
		hoop.ring_segments=6
		var ring:=_part(base,hoop,MINT if i==1 else AMBER,.94 if i==1 else .45,Vector3.ZERO)
		ring.rotation=Vector3(i*1.12,.54*i,.38)
	var orb:=SphereMesh.new()
	orb.radius=.96
	orb.height=1.92
	orb.radial_segments=18
	orb.rings=9
	_part(base,orb,Color("fefbde"),2.3,Vector3.ZERO)
	return base

static func display(u,clock:float)->Node3D:
	var frame:Node3D=u.body.get_node_or_null("SunCage")
	if not frame:
		frame=Node3D.new()
		frame.name="SunCage"
		u.body.add_child(frame)
		for side in [-1.,1.]:
			var socket:=Node3D.new()
			frame.add_child(socket)
			socket.position=Vector3(side*6.,.4,4.3)
			for n in 4:
				var foil:=PrismMesh.new()
				foil.size=Vector3(1.06,.48,5.6-.52*n)
				var feather:=_part(socket,foil,Color("ab5f25") if n%2 else Color("fff1b0"),.04,Vector3(side*1.1*n,.25*n,.76*n))
				feather.rotation=Vector3(-.12,.30*side,-side*.31)
				var lamp:=BoxMesh.new()
				lamp.size=Vector3(.136,.16,5.5-.52*n)
				_part(feather,lamp,AMBER,.89,Vector3(0.,.19,0.))
		var cradle:=jewel()
		frame.add_child(cradle)
		cradle.position=Vector3(0.,2.48,3.9)
	for i in 2:
		frame.get_child(i).rotation.z=(-1. if not i else 1.)*(.08+.19*sin(clock*2.3))
	var orb:=frame.get_node_or_null("ThunderPearl")
	if orb:orb.rotation=Vector3(clock*.92,clock*2.,clock*.64)
	return frame

func assign(u):
	if pilot or done:return
	pilot=u
	mount=display(u,.0)
	pod=mount.get_node("ThunderPearl")
	point=u.pos
	u.body.set_meta("lark",true)

func retire():
	done=true
	active=false
	if is_instance_valid(pod):pod.queue_free()
	pod=null

func drop(g):
	if done or loose:return
	if not active:
		retire()
		return
	loose=true
	air_time=0.
	drift=pilot.vel*.46
	if is_instance_valid(pod) and not pod.is_queued_for_deletion():
		pod.reparent(g)
	else:
		pod=jewel()
		g.add_child(pod)
	floor_y=maxf(g.sky.water_level,g.sky.height_at(point.x,point.z))+12.
	point.y=maxf(point.y,floor_y+540.)
	level=point.y
	pod.position=point
	g.calls.once(g,"larkFall")
	g.sound.play("move",-10.,1.25)

func recover(g,direct:bool):
	taken=true
	stolen=direct
	retire()
	g.special=0.
	g.familiar_sp.refill()
	g.duo.charge(g,32. if direct else 15.)
	g.health=minf(100.,g.health+(20. if direct else 9.))
	if pilot and pilot.alive:pilot.delay=maxf(pilot.delay,5.)
	g.announced(("夺取雷珠    /    耐久 +20" if direct else "回收雷珠    /    耐久 +9")+"     SP 恢复",2.45)
	g.sound.play("ok",-6.,1.21)
	g.calls.once(g,"larkGrab"+g.host.partner())

func tick(g,dt:float):
	if done or not pilot or g.down:return
	age+=dt
	if not loose:
		if not pilot.alive or pilot.retreat:
			drop(g)
			return
		point=pilot.pos
		display(pilot,age)
		if pilot.launch>0.:return
		var d:float=g.pos.distance_to(point)
		if not active:
			if d>4200. or g.ridge.storm.guiding or g.foreshadow.sector==1:return
			active=true
			g.calls.once(g,"larkTag")
		charge+=dt
		if g.human and d<=920. and g.clear_path(g.pos,point):
			capture+=dt
			if capture>=.55:
				recover(g,true)
				return
		else:capture=maxf(.0,capture-dt*2.)
		if (not exercise and charge>=DROP) or (g.pulse>0. and d<=1750.):drop(g)
		return
	air_time+=dt
	point+=drift*dt
	drift*=exp(-.91*dt)
	floor_y=maxf(g.sky.water_level,g.sky.height_at(point.x,point.z))+12.
	point.y=lerpf(level,floor_y,smoothstep(.0,14.,air_time))
	pod.position=point
	pod.rotation=Vector3(0.,age*2.,age)
	pod.scale=Vector3.ONE*(3.4+sin(age*4.)*.35)
	if point.distance_to(g.pos)<(1060. if g.human else 586.) and g.clear_path(g.pos,point):
		recover(g,false)
	elif air_time>=14.:
		lost=true
		retire()
		g.fx.burst(point,44.)
		if g.pos.distance_to(point)<800.:g.damaged(7.,"FIELD",point)

func render(g):
	if not active or done:return
	var p:Vector3=point if loose else pod.global_position
	if not loose:
		for i in [-1.,1.]:
			var tip:Vector3=pilot.pos+pilot.body.basis*Vector3(i*9.,1.,5.)
			g.fx.streak(tip,tip+pilot.body.basis.z*85.,1.15,Color(AMBER,.75))
	else:
		g.fx.streak(point,point+Vector3.UP*151.,3.5,MINT)
	g.fx.orb(p,13. if loose else 6.,Color(MINT,.43))

func hud(h,g):
	if not active or done or g.cut or g.map_open or g.ridge.storm.guiding or g.foreshadow.sector>=0:return
	if not loose and g.target!=pilot and point.distance_to(g.pos)>1800.:return
	var d:float=g.pos.distance_to(point)
	var color:=MINT if loose or capture>0. else AMBER
	var pos:Vector3=g.cam.to_local(point)
	var center:=Vector2(800.,450.)
	var mark:Vector2=g.cam.unproject_position(point) if pos.z<-.01 else center+Vector2(pos.x,-pos.y).normalized()*1700.
	var delta:=mark-center
	var r:=maxf(absf(delta.x)/526.,absf(delta.y)/204.)
	if r>1.:
		mark=center+delta/r
		var v:=delta.normalized()
		for i in [-1.,1.]:h.bar(mark+v*16.,mark+v.orthogonal()*i*10.,color,2.)
	elif loose:
		h.draw_arc(mark,18.,0.,TAU,42,color,2.3,true)
	if not loose and capture>0.:h.draw_arc(mark,40.,-PI*.5,TAU*capture/.55-PI*.5,60,MINT,4.,true)
	var info:String="拾取雷珠   %.1f s"%(14.-air_time) if loose else "云雀   搭档夺取" if g.human else "云雀   干扰卸载" if d<1750. else "云雀   携带雷珠"
	var y:float=mark.y+(47. if loose else 82.) if mark.y<555. else mark.y-76.
	h.box(mark.x-100.,y-16.,200.,23.,Color("071627c7"))
	h.txt(mark.x,y+1.,info+"   %d m"%int(d),15,color,true,1)
