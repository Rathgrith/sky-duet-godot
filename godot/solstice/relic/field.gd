extends Node3D
## Solstice's field is visual only. Entry, escape and pickup all belong
## to the director. No collision body or timer is created here.
const Yard=preload("res://solstice/relic/astrolabe.gd")
const Dial=preload("res://solstice/relic/dial.gdshader")
const Corona=preload("res://solstice/relic/corona.gdshader")
const Amber=preload("res://solstice/relic/amber.gdshader")
const Halo=preload("res://solstice/relic/halo.gdshader")
const Gather=preload("res://solstice/relic/gather.res")
const Escape=preload("res://solstice/relic/eclipse.res")
const Batch=preload("res://duet/portal.gd").Batch
const Spark=preload("res://vfx/light.gdshader")
const Ribbon=preload("res://duet/portal_ray.gdshader")
const CENTER:=Vector3(0.,2400.,0.)
const HONEY:=Color(1.,.415,.024)
const SAND:=Color(1.,.81,.339)
const MILK:=Color(1.,.965,.719)
const FIRE:=Color(1.,.047,.009)
const ARRIVE:=.58
const CAPACITY:=16
static var face:ArrayMesh
static var jewel:ArrayMesh

class Gate:
	var key:=-1
	var body:MeshInstance3D
	var aura:MeshInstance3D
	var dial:=ShaderMaterial.new()
	var mist:=ShaderMaterial.new()
	var glow:=.0
	var heat:=.0
	var phase:=.0
	var flare:=.0

class Event:
	var point:Vector3
	var head:Vector3
	var takes:bool
	var t:=.0
	var seed_:float
	var axis:Basis
	var reach:float

var gates:Array[Gate]=[]
var events:Array[Event]=[]
var lines:Batch
var lights:Batch
var settings:Batch
var crystals:=MultiMesh.new()
var gold:=ShaderMaterial.new()
var count:=0
var voices:Array[AudioStreamPlayer]=[]
var sound:WeakRef
var serial:=0
var clock:=.0
var calm:=false

func _instance(key:String,geometry:Mesh,surface:ShaderMaterial)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=key
	part.mesh=geometry
	part.material_override=surface
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _build():
	if not face:
		face=Yard.new().gate()
		jewel=Yard.new().jewel()
	var screen:=QuadMesh.new()
	screen.size=Vector2.ONE*1432.
	for i in 4:
		var gate:=Gate.new()
		gate.dial.shader=Dial
		gate.mist.shader=Corona
		gate.mist.render_priority=1
		gate.body=_instance("SolarDial%d"%i,face,gate.dial)
		gate.aura=_instance("Corona%d"%i,screen,gate.mist)
		gates.append(gate)
	crystals.transform_format=MultiMesh.TRANSFORM_3D
	crystals.use_custom_data=true
	crystals.mesh=jewel
	crystals.instance_count=64
	crystals.visible_instance_count=0
	var pool:=MultiMeshInstance3D.new()
	pool.name="Sunshards"
	pool.multimesh=crystals
	gold.shader=Amber
	pool.material_override=gold
	pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	settings=Batch.new(self,Halo,48,4)
	lights=Batch.new(self,Spark,512,6)
	lines=Batch.new(self,Ribbon,1024,5)
	var span:=AABB(Vector3(-23000,-7000,-23000),Vector3(46000,23000,46000))
	crystals.custom_aabb=span
	for item in [settings,lights,lines]:item.data.custom_aabb=span
	for i in 4:
		var player:=AudioStreamPlayer.new()
		player.name="Crystal%d"%i
		player.stream=Gather if i<3 else Escape
		player.volume_db=-6.4 if i<3 else -7.2
		add_child(player)
		voices.append(player)

func setup(g):
	if not gates:_build()
	clear()
	sound=weakref(g.sound) if g!=null and "sound" in g and g.sound is Object else null
	calm=_quiet(g)

func _quiet(g)->bool:
	return g!=null and "host" in g and g.host!=null and "hud_shake" in g.host and not g.host.hud_shake

func _process(_dt):
	if not sound or not visible:return
	var mix=sound.get_ref()
	if mix==null or not "paused" in mix:return
	for v in voices:
		if v.stream_paused!=mix.paused:v.stream_paused=mix.paused

func clear():
	hide()
	for player in voices:
		player.stop()
		player.stream_paused=false
	for gate in gates:
		gate.key=-1
		gate.body.hide()
		gate.aura.hide()
	for batch in [settings,lights,lines]:
		if batch:
			batch.count=0
			batch.publish()
	if crystals.instance_count:crystals.visible_instance_count=0
	events.clear()
	clock=.0
	serial=0
	count=0

func _portal(gate:Gate,record,dt:float):
	var p:Vector3=record.pos
	var heat:=clampf(record.heat,.0,1.) if record.active else .0
	var energy:=1. if record.active else .0
	if gate.key!=record.id:
		gate.key=record.id
		gate.phase=.0
		gate.flare=.0
		gate.heat=heat
		gate.glow=energy
		for shader in [gate.dial,gate.mist]:
			shader.set_shader_parameter("index",float(gate.key))
	gate.body.visible=true
	gate.aura.visible=true
	var toward:=p.direction_to(CENTER)
	if toward.is_zero_approx():toward=Vector3.BACK
	var up:=Vector3.UP if absf(toward.y)<.99 else Vector3.BACK
	gate.body.transform=Transform3D(Basis.looking_at(toward,up,true),p)
	gate.aura.transform=gate.body.transform
	gate.glow=lerpf(gate.glow,energy,1.-exp(-dt*9.6))
	gate.heat=lerpf(gate.heat,heat,1.-exp(-dt*13.4))
	gate.flare=move_toward(gate.flare,.0,dt*1.36)
	if not calm:gate.phase+=dt*(.57+gate.glow*(.86+heat*1.43))
	for shader in [gate.dial,gate.mist]:
		shader.set_shader_parameter("phase",gate.phase)
		shader.set_shader_parameter("ember",gate.glow)
		shader.set_shader_parameter("heat",gate.heat)
		shader.set_shader_parameter("blast",gate.flare*(.22 if calm else 1.))
	gate.dial.set_shader_parameter("lamp",.93)
	gate.dial.set_shader_parameter("time_s",.0 if calm else clock)

func _crystal(p:Vector3,scale_:float,angle:float,alert:float,fire:float):
	if count>=crystals.instance_count or scale_<.045:return
	var frame:=Basis(Vector3.UP,angle)*Basis.from_scale(Vector3.ONE*scale_)
	crystals.set_instance_transform(count,Transform3D(frame,p))
	crystals.set_instance_custom_data(count,Color(angle,alert,fire,0.))
	count+=1

func _shard(drop,eye:Vector3):
	if drop.left<=0.:return
	var range_:float=eye.distance_to(drop.pos)
	if range_>21000.:return
	var seed_:float=float(drop.id)*2.39996
	var danger:=1.-smoothstep(1.,8.,drop.left)
	var t:=seed_+(.0 if calm else clock)
	var pulse:=.5+.5*sin(t*(3.6+4.7*danger))
	var size:=clampf(range_*.0081,26.,128.)*smoothstep(.0,.37,drop.left)
	var p:Vector3=drop.pos+Vector3.UP*(.19*size*sin(1.37*t))
	_crystal(p,size,t*1.26,danger,.0)
	settings.sprite(p,size*2.91,Color.WHITE,.96,pulse)
	lights.sprite(p,size*3.37,HONEY,.19+.04*pulse,.0)
	for i in 2:
		var sign_:=float(2*i-1)
		var crown:=p+Vector3.UP*size*sign_*2.18
		lights.sprite(crown,size*.91,MILK,.65+.27*pulse,2.,1.7)
		lines.line(crown,crown+Vector3.UP*size*sign_*(1.78+.61*pulse),size*.048,HONEY,.47,1.,size*.012)
	if calm or range_>6200.:return
	# Slow, counter-rotating particles mark the same world position in
	# first-person and rear chase views. No screen text or locator.
	for i in 9:
		var a:=t*1.79+i*TAU/9.
		var k:=fposmod(t*.28+i*.434,1.)
		var r:=size*(1.48+sin(k*PI)*.36)
		var q:=p+Vector3(cos(a)*r,size*(k-.5)*3.4,sin(a)*r)
		lights.sprite(q,size*.31,SAND,.58*sin(PI*k),2.,.93)

func _event(g,at:Vector3,takes:bool):
	if not gates:setup(g)
	if events.size()>=CAPACITY:events.pop_front()
	var e:=Event.new()
	e.point=at
	e.head=at
	e.takes=takes
	e.seed_=serial*1.618
	e.reach=at.distance_to(g.pos)
	var hand:=at.direction_to(g.pos)
	if hand.is_zero_approx():hand=Vector3.FORWARD
	e.axis=Basis.looking_at(hand,Vector3.UP if absf(hand.y)<.98 else Vector3.BACK,true)
	if not takes:
		var limit:=830.
		var near:Gate
		for gate in gates:
			if not gate.body.visible:continue
			var dist:=gate.body.position.distance_to(at)
			if dist<limit:
				near=gate
				limit=dist
		if near:
			e.axis=near.body.basis
			near.flare=1.
	events.append(e)
	var v:=voices[serial%3 if takes else 3]
	v.pitch_scale=[1.,1.05946,1.,.94387][serial%4] if takes else 1.
	v.play()
	serial+=1
	show()

func pickup(g,at:Vector3):
	_event(g,at,true)

func escape(g,at:Vector3):
	_event(g,at,false)

func _thread(e:Event,end:Vector3,turn:float,amount:float,u:float)->Vector3:
	var theta:=turn+u*3.92
	var center:=e.point.lerp(end,smoothstep(.0,1.,u))
	return center+(e.axis.x*cos(theta)+e.axis.y*sin(theta))*amount*sin(u*PI)

func _collect(g,e:Event):
	var u:=clampf(e.t/ARRIVE,.0,1.)
	var phase:=sin(u*PI)
	var radius:=clampf(e.reach*.16,32.,223.)*(.44 if calm else 1.)
	var human:bool="human" in g and g.human
	var end:Vector3=g.pos+Vector3.UP*(.75 if human else 2.)
	var distance:=24.
	if "cam" in g and g.cam!=null:
		distance=g.cam.position.distance_to(end)
		# In the cockpit the pilot is behind the near plane. Resolve the
		# last few metres beneath the reticle instead of clipping the crown.
		if distance<6.:
			end=g.cam.position-g.cam.basis.z*7.6-g.cam.basis.y*1.3
			distance=7.6
	if u<1.:
		e.head=_thread(e,end,e.seed_,radius*.48,u)
		var point:=e.head
		var size:=clampf(e.reach*.016,12.,64.)*pow(1.-u,.77)
		_crystal(point,size,e.seed_+u*3.4,.0,1.)
		lights.sprite(point,size*3.32,SAND,.21,0.,2.)
		lights.sprite(point,size*3.18,MILK,.67,2.,1.5)
		for i in (2 if calm else 5):
			var angle:=e.seed_+i*TAU/5.
			var r:=radius*(.48 if i==0 else .82+.07*i)
			var p:=_thread(e,end,angle,r,u)
			var tint:=MILK if i==0 else HONEY if i%2 else SAND
			lights.sprite(p,clampf(radius*.114,2.,16.)*(1.-u*.91),tint,.65,2.,1.)
			for j in 12:
				var y:=maxf(.0,u-(j+1)*.025)
				var q:=_thread(e,end,angle,r,y)
				var weight:=(1.-j/12.)*(1.-u*.77)
				if not calm and j%3==1:
					lights.sprite(p,clampf(radius*.072,.33,6.3)*weight,tint,.57*weight,2.,.83)
				lines.line(p,q,clampf(radius*.034,.87,5.7)*weight,tint,(.43+.5*phase)*weight,2.14)
				p=q
				if y<=.0:break
	# The final bell lands on the rising crown, not the start of the glide.
	if e.t<ARRIVE-.047:return
	var life:=clampf((e.t-ARRIVE+.047)/.59,.0,1.)
	var reach:=clampf(distance*.266,1.8,6.2 if human else 14.)*(.24+.76*sqrt(life))
	for i in (5 if calm else 14):
		var a:=TAU*i/14.+e.seed_+.76*life
		var d:=Vector3(cos(a),1.24*sin(a),.37*cos(3.*a))
		var p:=end+d*reach
		var tint:=SAND if i%3 else MILK
		lights.sprite(p,reach*.19,tint,.77*(1.-life),2.,.83)
		lines.line(end.lerp(p,.76+.2*life),p,.158,tint,.64*(1.-life),2.76)
	lights.sprite(end,reach*.93,HONEY,.17*(1.-life),4.,.0)

func _collapse(e:Event):
	var u:=clampf(e.t/1.36,.0,1.)
	var angle:=e.seed_+.88*u
	var peak:=sin(PI*pow(u,.62))
	if calm:peak*=.37
	var radius:=344.*pow(u,.52)
	var point:=e.point
	lights.sprite(point,96.+radius,FIRE,peak*.37,.0)
	lights.sprite(point,32.+101.*peak,SAND,peak*.76,2.)
	for i in (10 if calm else 27):
		var a:=i*2.39996+angle
		var r:=radius*(.72+.31*sin(i*2.27))
		var p:=point+e.axis*Vector3(cos(a)*r,sin(a)*r,134.*u*u*sin(3.*a))
		var ink:=FIRE if i%3 else HONEY
		lights.sprite(p,17.+8.*sin(a),ink,.71*peak,2.,1.)
		lines.line(p.lerp(point,.18*peak),p,2.97*peak,ink,peak*.78,2.28)
	for i in 48:
		var a:=i*TAU/48.+angle
		var b:=a+TAU/48.
		var reach:=radius*1.42
		var p:=point+e.axis*Vector3(cos(a)*reach,sin(a)*reach,0.)
		var q:=point+e.axis*Vector3(cos(b)*reach,sin(b)*reach,0.)
		lines.line(p,q,4.9*peak,FIRE,peak*.61,1.82)

func advance(g,dt:float,portals:Array,drops:Array):
	if not gates:setup(g)
	dt=maxf(.0,dt)
	clock+=dt
	calm=_quiet(g)
	var eye:Vector3=g.cam.position if "cam" in g and g.cam!=null else g.pos
	for i in gates.size():
		if i<portals.size():_portal(gates[i],portals[i],dt)
		else:
			gates[i].body.hide()
			gates[i].aura.hide()
	count=0
	gold.set_shader_parameter("clock",.0 if calm else clock)
	for d in drops:_shard(d,eye)
	for i in range(events.size()-1,-1,-1):
		var e:=events[i]
		e.t+=dt
		if e.t>=(1.14 if e.takes else 1.36):
			events.remove_at(i)
		elif e.takes:_collect(g,e)
		else:_collapse(e)
	crystals.visible_instance_count=count
	for batch in [lines,lights,settings]:batch.publish()
	visible=not portals.is_empty() or count>0 or not events.is_empty() or voices.any(func(p):return p.playing)
