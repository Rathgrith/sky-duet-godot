extends Node3D
var pass_fx=preload("res://duet/pass_fx.gd").new()
## Local metre-scale choreography of Apparition.draw. The portrait has its
## own shifting pose; use the flight attitude before the gesture was applied.
const Crest = preload("res://duet/portal_crest.gdshader")
const Paper = preload("res://duet/portal_paper.gdshader")
const Ray = preload("res://duet/portal_ray.gdshader")
const Spark = preload("res://vfx/light.gdshader")
const STAMPS = [preload("res://duet/crest0.res"),preload("res://duet/crest1.res")]
const COLORS = [["e80b37","ff4667","ffb387","ff294b"],["ff921d","ffda55","72f5ff","ffb429"]]

# Keep the effect independent of the live projectile pool so a paused shot
# or a replay can move its camera around the same world-space geometry.
class Batch:
	var data:=MultiMesh.new()
	var ink:=ShaderMaterial.new()
	var count:=0

	func _init(parent,shader:Shader,capacity:int,priority:int):
		var node:=MultiMeshInstance3D.new()
		ink.shader=shader
		ink.render_priority=priority
		var quad:=QuadMesh.new()
		quad.size=Vector2(2.,2.)
		quad.material=ink
		data.mesh=quad
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.use_colors=true
		data.use_custom_data=true
		data.instance_count=capacity
		data.visible_instance_count=0
		data.custom_aabb=AABB(Vector3.ONE*-256.,Vector3.ONE*512.)
		node.multimesh=data
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

	func put(p:Vector3,scale_:Vector3,c:Color,alpha:float,extra:Color):
		if alpha<.005 or count>=data.instance_count: return
		data.set_instance_transform(count,Transform3D(Basis.from_scale(scale_),p))
		data.set_instance_color(count,Color(c,alpha))
		data.set_instance_custom_data(count,extra)
		count+=1

	func sprite(p:Vector3,r:float,c:Color,alpha:float,style:=0.,minimum:=0.,ratio:=1.,angle:=0.,energy:=1.):
		put(p,Vector3(r,r*ratio,energy),c,alpha,Color(style,minimum,angle,p.x*.03+p.z*.001))

	func line(a:Vector3,b:Vector3,width:float,c:Color,alpha:float,energy:float,end:float=0.):
		var d:=b-a
		if d.length_squared()<.0000001: return
		put((a+b)*.5,Vector3(width,end if end>0. else width,energy),c,alpha,Color(d.x,d.y,d.z,0.))

	func publish():
		data.visible_instance_count=count
		count=0

var disc:=MeshInstance3D.new()
var ink:=ShaderMaterial.new()
var lines:Batch
var lights:Batch
var cards:Batch
var star:=false
var loaded:=-1
var red:Color
var light:Color
var tip:Color
var tint:Color
var ivory:=Color("fffbe0").srgb_to_linear()
var golden:=Color("ffbf47").srgb_to_linear()
var ice:=Color("42d5ff").srgb_to_linear()
var start:=-100.
var dual:=false
enum { IDLE, RELEASE, PICKUP, RESCUE, SPELL, TANDEM }

# Snapshots share immutable burst descriptions. A seek can then recompute
# the exact particle positions without keeping a copy of every instance.
class Cue:
	var action:int
	var progress:float
	var rate:float
	var attitude:Basis
	var bursts:Array
	var trail:Array

class Burst:
	var point:Vector3
	var size:float
	var birth:float
	var tint:Color
	var particles:=[]

var previous:=""
var action:=IDLE
var progress:=0.
var rate:=0.
var q:=Basis.IDENTITY
var r:=0.
var origin:=Vector3.ZERO
var strength:=0.
var phase:=0.
var scatter:Array[Burst]=[]
# fx.js streaks: the two sparks belong to the returning pilot, not to
# the escort. Keep only the last .11 s of world-space samples.
const TRAIL_SPAN:=.11
var trail:=[]
var rng:=RandomNumberGenerator.new()

func _init():
	name="Apparition"
	visible=false
	disc.mesh=QuadMesh.new()
	disc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.shader=Crest
	ink.render_priority=3
	disc.material_override=ink
	add_child(disc)
	lines=Batch.new(self,Ray,240,7)
	cards=Batch.new(self,Paper,156,8)
	lights=Batch.new(self,Spark,114,9)
	rng.seed=393

func _select(index:int):
	loaded=index
	star=index==1
	ink.set_shader_parameter("crest",ImageTexture.create_from_image(STAMPS[index]))
	var palette:Array=COLORS[index]
	red=Color(palette[0]).srgb_to_linear()
	light=Color(palette[1]).srgb_to_linear()
	tip=Color(palette[2]).srgb_to_linear()
	tint=Color(palette[3]).srgb_to_linear()

func cast(t:float,linked:bool):
	start=t
	dual=linked

func capture()->Cue:
	if not visible: return null
	var cue:=Cue.new()
	cue.action=action
	cue.progress=progress
	cue.rate=rate
	cue.attitude=q
	cue.bursts=scatter.duplicate()
	cue.trail=trail.duplicate()
	return cue

func replay(g,a:Cue,b:Cue,weight:float,dt:float):
	if not a:
		visible=false
		disc.visible=false
		return
	if loaded!=g.host.pilot: _select(g.host.pilot)
	q=a.attitude
	action=a.action
	progress=a.progress+dt*a.rate
	if b and a.action==b.action and weight>0.:
		q=a.attitude.slerp(b.attitude,weight)
		progress=lerpf(a.progress,b.progress,weight)
	_draw_cue(g,a.bursts,a.trail)

func update(g,dt:float):
	g.magic.chant.draw(g)
	pass_fx.draw(g)
	if loaded!=g.host.pilot: _select(g.host.pilot)
	if g.cut:
		visible=false
		disc.visible=false
		previous=""
		scatter.clear()
		trail.clear()
		start=-100.
		return
	var kind:String="detach" if g.detach>0. else "return" if g.return_t>0. else ""
	var now:float=g.pilot.time
	while scatter and now-scatter[0].birth>=1.25: scatter.pop_front()
	if kind and kind!=previous:
		start=-100.
		if kind=="detach": _spray(g.pilot.global_position,.9,now-dt)
	previous=kind
	if kind!="return": trail.clear()
	if g.duo.contact: _spray(g.pilot.global_position,.45,now-dt)
	var age:float=g.time-start
	var span:=1.55 if dual else 1.32
	action=IDLE
	rate=0.
	progress=0.
	if g.human and age>=0. and age<span:
		action=TANDEM if dual else SPELL
		rate=1./span
		progress=age*rate
	elif kind:
		var tr:Dictionary=g.duo.transition(g)
		action=RELEASE if kind=="detach" else PICKUP if tr.recall else RESCUE
		# The aircraft completes the manoeuvre before the switch cooldown
		# expires. Only the rendezvous duration controls the ring radius.
		rate=1./(tr.recall.duration if tr.recall else tr.duration)
		progress=tr.elapsed*rate
	if action==IDLE and not scatter:
		visible=false
		disc.visible=false
		return
	q=g.rider.basis
	if kind=="return": _record_trail(now,g.pilot.global_position)
	_draw_cue(g,scatter,trail)

func _draw_cue(g,bursts:Array,path:Array):
	global_position=g.pilot.global_position
	var socket:Vector3=g.hero.to_global(g.duo.offset)-global_position
	disc.visible=false
	for burst in bursts: _particles(burst,g.pilot.time)
	if action in [RELEASE,PICKUP,RESCUE]:
		_fold(g.pilot.seal,socket,g.pilot.time)
		if action!=RELEASE: _return_streaks(path,g.pilot.time,g.pilot.seal)
	if action!=RESCUE and action!=IDLE and progress<(1.12 if action==PICKUP else 1.):
		dual=action==TANDEM
		_gate(progress,action in [SPELL,TANDEM],action==RELEASE,socket,g.host.hud_shake)
	visible=disc.visible or lines.count>0 or cards.count>0 or lights.count>0
	cards.ink.set_shader_parameter("moment",g.pilot.time+.005*global_position.x+global_position.z/6000.)
	lines.publish()
	cards.publish()
	lights.publish()

func _gate(t:float,spell:bool,release:bool,socket:Vector3,shake:bool):
	var linked:=spell and dual
	if spell:
		strength=smoothstep(.015,.18,t)*(1.-smoothstep(.61,1.,t))
		r=1.13+.37*t if linked else .93+.9*smoothstep(0.,.29,t)+.47*t
	elif release:
		strength=smoothstep(.02,.21,t)*(1.-smoothstep(.59,.99,t))
		r=.7+2.87*smoothstep(.02,.42,t)-1.91*smoothstep(.38,.95,t)
	else:
		strength=smoothstep(.01,.18,t)*(1.-smoothstep(.91,1.12,t))
		r=1.21+5.82*smoothstep(.18,.65,t)-6.58*smoothstep(.69,1.14,t)
	if strength<.001: return
	var sign_:=1. if star else -1.
	phase=sign_*(.44+t*(2.25 if spell else 3.8))
	origin=q*Vector3(0,.02,-r*(.76 if spell else .41))
	disc.visible=true
	disc.position=origin
	disc.basis=q*Basis.from_euler(Vector3(-.17,-.13*sin(phase),phase*.46)).scaled(Vector3.ONE*2.06*r)
	ink.set_shader_parameter("opacity",strength*(.48 if linked else .65 if spell else .87))
	_spirals(sign_,linked)
	if linked: return
	_wards(t)
	if not spell: _link(t,release,socket,shake)

func _orb(distance:float,a:float,z:float)->Vector3:
	return origin+q*Vector3(distance*cos(a),distance*sin(a),z)

func _spirals(sign_:float,linked:bool):
	for j in 2:
		var base:=phase+PI*j
		var tone:=(golden if j==0 else ice) if linked else tip if j==1 and star else red
		var last:=Vector3.ZERO
		for i in 33:
			var u:=i/32.
			var a:=base-sign_*(1.-u)*2.54
			var p:=_orb(r*(.81+.49*u+.071*sin(2.*a)),a,(u-.53)*r*.91)
			if i:
				lines.line(last,p,r*(.004+.049*u),tone,u*strength*.69,2.)
				lines.line(last,p,r*(.002+.011*u),ivory,u*strength*.77,2.13)
			last=p
		lights.sprite(last,r*.39,tone if linked else light,.58*strength)
		lights.sprite(last,r*.29,ivory,.73*strength,3.,0.,1.,phase*.3)

func _wards(t:float):
	var n:=10 if star else 8
	for j in n:
		var a:=phase*.79+TAU*j/n
		var p:=_orb(r*(1.07+.14*cos(a*3.+t*6.)),a,r*.24*sin(a*2.4+t*4.4))
		var shade:=tip if star and j%3==0 else light
		cards.sprite(p,r*(.112 if star else .063),shade,strength,8. if star else 13.,0.,1. if star else 2.28,a+(phase if star else -1.23),1.54)
		lights.sprite(p,r*.19,shade,.46*strength)
		for k in 3:
			var life:=fposmod(j*.724+k*.341+t*1.74,1.)
			var gain:=strength*4.*life*(1.-life)
			var fleck:=_orb(r*(1.04+life*.71),a-.54*life,life*r*1.04)
			cards.sprite(fleck,(.012+(j%3)*.006)*r,shade,gain,8. if star else 7.,0.,1. if star else .61,-a*2.,1.7)
			if k==0: lights.sprite(fleck,r*.14,ivory,.47*gain,3.,0.,.85,a*.2)

func _link(t:float,release:bool,socket:Vector3,shake:bool):
	var d:=socket.length()
	var k:=strength*smoothstep(.4,5.,d)*(1.-smoothstep(36.,95.,d))
	if k<=.001: return
	var pulse:=smoothstep(.14,.88,t)
	if release: pulse=1.-pulse
	for side:float in [-1.,1.]:
		var last:=Vector3.ZERO
		for i in 23:
			var f:=i/22.
			var u:=sin(PI*f)
			var a:=side*PI*.5+f*4.3+phase
			var curl:=u*minf(2.6,.22*d)
			var p:=socket*f+q*Vector3(curl*cos(a),curl*sin(a)+u*minf(6.,d*.156),0.)
			var tone:=red if side>0. else tip
			var peak:=maxf(0.,1.-absf(f-pulse)*6.)
			var glow:=peak*peak*k*(1. if shake else .35)
			if i:
				lines.line(last,p,.088,tone,.68*k,2.6)
				if glow>.005: lines.line(last,p,.048+minf(.43,.009*d),tone,.34*glow,2.1)
			if i%3==1: lights.sprite(p,.27,ivory,.63*k,3.,1.)
			if glow>.08:
				var radius:=minf(2.27,.044*d)
				lights.sprite(p,radius,tone,.53*glow,0.,0.,1.,a,1.6)
				lights.sprite(p,.38*radius,ivory,.82*glow,3.,1.,1.,a,1.5)
			last=p

func _fold(seal:float,socket:Vector3,t:float):
	if seal>0. and seal<1.:
		var bloom:=4.*seal*(1.-seal)
		lights.sprite(Vector3.ZERO,1.86+bloom*.39,tint,bloom*.9,0.,0.,1.,0.,1.45)
		lights.sprite(Vector3.ZERO,1.51,ivory,bloom*.86,3.,0.,1.,t*3.)
		var d:=socket.length()
		if d>.24 and d<30.:
			lines.line(socket,Vector3.ZERO,.051,tint,bloom*.52*(1.-smoothstep(13.,30.,d)),2.,.121)
		for i in 12:
			var a:=i*TAU/12.+t*5.
			var v:=.34+bloom*.71
			var p:=q*Vector3(v*cos(a),(i%3-1)*.43+.13*sin(a),v*sin(a))
			cards.sprite(p,.125,tint,bloom*.92,8. if star else 6.,0.,1.,a)

func _record_trail(now:float,p:Vector3):
	if trail and (now<trail[0][0] or p.distance_squared_to(trail[0][1])>610.*610.):
		trail.clear()
	if not trail or now-trail[0][0]>TRAIL_SPAN*.05:
		trail.push_front([now,p,q*Vector3(-.32,.09,.07),q*Vector3(.32,.09,.07)])
	while trail and now-trail.back()[0]>TRAIL_SPAN: trail.pop_back()

func _return_streaks(path:Array,now:float,seal:float):
	if seal>=1.:return
	for i in 2:
		var p:=q*Vector3(.32 if i else -.32,.09,.07)
		lights.sprite(p,.38,tint,.81*(1.-seal))
		var radius:=.113*.64
		for sample in path:
			var age:float=(now-sample[0])/TRAIL_SPAN
			if age<0.:continue
			if age>=1.:break
			var next:Vector3=sample[1]-global_position+sample[i+2]
			var width:=.113*(.74+1.89*age)
			lines.line(p,next,radius,tint,.65*(1.-seal)*pow(1.-age,1.43),1.96,width)
			radius=width
			p=next

# Spent paper stays in world space at the release point.
func _spray(at:Vector3,size:float,birth:float):
	var burst:=Burst.new()
	burst.point=at
	burst.size=size
	burst.tint=tint
	burst.birth=birth
	var palette:=["77f7ff","ffc34c","fff2cf","ffb122"] if star else ["ff2050","ffb9af","fff2cf","ff567e","ffb122"]
	for i in 42:
		var v:=Vector3.FORWARD.rotated(Vector3.RIGHT,asin(rng.randf_range(-1.,1.))).rotated(Vector3.UP,rng.randf()*TAU)
		v*=size*rng.randf_range(3.,14.)
		var color:=Color(palette[rng.randi_range(0,palette.size()-1)]).srgb_to_linear()
		burst.particles.append([v,size*rng.randf_range(.038,.129),color,rng.randf_range(.56,1.25),rng.randf()*TAU,rng.randf()*4.])
	scatter.append(burst)

func _particles(burst:Burst,now:float):
	var age:=now-burst.birth
	if age<0. or age>=1.25: return
	var point:=burst.point-global_position
	if age<.52:
		lights.sprite(point,burst.size*3.6*smoothstep(0.,.52,age),burst.tint,.62*(1.-age/.52),5.,3.)
	for part in burst.particles:
		var f:float=age/part[3]
		if f>=1.: continue
		var p:Vector3=point+part[0]*age
		cards.sprite(p,part[1],part[2],.97*(1.-f),7.,1.,.36+.8*absf(sin(part[4]+f*8.43)),part[4]+f*part[5])
