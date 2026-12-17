extends Node3D
## A dark limb, twelve solar loops and three independent strips of flame.
## One set of polar coordinates drives both the strips and the visible gaps.
const Batch=preload("res://duet/portal.gd").Batch
const Ray=preload("res://duet/portal_ray.gdshader")
const Light=preload("res://vfx/light.gdshader")
const Eclipse=preload("res://solstice/raptor/eclipse.gdshader")
const Fire=preload("res://solstice/raptor/fire.gdshader")
const GOLD:=Color(1.84,.64,.052)
const RUST:=Color(1.42,.083,.017)
const PEARL:=Color(1.91,1.58,.87)
const PASS:=Color(.011,1.25,.412)
var rays:Batch
var sparks:Batch
var orb:MeshInstance3D
var curtains:Array[MeshInstance3D]=[]
var quiet:=1.

func _piece(mesh:Mesh,shader:Shader,order:int)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a:=ShaderMaterial.new()
	a.shader=shader
	a.render_priority=order
	m.material_override=a
	add_child(m)
	return m

func _init():
	name="Sunfall"
	var bound:=AABB(Vector3.ONE*-46000.,Vector3.ONE*92000.)
	rays=Batch.new(self,Ray,960,8)
	sparks=Batch.new(self,Light,320,9)
	for b in [rays,sparks]:b.data.custom_aabb=bound
	var plane:=QuadMesh.new()
	plane.size=Vector2.ONE*2.
	orb=_piece(plane,Eclipse,3)
	var fan:=QuadMesh.new()
	fan.subdivide_width=76
	fan.subdivide_depth=4
	for j in 6:
		var m:=_piece(fan,Fire,4 if j%2 else 5)
		m.custom_aabb=bound
		m.material_override.set_shader_parameter("trail",bool(j%2))
		curtains.append(m)
	hide()

func _disk(s):
	var t:float=s.age*quiet
	var flare:float=smoothstep(s.FIRE-.19,s.FIRE+.03,s.age)*(1.-smoothstep(s.FIRE+.04,s.FIRE+.39,s.age))
	var fade:float=smoothstep(.0,.53,s.age)*(1.-smoothstep(s.FIRE+.1,s.FIRE+.87,s.age))
	orb.visible=fade>.002
	if not orb.visible:return
	var center:Vector3=s.origin-s.frame.z*14.
	var r:float=s.span*(.14+.86*smoothstep(.0,1.12,s.age))*(1.+flare*.27)
	orb.transform=Transform3D(s.frame.scaled_local(Vector3.ONE*r),center)
	orb.material_override.set_shader_parameter("moment",t)
	orb.material_override.set_shader_parameter("energy",flare)
	orb.material_override.set_shader_parameter("opacity",fade)
	orb.material_override.set_shader_parameter("quiet",quiet)
	var amount:=fade*quiet
	for i in 12:
		var a:=TAU*i/12.+t*.18
		var arc:=.44
		var tip:=Vector3.ZERO
		for j in 12:
			var f:=j/11.
			var axis:=a+arc*f
			var v:Vector3=s.frame.x*cos(axis)+s.frame.y*sin(axis)
			var bulge:=sin(f*PI)
			var height:=bulge*(.29+.078*sin(i*1.9+t*3.)+.065*cos(i*7.+t*2.))
			var p:Vector3=center+(v*(.45+height)+s.frame.z*bulge*(.17+.12*cos(i+t*2.-f*4.)))*r
			if j>0:rays.line(tip,p,r*.009,GOLD if i%2 else RUST,amount*.62,2.07)
			if j==5:
				sparks.sprite(p,r*.15,PEARL,amount*.65,3.,1.44,.6,axis)
				rays.line(p,p+v*.127*r,r*.012,PEARL,fade*.71,2.42,.01)
			tip=p
	for i in 56:
		var a:=i*2.4-t*.23
		var radial:Vector3=s.frame.x*cos(a)+s.frame.y*sin(a)
		var f:=fposmod(i*.73+t*(.4+.067*(i%4)),1.)
		var pos:Vector3=center+(radial*(.49+f*.62)+s.frame.z*f*.17)*r
		rays.line(pos,pos+radial*(.026+.014*(i%6))*r,r*.0036,GOLD,amount*(1.-f),2.37,.015)
	if flare>.0:sparks.sprite(center,r*2.18,GOLD,amount*.63*flare,0.,1.,.067)

func _forecast(s):
	var fade:float=smoothstep(s.LOCK,s.LOCK+.18,s.age)*(1.-smoothstep(s.FIRE,s.FIRE+.24,s.age))
	if fade<=.0:return
	var path:float=s.distance_out
	for interval in s.arcs:
		var a:float=interval.x
		for j in 23:
			var b:float=lerpf(interval.x,interval.y,(j+1.)/23.)
			if j%3!=2:
				rays.line(s.point(path*.79,a),s.point(path*.79,b),.86,GOLD,.54*fade,1.91)
				rays.line(s.point(path*.48,a),s.point(path*.48,b),.94,RUST,.64*fade,1.92)
			a=b
		for angle in [interval.x,interval.y]:
			var start:Vector3=s.point(path*.076,angle)
			var end:Vector3=s.point(path*.8,angle)
			rays.line(start,end,1.17,RUST,.57*fade,2.54)
			var drift:=fposmod(s.age*1.08,1.)
			sparks.sprite(start.lerp(end,drift),19.,GOLD,fade*.82,3.,1.31,.74,s.age)
	# Golden fire remains at the committed height. The jade chevrons are
	# physically above or below it, pointing away from the danger plane.
	var up:Vector3=s.frame.y*s.escape
	for i in 3:
		var base:Vector3=s.point(path*.53,.0)+up*(39.+12.*i+fposmod(s.age*45.,13.))
		for side in [-1.,1.]:
			rays.line(base+s.frame.x*side*11.,base+up*6.,1.95,PASS,fade*.91,2.22)

func _gates(s):
	var fade:float=smoothstep(s.LOCK,s.LOCK+.23,s.age)*(1.-smoothstep(s.ARRIVE-.05,s.ARRIVE+.28,s.age))
	if fade<=.01:return
	for side in [-1.,1.]:
		var a:float=side*s.gap
		# Keep a vertical opening readable even on a head-on approach.
		var exit:float=maxf(s.distance_out*.74,s.radius)
		for sign_ in [-1.,1.]:
			var offset:float=s.opening*sign_
			var lip:Vector3=s.point(exit,a+offset*.91)
			var light:float=smoothstep(44.,174.,lip.distance_to(s.eye))*fade
			var inner:Vector3=s.point(exit,a+offset*.38)
			for up in [-1.,1.]:
				var v:Vector3=s.frame.y*up
				rays.line(lip+v*11.,lip+v*35.,1.58,PASS,light*.9,2.12)
				rays.line(lip+v*35.,inner+v*41.,1.58,PASS,light*.9,2.12)
		for j in 4:
			var r:float=s.distance_out*(.32+.127*j)
			if r<s.radius:continue
			for sign_ in [-1.,1.]:
				var edge:float=a+sign_*s.opening*.84
				var p:Vector3=s.point(r,edge)
				rays.line(p,s.point(r-13.,a+sign_*s.opening*.55),1.45,PASS,fade*.84,2.61)
				rays.line(p,s.point(r+13.,a+sign_*s.opening*.55),1.45,PASS,fade*.84,2.61)

func _wave(s):
	var fade:float=smoothstep(s.FIRE,s.FIRE+.14,s.age)*(1.-smoothstep(s.ARRIVE+.15,s.END,s.age))
	for m in curtains:m.visible=fade>.0
	if fade<=.0:return
	var t:float=s.age*quiet
	for i in 3:
		var arc:Vector2=s.arcs[i]
		for j in 2:
			var m:=curtains[i*2+j]
			m.transform=Transform3D(s.frame,s.origin)
			var mat:=m.material_override as ShaderMaterial
			mat.set_shader_parameter("arc",arc)
			mat.set_shader_parameter("distance_out",s.radius)
			mat.set_shader_parameter("moment",t)
			mat.set_shader_parameter("opacity",fade*(quiet if j else .96))
			mat.set_shader_parameter("extent",s.HEIGHT*1.94)
		var last:Vector3=s.point(s.radius,arc.x)
		var count:=18 if i==1 else 49
		for j in range(1,count+1):
			var a:=lerpf(arc.x,arc.y,float(j)/count)
			var p:Vector3=s.point(s.radius,a)
			var visible:float=smoothstep(20.,97.,p.distance_to(s.eye))
			rays.line(last,p,3.4,GOLD,fade*.51*visible,1.54)
			if j%2==1:
				var up:Vector3=s.frame.y*(8.+25.*sin(j*8.29+t*5.))
				var back:Vector3=s.point(maxf(.0,s.radius-142.-sin(t*6.+j)*74.),a)+up
				rays.line(p,back,3.8,RUST,fade*.45*quiet*visible,1.92,.16)
				if j%6==1:sparks.sprite(p+up,17.,GOLD,fade*.39*quiet*visible,3.,1.6,.68,t*.62)
			last=p

func render(g,s):
	show()
	quiet=.61 if not g.host.hud_shake else 1.
	_disk(s)
	_forecast(s)
	_gates(s)
	_wave(s)
	rays.publish()
	sparks.publish()

func shatter(s,f:float):
	orb.hide()
	for m in curtains:m.hide()
	var fade:=1.-smoothstep(.0,.94,f)
	for i in 54:
		var a:=2.4*i+f*.31
		var v:Vector3=s.frame.x*cos(a)+s.frame.y*sin(a)
		var d:Vector3=v+s.frame.z*sin(i*15.1)*.54
		var p:Vector3=s.origin+d*s.span*(.42+f*(.43+.11*(i%7)))
		rays.line(p-d*.15*s.span,p,1.6,PASS if i%2 else PEARL,fade,2.44,.078)
		sparks.sprite(p,16.,PEARL,fade*quiet,3.,1.32,.5,a)
	sparks.sprite(s.origin,s.span*(.61+f*.29),PASS,fade*.57,5.,1.34)
	rays.publish()
	sparks.publish()
