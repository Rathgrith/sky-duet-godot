extends Node3D
## Stage history is visual only. The two prisms share the pilot's live
## skeleton. They cannot become contacts or participate in collisions.
const Edge=preload("res://magic/trophies/aurora/edge.gd")
const Shell=preload("res://magic/trophies/aurora/reflection.gdshader")
const Fan=preload("res://magic/trophies/aurora/pleat.gdshader")
const Blade=preload("res://magic/trophies/aurora/blade.gdshader")
const Chimes=[
	preload("res://ferry/aurora/divide.res"),
	preload("res://ferry/aurora/west.res"),
	preload("res://ferry/aurora/east.res"),
	preload("res://ferry/aurora/coda.res")]
const TONES:=[Color(.033,.71,1.23),Color(.59,.33,1.4),Color(.19,1.07,.8)]
const MOON:=Color(1.35,.85,.36)
var doubles:Array[Node3D]=[]
var fans:Array[MeshInstance3D]=[]
var actors:Array[ShaderMaterial]=[]
var props:Array[Node3D]=[]
var waves:Array[MeshInstance3D]=[]
var voices:Array[AudioStreamPlayer]=[]
var sound:WeakRef
var calm:=false

func _init():
	name="Glacier"
	hide()

func _process(_dt):
	if not visible or not sound:return
	var mixer=sound.get_ref()
	if not mixer:return
	for s in voices:
		if s.stream_paused!=mixer.paused:s.stream_paused=mixer.paused

func reset():
	hide()
	for m in waves:m.hide()
	for m in doubles:m.hide()
	for m in fans:m.hide()
	for s in voices:
		s.stop()
		s.stream_paused=false
	sound=null

func start(g):
	sound=weakref(g.sound)
	calm=not g.host.hud_shake
	if not voices:
		for i in Chimes.size():
			var s:=AudioStreamPlayer.new()
			s.stream=Chimes[i]
			s.volume_db=-9.6 if i==0 else -8.4
			s.pitch_scale=1.23 if i==0 else 1.14
			add_child(s)
			voices.append(s)
	voices[0].play()
	show()

func strike(slot:int):
	voices[slot+1].play()

func _surface(shader:Shader,id:int)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=shader
	m.render_priority=3
	m.set_shader_parameter("tone",TONES[id])
	return m

func _instance(parent:Node3D,mesh:Mesh,pigment:ShaderMaterial)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=pigment
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

# Folded paper opens along the ribs. The traveling ribbon has a raised
# spine, a swept back skirt and a circular leading profile matching Edge.
func _shape(paper:bool)->ArrayMesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps:=56 if paper else 48
	for i in steps+1:
		var u:=float(i)/steps
		var x:=u*2.-1.
		for j in 3:
			var v:=float(j-1)
			surface.set_uv(Vector2(u,float(j)*.5))
			surface.add_vertex(Vector3(x,v*(1.-.86*x*x),.24*x*x+.108*absf(v)*(1.-x*x)))
			if j>0 and i>0:
				var k:=i*3+j
				for n in [k-4,k-3,k,k-4,k,k-1]:surface.add_index(n)
	return surface.commit()

func _build(pilot):
	var paper:=_shape(true)
	var blade:=_shape(false)
	for i in 2:
		var echo:=Node3D.new()
		add_child(echo)
		doubles.append(echo)
		var color:=_surface(Shell,i)
		actors.append(color)
		var reflection:Sprite3D=pilot.body.get_node("FlightArt").duplicate()
		reflection.modulate=Color(.44,.94,1.,.68)
		echo.add_child(reflection)
		props.append(Node3D.new())
		echo.add_child(props.back())
		var fan:=_instance(self,paper,_surface(Fan,i))
		fan.custom_aabb=AABB(Vector3.ONE*-1.35,Vector3.ONE*2.7)
		fans.append(fan)
	for i in 3:
		var wave:=_instance(self,blade,_surface(Blade,i))
		wave.hide()
		waves.append(wave)

func _reflection(g,fan,i:int):
	var hand:=2.*i-1.
	var age:float=fan.age
	var after:float=0. if fan.released<0. else maxf(0.,age-fan.released)
	var opening:=smoothstep(.0,.41,age)
	var fade:float=smoothstep(.02,.29,age)*(1.-smoothstep(1.18,1.81,after))
	var fire:float=.0
	if fan.released>=.0:
		var strike_time:float=fan.released+(fan.STEP if hand==fan.side else .0)
		fire=1.-smoothstep(.0,.34,absf(age-strike_time))
	var p:Vector3=fan.mirror(g,hand)
	var side:Basis=g.pilot.basis
	var echo:=doubles[i]
	var fold:=fans[i]
	var axis:Vector3=g.cam.to_local(p)
	var room:=smoothstep(.31,1.65,-axis.z)
	fade*=room
	echo.visible=fade>.008
	fold.visible=echo.visible
	if not echo.visible:return
	var t:float=age*(.28 if calm else 1.)
	var pose:=side*Basis.from_euler(Vector3(-.08*fire,-hand*(.19+.3*fire),-.13*hand+fan.tilt*.22))
	echo.global_transform=Transform3D(pose,p)
	if props:props[i].transform=g.pilot.broom.transform
	var back:Vector3=side.x*hand*.24+side.y*.11+side.z*.16
	var open:=clampf(opening*(.62+.33*fan.power+.16*fire),.0,1.)
	fold.global_transform=Transform3D(side*Basis(Vector3.BACK,fan.tilt*.44+hand*(.19+.37*fire)),p+back)
	var cue:=Vector4(t,fade*(.84 if calm else 1.),fire,hand)
	actors[i].set_shader_parameter("cue",cue)
	cue.z=open
	fold.material_override.set_shader_parameter("cue",cue)
	var glow:=Color(TONES[i],fade*.56)
	g.fx._sprite(1,p+back,.36+.23*fire,glow,3.,.0,1.,-hand*t)
	var count:=10 if g.host.quality<2 else 19
	var pivot:Vector3=g.pos+side*Vector3(hand*.22,-.24,.11)
	var last:=pivot
	for k in range(1,count+1):
		var q:=float(k)/count
		var wave:=sin(PI*q)
		var at:=pivot.lerp(p+back,q)+side*Vector3(.0,wave*(.26+.12*sin(TAU*q+4.*t)),wave*-.3)
		g.fx._line(0,last,at,.013,.02,Color(TONES[i],fade*(.54+.3*fire)),1.81)
		if k%5==0:g.fx._sprite(1,at,.043,Color(MOON,fade*.61),3.,.0,1.,hand*2.*t)
		last=at

func _ribbon(g,fan,i:int):
	var e:Edge=fan.cuts[i]
	var age:float=fan.age
	var mesh:=waves[i]
	if e.done:
		mesh.hide()
		if not e.struck:return
		var t:=clampf((age-e.stopped)/.35,.0,1.)
		if t>=1.:return
		var r:=23.+62.*sqrt(t)
		for n in 9:
			var offset:Vector3=e.across.rotated(e.forward,TAU*n/9.)*r
			g.fx._line(0,e.mark+offset*.44,e.mark+offset,2.27,.28,Color(TONES[i],(1.-t)*.8),2.23)
		g.fx._sprite(1,e.mark,48.+t*21.,Color(MOON,(1.-t)*.87),3.,.0,1.,t*1.41)
		return
	var d:=e.distance
	var w:=e.span(d)
	var amount:float=smoothstep(.0,54.,d)*(1.-smoothstep(Edge.REACH-355.,Edge.REACH,d))
	mesh.visible=w>.01 and amount>.008
	if not mesh.visible:return
	var band:=minf(e.radius*1.12,w*.165)
	var pose:=Basis(e.across,e.normal,-e.forward).scaled_local(Vector3(w,band,w))
	mesh.global_transform=Transform3D(pose,e.p+e.forward*d)
	var bits:=0
	for j in Edge.STEPS:
		if not e.active[j] or not e.active[j+1]:continue
		bits|=1<<j
		var a:=e.point(j,d)
		var b:=e.point(j+1,d)
		if j in [0,Edge.STEPS-1]:
			var tip:=a if j==0 else b
			g.fx._sprite(1,tip,band*.9,Color(MOON,amount),3.,.0,1.,age*1.3)
			g.fx._line(0,tip-e.forward*minf(d*.48,187.),tip,.15,band*.26,Color(TONES[i],amount*.6),1.29)
		if j!=5 and j!=6:g.fx._line(0,a,b,band*.13,band*.13,Color(TONES[i],amount*.8),2.14)
	mesh.material_override.set_shader_parameter("cue",Vector4(age,amount*(.72 if calm else 1.),.0,.0))
	mesh.material_override.set_shader_parameter("intact",bits)

func draw(g,fan):
	if not doubles:_build(g.pilot)
	for i in 2:_reflection(g,fan,i)
	for i in fan.cuts.size():_ribbon(g,fan,i)
