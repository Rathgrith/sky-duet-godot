extends Node3D
## All cues are in flight space. Materials belong to these two reflections
## and to the instance of the real ace, never to the shared aircraft mesh.
const Batch=preload("res://duet/portal.gd").Batch
const Ice=preload("res://ferry/aurora/ice.gdshader")
const Veil=preload("res://ferry/aurora/veil.gdshader")
const Ray=preload("res://duet/portal_ray.gdshader")
const Light=preload("res://vfx/light.gdshader")
const COLORS=[Color(.055,1.43,.92),Color(.67,.19,1.61),Color(1.76,.82,.16)]
const WHITE=Color(.82,1.37,1.67)
var lines:Batch
var stars:Batch
var echoes:Array[MeshInstance3D]=[]
var veils:Array[MeshInstance3D]=[]
var original:=ShaderMaterial.new()
var masked:Array=[]
var saved:Array=[]
var quiet:=1.

func _piece(shader:Shader,mesh:Mesh,priority:int)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=ShaderMaterial.new()
	material.shader=shader
	material.render_priority=priority
	m.material_override=material
	add_child(m)
	return m

func _init():
	lines=Batch.new(self,Ray,1760,7)
	stars=Batch.new(self,Light,472,9)
	for b in [lines,stars]:b.data.custom_aabb=AABB(Vector3.ONE*-22000.,Vector3.ONE*44000.)
	original.shader=Ice
	original.render_priority=5
	original.set_shader_parameter("original",1.)
	original.set_shader_parameter("tint",Vector3(1.87,.72,.23))
	var sheet:=QuadMesh.new()
	sheet.size=Vector2.ONE*2.
	sheet.subdivide_width=90
	sheet.subdivide_depth=9
	for i in 2:
		var jet:=_piece(Ice,null,5)
		jet.extra_cull_margin=38.
		var c:Color=COLORS[i]
		jet.material_override.set_shader_parameter("tint",Vector3(c.r,c.g,c.b))
		echoes.append(jet)
		var veil:=_piece(Veil,sheet,3)
		veil.custom_aabb=AABB(Vector3(-1.4,-.6,-1.1),Vector3(2.8,2.6,1.4))
		veil.material_override.set_shader_parameter("flank",2.*i-1.)
		veils.append(veil)
	hide()

func prepare(craft:Node3D):
	restore()
	var shape:Mesh
	for part:MeshInstance3D in craft.find_children("*","MeshInstance3D",true,false):
		if part.name not in [&"Body",&"Silhouette"]:continue
		if not shape or part.name==&"Body":shape=part.mesh
		masked.append(part)
		saved.append(part.material_override)
		part.material_override=original
	for jet in echoes:
		jet.mesh=shape
		jet.visible=shape!=null
	show()

func restore():
	for i in masked.size():
		var m=masked[i]
		if is_instance_valid(m) and m.material_override==original:m.material_override=saved[i]
	masked.clear()
	saved.clear()

func _axis(b:Basis,angle:float)->Vector3:
	return b.x*cos(angle)+b.y*sin(angle)

func _halo(p:Vector3,b:Basis,sz:float,t:float,ink:Color,alpha:float,core:bool):
	if alpha<=.008:return
	var width:=maxf(.79,sz*.037)
	var last:=p+b.x*sz
	for i in range(1,49):
		var v:=_axis(b,i*TAU/48.)
		var point:=p+v*sz
		if core or i%4!=0:lines.line(last,point,width,ink,alpha*.79,2.07)
		last=point
	var spin:=t*(.76 if core else -.39)
	for j in 6:
		var f:=spin+j*TAU/6.
		var v:=_axis(b,f)
		var side:=_axis(b,f+PI*.5)
		var point:=p+v*sz
		var tip:=point+v*sz*(.39 if core else .29)
		# A six-petal star is solid on the original, broken on the images.
		var next:=_axis(b,f+PI/3.)
		if core:
			var elbow:=p+(v+next)*sz*.32+b.z*sz*.11
			lines.line(point,elbow,width,ink,alpha,1.7)
			lines.line(elbow,p+next*sz,width,ink,alpha,1.7)
		else:
			lines.line(point,p+next*sz,width*.86,ink,alpha*.48,1.8)
		for s in [-1.,1.]:
			var blade:Vector3=point+side*s*sz*.107
			lines.line(tip,blade,width,WHITE,alpha*.7,1.79)
			lines.line(blade,point-v*sz*.17,width*.75,ink,alpha*.85,1.62)
		stars.sprite(point,sz*.37,ink,alpha*.43*quiet,3.,1.6,.83,f)
		if core:
			lines.line(tip,point+v*sz*1.03,width*1.3,ink,alpha*.47*quiet,2.4,.04)
			stars.sprite(tip,sz*.19,WHITE,alpha*.73,1.,1.34)
	stars.sprite(p,sz*1.17,ink,.12*alpha*quiet,5.,1.)

func _ghost(g,s,i:int,a:float,t:float):
	var open:=smoothstep(.0,s.LOCK,t)
	var fire:float=s.SHOTS[i]
	var side:=2.*i-1.
	var scatter:=smoothstep(fire+.12,fire+.67,t)
	var wing:=echoes[i]
	wing.visible=wing.mesh!=null and scatter<1.
	if not wing.visible:return
	var p:Vector3=s.mirrors[i]
	var lobe:float=maxf(.0,t-s.LOCK)
	p+=s.frame*Vector3(side*9.*sin(lobe*3.),13.*sin(lobe*3.),lobe*17.)
	p+=s.frame.z*128.*scatter
	var view:=p.direction_to(g.pos)
	if view.length_squared()<.01:view=s.frame.z
	var up:=Vector3.UP if absf(view.y)<.97 else Vector3.FORWARD
	var turn:=Basis.looking_at(view,up)
	var bank:=side*(.51+.33*sin(open*PI+.8*lobe)+1.25*scatter)
	var attitude:Basis=s.source.body.basis.orthonormalized().slerp(turn,open)
	attitude=attitude.rotated(attitude.z,bank*open).rotated(attitude.x,-.29*open)
	var scale_:float=clampf(s.spread*.014,2.04,5.4)
	wing.transform=Transform3D(attitude.scaled(Vector3.ONE*scale_),p)
	var strength:=a*(1.-scatter)*smoothstep(.0,.17,open)*smoothstep(20.,68.,p.distance_to(g.cam.position))
	var paint:=wing.material_override as ShaderMaterial
	paint.set_shader_parameter("travel",t*quiet)
	paint.set_shader_parameter("dissolve",scatter)
	paint.set_shader_parameter("strength",strength)
	var ink:Color=COLORS[i]
	for sign_ in [-1.,1.]:
		var tip:Vector3=wing.transform*Vector3(sign_*6.73,.0,4.11)
		var tail:Vector3=tip+attitude.z*scale_*23.-s.frame.x*side*18.
		lines.line(tip,tail,1.56*scale_,ink,.85*strength,2.1,.06)
		stars.sprite(tip,scale_*7.,ink,.53*strength,3.,1.,1.,t)
	var start:Vector3=s.source.pos
	var last:=p
	for j in range(1,19):
		var x:=j/18.
		var point:Vector3=p.lerp(start,x)+s.frame.y*(sin(PI*x)*s.spread*(.15+.056*sin(t*4.+i)))
		lines.line(last,point,1.12,ink,.54*strength,1.96)
		if j%3==0:stars.sprite(point,4.1,WHITE,.56*strength,1.,1.21)
		last=point
	var size:float=clampf(s.spread*.228,35.,112.)
	_halo(p,s.frame,size*(.74+.26*open+scatter),t*side,ink,strength,false)
	stars.sprite(p,size*1.56,ink,.074*strength*quiet,0.,1.)

func _trace(w,c:Color,alpha:float,clock:float,camera:Vector3):
	# Separated notches show the committed impact line. Nothing here chases
	# the player's current position after the three paths have been set.
	var side:Vector3=w.side*w.half
	var center:Vector3=w.target
	var leg:=smoothstep(48.,236.,camera.distance_to(center))
	for j in 16:
		var k:=j/8.-1.
		lines.line(center+side*k,center+side*(k+.071),1.92,c,leg*alpha*.74,2.47)
	for j in [-1.,1.]:
		var tip:Vector3=center+side*j
		var origin:Vector3=w.emission
		var travel:=fposmod(clock*1.1,.86)
		var marker:=origin.lerp(tip,travel)
		lines.line(origin,tip,.64,c,alpha*.41,2.5)
		stars.sprite(marker,12.,c,alpha*.72,3.,2.,.61,-clock)
		stars.sprite(tip,28.,c,alpha*.34,5.,2.)

func _front(w,c:Color,t:float):
	var seconds:float=t-w.launch
	if seconds<.0 or seconds>w.FLIGHT+w.TAIL:return
	var hot:=smoothstep(.0,.16,seconds)*(1.-smoothstep(w.FLIGHT+w.PASS,w.FLIGHT+w.TAIL,seconds))
	var size:float=w.width(t)
	var p:Vector3=w.center(t)
	var side:Vector3=w.side*size
	var r:float=w.radius
	# A moving light blade with striations suspended in its wake. No wall
	# of bloom between the camera and the player at the instant it crosses.
	lines.line(p-side,p+side,r,c,hot*.47*quiet,2.58)
	lines.line(p-side,p+side,r*.29,c,hot*.9,3.02)
	lines.line(p-side,p+side,r*.087,WHITE,hot*.86,2.91)
	for j in 28:
		var x:float=j/13.5-1.
		var tail:=maxf(w.launch,t-.14-.05*sin(j*2.14+t*6.))
		var q:=p+side*x
		var back:Vector3=w.center(tail)+w.side*(w.width(tail)*x)
		var alpha:=hot*(.86-.38*absf(x))
		lines.line(q,back,r*.36,c,.36*alpha*quiet,1.76,.14)
		lines.line(q,back,r*.094,c,.66*alpha,2.51,.12)
		if j%3==0:stars.sprite(q,39.,c,.39*hot*quiet,3.,1.1,.54,t+j)
	for sign_ in [-1.,1.]:
		var tip:Vector3=p+side*sign_
		stars.sprite(tip,80.,c,.62*hot*quiet,3.,2.,.67,-t)
		stars.sprite(tip,28.,WHITE,hot,0.,1.3)
	if seconds<.37:
		stars.sprite(w.emission,185.,c,quiet*(1.-smoothstep(.01,.37,seconds)),3.,3.,.41,t*.48)

func render(g,s):
	quiet=.51 if s.calm else 1.
	var t:float=s.age
	var fade:=smoothstep(.0,.31,t)*(1.-smoothstep(3.01,3.76,t))
	var split:=smoothstep(.0,s.LOCK,t)
	if t<1.76:
		original.set_shader_parameter("travel",t*quiet)
		original.set_shader_parameter("strength",.98-.67*smoothstep(.0,.45,t)*(1.-smoothstep(1.02,1.76,t)))
	else:restore()
	for i in 2:
		var cloth:=veils[i]
		cloth.visible=fade>.001
		var span:float=s.spread*(.22+.78*split)
		cloth.transform=Transform3D(s.frame.scaled_local(Vector3(span*2.13,span*1.49,span)),s.center-s.frame.z*41.)
		cloth.material_override.set_shader_parameter("travel",t*quiet)
		cloth.material_override.set_shader_parameter("strength",fade*.96*quiet)
		cloth.material_override.set_shader_parameter("pulse",smoothstep(s.SHOTS[i]-.38,s.SHOTS[i],t))
		_ghost(g,s,i,fade,t)
	var p:Vector3=s.source.pos
	var size:float=clampf(p.distance_to(g.cam.position)*.056,26.,121.)
	_halo(p,s.frame,size,t*quiet,COLORS[2],fade,true)
	for i in s.waves.size():
		var w=s.waves[i]
		var c:Color=COLORS[i]
		var preview:float=smoothstep(s.LOCK,s.LOCK+.23,t)*(1.-smoothstep(w.launch,w.launch+.18,t))
		if preview>.0:_trace(w,c,preview*quiet,t,g.cam.position)
		_front(w,c,t)
	lines.publish()
	stars.publish()

func shatter(s,f:float):
	for m in echoes:m.hide()
	for cloth in veils:cloth.hide()
	for i in 3:
		var p:Vector3=s.mirrors[i]
		var ink:Color=COLORS[i]
		var strength:=1.-smoothstep(.0,.92,f)
		var span:float=clampf(s.spread*.81,84.,333.)
		stars.sprite(p,span*1.42,ink,strength*.74*quiet,3.,3.,.67,f)
		stars.sprite(p,span*(.18+f),ink,strength*.47,5.,1.)
		for j in 27:
			var d:=_axis(s.frame,j*2.4+f*.5)
			var tip:Vector3=p+d*span*(.12+f*(.35+.175*(j%6)))+s.frame.z*(33.*f*sin(j))
			lines.line(tip-d*(18.+f*21.),tip,.3,ink,strength,1.82,3.26)
			stars.sprite(tip,14.,WHITE,strength*.82,3.,1.,.4,j)
	lines.publish()
	stars.publish()
