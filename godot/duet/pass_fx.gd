extends RefCounted
## The portal retires its disc a few frames after a swap. These batches
## live alongside it under g.fx, so continuous trails survive that fold.
const PAINT=preload("res://duet/pass_paint.gdshader")
const CAPACITY:=156
const LIMIT:=6
const DT:=1./120.
var arcs=preload("res://duet/pass_arc.gd").new()
var cloud=preload("res://duet/pass_mist.gd").new()
var relay=preload("res://duet/pass_relay.gd").new()
var eye:=Vector3.ZERO
var sight:=Vector3.FORWARD
var target:=Vector3.FORWARD
var pilot:=0
var quiet:=false
var clock:=-INF
var cards:MultiMesh
var ink:ShaderMaterial
var count:=0
var lines:=0
var charms:Dictionary={}
var counters:=0
var _pigments:Dictionary={}
var fx

class Charm:
	var phase:float
	var side:float
	var counter:bool
	var points:=PackedVector3Array()
	var last:Vector3
	var age:=.0
	var tick:=0
	func sample(p:Vector3,t:float):
		# A close pass can slow down while the bloom and camera continue
		# at full rate. Keep the taper on the projectile's own clock.
		var end:=floori((t+.0000001)/DT)
		tick=maxi(tick,end-LIMIT)
		while tick<end:
			tick+=1
			var v:=last.lerp(p,clampf((tick*DT-age)/maxf(.0000001,t-age),0.,1.))
			if points.size() and points[0].distance_squared_to(v)<=15.:continue
			if points.size()>=LIMIT:points.resize(LIMIT-1)
			points.insert(0,v)
		last=p
		age=t

func _build(g):
	var view:=MultiMeshInstance3D.new()
	view.name="AerialMotifs"
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.
	ink=ShaderMaterial.new()
	ink.shader=PAINT
	ink.render_priority=6
	quad.material=ink
	cards=MultiMesh.new()
	cards.transform_format=MultiMesh.TRANSFORM_3D
	cards.use_colors=true
	cards.use_custom_data=true
	cards.mesh=quad
	cards.instance_count=CAPACITY
	cards.visible_instance_count=0
	cards.custom_aabb=AABB(Vector3.ONE*-65000.,Vector3.ONE*130000.)
	view.multimesh=cards
	g.fx.add_child(view)

func dye(hex:int)->Color:
	if not _pigments.has(hex):
		_pigments[hex]=Color.hex((hex<<8)|255).srgb_to_linear()
	return _pigments[hex]

func card(p:Vector3,r:float,hue:Color,a:float,kind:float,pixels:=.0,ratio:=1.,angle:=.0,power:=1.):
	if count>=CAPACITY or a<.005 or r<.00001:return
	cards.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(r,r*ratio,power)),p))
	cards.set_instance_color(count,Color(hue,a))
	cards.set_instance_custom_data(count,Color(kind,pixels,angle,p.x*.03+p.z*.001))
	count+=1

func lamp(p:Vector3,r:float,hue:Color,a:float,kind:=.0,pixels:=.0,ratio:=1.,angle:=.0,power:=1.):
	if a>=.005:fx._sprite(1,p,r,Color(hue,a),kind,pixels,ratio,angle,power)

func line(a:Vector3,b:Vector3,w:float,hue:Color,alpha:float,power:float,end:float=-1.):
	if alpha<.005:return
	fx._line(0,a,b,w,end if end>=0. else w,Color(hue,alpha),power)
	lines+=1

func clearance(p:Vector3,slip:bool)->float:
	var ray:=p-eye
	var depth:=ray.dot(sight)
	if depth<1.:return .0
	ray=ray.normalized()
	var obstruction:=maxf(ray.dot(sight),ray.dot(target))
	if slip:return smoothstep(1.55,3.6,depth)*(1.-smoothstep(.9902,.9984,obstruction))
	return smoothstep(1.,2.9,depth)*(1.-smoothstep(.988,.998,obstruction))

func charm(shot,counter:bool,index:int):
	var item:=Charm.new()
	item.counter=counter
	item.side=1. if index%2 else -1.
	item.phase=index*.94
	item.last=shot.p
	charms[shot]=item

func _bolt(g,s,bullet:Charm):
	bullet.sample(s.p,s.age)
	var p:Vector3=s.p
	var dist:float=p.distance_to(g.pos)
	var r:=1.72*lerpf(.054,1.,smoothstep(0.,91.,dist))
	var front:=dye(0xffb429 if pilot else 0xff294b)
	var wake:=front
	if bullet.counter:
		counters+=1
		front=dye(0xbaf4ff if pilot else 0xffd07d)
		wake=dye(0x52caff if pilot else 0xff9042)
	var n:=bullet.points.size()
	if n>1:
		var prev:=p
		var width:=r
		for j in range(1,n):
			var fade:=1.-float(j)/n
			var next:=bullet.points[j]
			var end:=1.72*lerpf(.034,1.,smoothstep(0.,91.,next.distance_to(g.pos)))
			line(prev,next,width*(.69+fade*.368),wake,fade*.68,2.21,end*fade*.93)
			prev=next
			width=end
	else:
		var finish:Vector3=p-s.v.normalized()*clampf(dist*.38,6.,51.)
		line(p,finish,r*1.63,wake,.84,2.68,r*.24)
		line(p,finish,r*.49,dye(0xe1fffe),.94,2.1,r*.08)
	card(p,r*1.26,front,.98,8. if pilot else 4.,4.15,1. if pilot else 1.75,clock*7.2*bullet.side+bullet.phase)
	lamp(p,r*3.04,wake,.77,.0,4.)

func erase(g,shot):
	relay.erase(g,shot)

func draw(g):
	if not cards:_build(g)
	fx=g.fx
	count=0
	lines=0
	counters=0
	var t:float=g.duo.simulation_time
	var blocked:bool=g.cut!="" or g.down or g.phase_done or g.mission==0 and g.air.pending
	if blocked or t<clock:
		charms.clear()
		arcs.clear(g)
		relay.clear()
		cloud.clear()
	clock=t
	if not blocked:
		pilot=g.host.pilot
		quiet=not g.host.hud_shake
		eye=g.cam.global_position
		sight=-g.cam.global_basis.z
		target=(g.aim(g.target)-eye).normalized() if g.target and g.target.alive else sight
		if charms:
			for shot in charms.keys():
				if shot.left<=0. or not g.projectiles.has(shot):charms.erase(shot)
				else:_bolt(g,shot,charms[shot])
		arcs.draw(self,g)
		relay.draw(self,g)
		cloud.draw(self,g)
	if count:ink.set_shader_parameter("moment",clock)
	cards.visible_instance_count=count
