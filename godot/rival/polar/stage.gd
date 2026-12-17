extends Node3D
## Elapsed and incoming geometry are shared with swept crossing tests.
const Batch=preload("res://duet/portal.gd").Batch
const Glow=preload("res://vfx/light.gdshader")
const Ray=preload("res://duet/portal_ray.gdshader")
const Surface=preload("res://rival/polar/caustic.gdshader")
const Jade=Color(.031,1.29,.24)
const Ice=Color(.17,.68,1.54)
const Pearl=Color(.81,1.38,1.64)
const Fire=Color(1.87,.11,.025)
const Ember=Color(1.79,.79,.14)
var rays:Batch
var stars:Batch
var skins:Array[MeshInstance3D]=[]

func _init():
	name="RareCast"
	var panel:=QuadMesh.new()
	panel.size=Vector2.ONE*2.
	panel.subdivide_width=65
	panel.subdivide_depth=1
	for i in 2:
		var part:=MeshInstance3D.new()
		add_child(part)
		part.mesh=panel
		part.custom_aabb=AABB(Vector3(-1.,-1.,-8.),Vector3(2.,2.,16.))
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tint:=ShaderMaterial.new()
		tint.shader=Surface
		tint.render_priority=4
		tint.set_shader_parameter("face",i*2.-1.)
		part.material_override=tint
		skins.append(part)
	rays=Batch.new(self,Ray,600,7)
	stars=Batch.new(self,Glow,175,9)
	for b in [rays,stars]:
		b.data.custom_aabb=AABB(Vector3.ONE*-24400.,Vector3.ONE*48800.)
	hide()

func _sheet(n:int,b:Basis,at:Vector3,extent:Vector3,t:float,alpha:float,progress:float,sun:bool):
	var part:=skins[n]
	part.visible=alpha>.004
	if part.visible:
		part.transform=Transform3D(b.scaled_local(extent),at)
		part.material_override.set_shader_parameter("clock",t)
		part.material_override.set_shader_parameter("gain",alpha)
		part.material_override.set_shader_parameter("amount",progress)
		part.material_override.set_shader_parameter("solar",sun)

func _arc(p:Vector3,b:Basis,r:float,t:float,span:float,w:float,ink:Color,alpha:float,n:int):
	var previous:=p+r*(b.x*cos(t)+b.y*sin(t))
	for i in range(1,n+1):
		var angle:=t+span*i/n
		var next:=p+r*(b.x*cos(angle)+b.y*sin(angle))
		rays.line(previous,next,w,ink,alpha,1.61)
		previous=next

func _fade(s)->float:
	return smoothstep(.0,.26,s.elapsed) if s.live else smoothstep(.03,.79,s.recovery)

func ice(g,s):
	var p:Vector3=s.seam
	var b:Basis=s.frame
	var t:float=s.elapsed
	var gap:float=s.width
	var a:=_fade(s)
	var scatter:float=.0 if s.live else 1.-s.recovery/1.04
	var camera:=smoothstep(27.,145.,absf(b.z.dot(p-g.pos)))
	var shine:=a*camera
	var flicker:float=.86+.14*sin(t*11.) if g.host.hud_shake else .81
	for i in 2:
		var sign_:=2.*i-1.
		var margin:=gap+318.*scatter
		var width:float=(s.SPAN-margin)*.5
		var joint:Vector3=p+b.x*(margin+width)*sign_
		_sheet(i,b,joint,Vector3(width,s.RISE,6.),t,shine,.0,false)
		var spine:=p+b.x*margin*sign_
		var top:Vector3=spine+b.y*s.RISE*.74
		var low:Vector3=spine-b.y*s.RISE*.74
		rays.line(top,low,9.,Jade,shine,1.83)
		rays.line(top,low,1.98,Pearl,shine,.92)
		for k in 3:
			var head:Vector3=spine-b.x*sign_*(18.+fmod(25.*t,28.))+b.y*(k-1.)*69.
			for direction in [-1.,1.]:
				rays.line(head,head+b.x*sign_*23.+b.y*direction*17.,6.2,Jade,shine*flicker,1.44)
		var prev:=spine
		for j in range(1,29):
			var x:=j/28.
			var q:=spine+b.x*sign_*(width*2.*x)+b.y*29.*sin(t*2.+x*6.)+b.z*29.*cos(t*1.6+x*6.)
			rays.line(prev,q,7.,Ice,shine,.82)
			if j%4==0:
				stars.sprite(q,36.,Ice,.51*shine,3.,1.7)
			prev=q
		for j in 24:
			var phase:=j*4.471+sign_*t
			var center:=spine+b.y*110.*sin(phase)+b.z*(scatter*218.+9.*cos(phase*6.))
			center+=b.x*sign_*width*(.93+.91*cos(phase*1.21))
			rays.line(center,center+b.z*16.+b.y*19.*sin(phase*2.),2.65,Pearl,shine*.81,1.37,.22)
	_arc(p,b,gap*.92,.0,TAU,4.6,Jade,shine*.95,52)
	if s.live:
		_arc(p,b,gap*.79,PI*.5,-TAU*(1.-minf(1.,s.elapsed/s.deadline)),3.6,Pearl,shine,50)
		stars.sprite(p,gap*.72,Jade,.31*shine,5.,1.27)
	else:
		var tone:=Jade if s.broken else Ice
		_arc(p,b,gap+scatter*165.,.0,TAU,8.,tone,a*.89,52)
	rays.publish()
	stars.publish()

func sun(g,s,u):
	var p:Vector3=s.center
	var b:Basis=s.frame
	var t:float=s.elapsed
	var fraction:=clampf(t/s.deadline,.0,1.)
	var fade:=_fade(s)
	var fall:float=.0 if s.live else 1.-s.recovery/1.04
	var r:float=s.radius
	var color:=Jade if s.broken else Ember
	var corona:=151.*(1.-.65*fall)
	var core:Vector3=s.sun+b.y*fall*103.
	var fire:=fade*smoothstep(80.,280.,core.distance_to(g.pos))
	skins[1].hide()
	_sheet(0,b,core,Vector3(corona,corona,1.),t,fire,fraction,true)
	var outer:=.636*corona
	_arc(core,b,outer,TAU*t*.26,TAU,2.,color,fire*.63,48)
	_arc(core,b,outer*1.13,PI*.5,-TAU*(1.-fraction),5.25,Pearl,fire,54)
	for i in 16:
		var angle:=i*TAU/16.+t*.46
		var outward:=b.x*cos(angle)+b.y*sin(angle)
		var tangent:=b.y*cos(angle)-b.x*sin(angle)
		var tip:=core+outward*outer*(1.15+.29*(i%2)+.09*sin(i+t*5.))+b.z*(25.*sin(2.*angle)+fall*211.)
		var base:=core+outward*outer
		for sign_ in [-1.,1.]:
			rays.line(base+tangent*sign_*7.,tip,2.7,color,fire,1.54,.65)
		stars.sprite(tip,22.,color,.53*fire,3.,1.)
	var warm:=1.-smoothstep(.0,.28,fall)
	# Three depth cues outline the marked orbit even for an oblique approach.
	var zone:=p+b.z*(.0 if not s.live else 30.*(1.-fraction))
	var danger:=Jade if s.broken else Fire
	var alpha:=fade*smoothstep(22.,164.,zone.distance_to(g.pos))
	_arc(zone,b,r,.0,TAU,4.8,danger,alpha*.76,72)
	_arc(zone,b,r*(1.18-.18*fraction),PI*.5,-TAU*(1.-fraction),3.,color,alpha,64)
	for j in 12:
		var theta:=j*TAU/12.+.28*t
		var rim:=b.x*cos(theta)+b.y*sin(theta)
		var point:=zone+rim*r
		var star:=core+rim*outer
		stars.sprite(point,34.,danger,.56*alpha,3.,1.3)
		var tangent:=b.y*cos(theta)-b.x*sin(theta)
		var tip:=point-rim*(13.+4.*sin(t*3.+theta))
		rays.line(point+tangent*7.,tip,2.4,color,alpha,1.6)
		rays.line(point-tangent*7.,tip,2.4,color,alpha,1.6)
		rays.line(star,point,1.69,danger,.53*alpha*warm,1.52)
		if not s.live:
			var end:Vector3=u.pos if s.broken else zone+rim*r*.84
			var l:=star.lerp(end,clampf(fall*1.85,.0,1.))
			rays.line(l,star.lerp(end,clampf(fall*1.85-.45,.0,1.)),4.,danger,fire,1.62)
	rays.publish()
	stars.publish()
