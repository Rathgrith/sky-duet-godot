extends RefCounted
## One pair of spectral wings per formation. Neither wing enters the roster.
## A cyan tether catches one ordinary missile. Breaking the tether with
## gunfire or magic keeps the hit and leaves the caller briefly exposed.
## Once the tether releases, the two paths are fixed in space.
const Flight=preload("res://contacts/models.gd")
const Evasion=preload("res://air/evasion.gd")
const PHANTOM=preload("res://air/echo/phantom.gdshader")
const RING=preload("res://air/echo/crossing.gdshader")
const CHANNEL:=1.68
const CROSS:=2.86
const TAIL:=3.53
const RADIUS:=38.
const BLUE:=Color(.31,1.32,2.25)
const ROSE:=Color(2.38,.21,1.15)
const GOLD:=Color(2.21,1.2,.61)

var layer:Node3D
var wings:Array[MeshInstance3D]=[]
var seal:MeshInstance3D
var source
var stage:=""
var delay:=.0
var age:=.0
var center:=Vector3.ZERO
var axis:=Basis.IDENTITY
var sockets:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var paths:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var before:=Vector3.ZERO
var linked:=false
var touch:=false
var activated:=0
var interrupted:=0
var deflected:=0
var explained:=false

func _piece(mesh:Mesh,shader:Shader)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink:=ShaderMaterial.new()
	ink.shader=shader
	ink.render_priority=5
	m.material_override=ink
	layer.add_child(m)
	return m

func _prepare(g):
	if layer:return
	layer=Node3D.new()
	layer.name="EchoPair"
	g.fx.add_child(layer)
	for i in 2:
		var m:=_piece(Flight.HULLS.jammer,PHANTOM)
		m.material_override.set_shader_parameter("mirror",2.*i-1.)
		m.extra_cull_margin=24.
		wings.append(m)
	var mesh:=QuadMesh.new()
	mesh.size=Vector2.ONE*2.
	seal=_piece(mesh,RING)

func clear():
	if layer:layer.hide()
	linked=false
	source=null

func _ready(g,u)->bool:
	if not u or not u.alive or u.kind!="JAMMER" or u.offline or u.retreat:return false
	var v:Vector3=u.pos-g.pos
	return v.length_squared()<=3580.*3580. and v.length_squared()>=460.*460. and v.normalized().dot(g.front)>.23

func _offering(g):
	if g.detach>0. or g.return_t>0. or g.duo.recall or g.pulse>0.:return null
	if g.sigil.active or g.incoming or g.beam_time>0.:return null
	if _ready(g,g.target):return g.target
	for u in g.enemies:
		if _ready(g,u):return u
	return null

func _start(g,u):
	_prepare(g)
	age=0.
	linked=true
	touch=false
	activated+=1
	source=u
	before=g.pos
	var speed:float=g.velocity.length()
	var forward:Vector3=g.velocity.normalized() if speed>10. else g.front.normalized()
	var top:=Vector3.UP if absf(forward.y)<.998 else Vector3.FORWARD
	axis=Basis.looking_at(forward,top)
	center=g.pos+forward*maxf(178.,speed*CROSS)
	seal.transform=Transform3D(axis.scaled(Vector3.ONE*(RADIUS/.58)),center)
	layer.show()
	# Split and pass already own a stationary spell. Reserve the same
	# time slot so the two telegraphs cannot demand conflicting motions.
	g.sigil._delay=maxf(g.sigil._delay,TAIL+.68)
	g.sound.play("magic",-12.,.84)
	if not explained and g.message_time<=.0:
		g.announced("ECHO    /    机炮或魔法解开连线",1.84)
		explained=true
	for i in 2:
		sockets[i]=_socket(i,.0)
		paths[i]=sockets[i]

func _socket(i:int,t:float)->Vector3:
	var side:=2.*i-1.
	var lift:=smoothstep(.0,.62,t)
	var spread:=smoothstep(.46,CHANNEL,t)
	var local:=Vector3(side*(14.+60.*lift+97.*spread),8.*lift+side*(16.*lift+26.*spread),20.+53.*lift+42.*spread)
	return source.pos+source.body.basis*local

func _course(i:int,t:float)->Vector3:
	var side:=2.*i-1.
	var end:=center+axis.y*(side*8.)
	var run:=axis*Vector3(-side*344.,-side*86.,227.)
	if t>=CROSS:return end+run*(t-CROSS)
	var u:=clampf((t-CHANNEL)/(CROSS-CHANNEL),0.,1.)
	var start:=sockets[i]
	var bend:=start.lerp(end,.38)+axis*Vector3(side*248.,side*102.,-86.)
	return start.bezier_interpolate(bend,end-run*((CROSS-CHANNEL)/3.),end,u)

func _cue(g,i:int,x:Vector3,alpha:float,release:float):
	var side:=2.*i-1.
	if linked:
		var origin:Vector3=source.pos+source.body.basis*Vector3(side*13.,.63,16.6)
		var last:=origin
		var current:=fposmod(age*1.23+float(i)*.5,1.)
		for j in range(1,10):
			var f:=j/9.
			var p:Vector3=origin.lerp(x,f)+source.body.basis.y*(24.*sin(PI*f))
			g.fx._line(0,last,p,1.79,1.79,Color(BLUE,.58*alpha),1.38)
			last=p
		var pulse:Vector3=origin.lerp(x,current)+source.body.basis.y*(24.*sin(PI*current))
		g.fx.orb(pulse,13.,Color(BLUE,.87*alpha))
	else:
		var last:=x
		for j in range(1,7):
			var prev:=_course(i,age-.032*j)
			g.fx._line(0,prev,last,1.6,3.65,Color(ROSE,(1.-j/7.)*.61*alpha),1.49)
			last=prev
	var color:=BLUE.lerp(ROSE,release)
	for k in [-1.,1.]:
		var p:=x+wings[i].basis*Vector3(k*7.74,.38,9.88)
		g.fx.orb(p,11.,Color(color,.79*alpha))

func _draw(g):
	var quiet:bool=not g.host.hud_shake
	var phase:=smoothstep(CHANNEL-.45,CHANNEL,age)
	var a:=smoothstep(.0,.36,age)*(1.-smoothstep(CROSS+.31,TAIL,age))
	var ink:=seal.material_override as ShaderMaterial
	ink.set_shader_parameter("beat",clampf(age/CROSS,.0,1.))
	ink.set_shader_parameter("warmth",phase)
	ink.set_shader_parameter("travel",.0 if quiet else age)
	var gate:=a*smoothstep(36.,121.,center.distance_to(g.cam.position))*(1.-smoothstep(CROSS-.26,CROSS,age))
	ink.set_shader_parameter("strength",gate*.91)
	for i in 2:
		var w:=wings[i]
		var p:=paths[i]
		var side:=2.*i-1.
		var rot:Basis=source.body.basis
		var peel:=smoothstep(CHANNEL-.28,CHANNEL+.21,age)
		if peel>.0:
			var tangent:=_course(i,maxf(CHANNEL,age)+.01)-_course(i,maxf(CHANNEL,age))
			if tangent.length_squared()>.0001:
				var top:=Vector3.UP if absf(tangent.normalized().y)<.995 else Vector3.FORWARD
				rot=rot.slerp(Basis.looking_at(tangent.normalized(),top),peel)
		var lean:=side*(.17+.49*peel)*(.25 if quiet else 1.)
		rot=rot*Basis(Vector3.BACK,lean)
		w.transform=Transform3D(rot.scaled(Vector3.ONE*1.68),p)
		var alpha:=a*smoothstep(18.,61.,p.distance_to(g.cam.position))
		var paint:=w.material_override as ShaderMaterial
		paint.set_shader_parameter("age",.0 if quiet else age)
		paint.set_shader_parameter("strength",alpha)
		paint.set_shader_parameter("launch",phase)
		paint.set_shader_parameter("scatter",smoothstep(CROSS+.24,TAIL,age))
		for key in ["port","starboard","dial"]:
			paint.set_shader_parameter(key,source.body.lacquer.get_shader_parameter(key))
		_cue(g,i,p,alpha,phase)

# Test relative motion over the portion of this frame when the phantom
# crosses the marked plane. Both wings together can score only one touch.
func _contact(g,i:int,t0:float,dt:float):
	if touch or dt<=.0 or age<CROSS-.27 or t0>CROSS+.31:return
	var a:=maxf(CROSS-.27,t0)
	var b:=minf(CROSS+.31,age)
	var from:=before.lerp(g.pos,(a-t0)/dt)-_course(i,a)
	var to:=before.lerp(g.pos,(b-t0)/dt)-_course(i,b)
	var d:=to-from
	var closest:=from+d*clampf(-from.dot(d)/maxf(.0001,d.length_squared()),0.,1.)
	if closest.length_squared()>RADIUS*RADIUS:return
	touch=true
	if g.detach<=0. and g.return_t<=.0 and not g.duo.recall and g.pulse<=.0:
		g.damaged(6.,"ECHO",paths[i])

func intercept(g,u,magic:bool,missile:bool)->bool:
	if not linked or u!=source:return false
	var block:=missile and not magic
	if block:deflected+=1
	else:interrupted+=1
	Evasion.expose(g,u,true)
	if not block:
		g.duo.charge(g,9. if magic else 4.)
		g.sound.play("ok",-10.,1.34)
	else:
		g.feedback="ECHO    /    诱影消散"
		g.hit_time=.78
		g.sound.play("pulse",-10.,.79)
	for i in 2:
		var p:=paths[i]
		for k in 8:
			var theta:=TAU*k/8.
			var axis_:Vector3=u.body.basis*Vector3(cos(theta),sin(theta),.48)
			g.fx.trail(p,axis_*43.,8.,GOLD if block else BLUE,.38)
		g.fx.orb(p,32.,GOLD if block else BLUE)
	clear()
	delay=11.
	return block

func advance(g,dt:float):
	if g.mission!=0 or g.training_active():return
	var scene:String=g.air.scene
	if stage!=scene:
		clear()
		stage=scene
		delay=1.35 if stage=="pursuit" else 1.09
	if g.cut or g.down or g.phase_done or g.air.pending:
		clear()
		return
	if stage not in ["pursuit","split","pass"]:return
	if source and (not source.alive or source.retreat or source.offline or g.sigil.active):
		clear()
		delay=8.
	if not source:
		if dt<=0.:return
		delay=maxf(.0,delay-dt)
		if delay>.0:return
		var u=_offering(g)
		if not u:return
		_start(g,u)
	var old:=age
	age+=dt
	if old<CHANNEL and age>=CHANNEL:
		for i in 2:sockets[i]=_socket(i,CHANNEL)
		linked=false
		g.sound.play("pulse",-10.,1.49)
	for i in 2:
		paths[i]=_socket(i,age) if linked else _course(i,age)
		_contact(g,i,old,dt)
	before=g.pos
	if age>=TAIL:
		clear()
		delay=10.
		return
	_draw(g)
