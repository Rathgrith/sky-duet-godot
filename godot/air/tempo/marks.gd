extends RefCounted
## The same three quads serve the two introduction shots and every cast.
const GLYPH=preload("res://air/tempo/wind.gdshader")
const AMBER:=Color(2.1,.74,.075)
const ICE:=Color(.11,1.3,2.24)
const VIOLET:=Color(1.37,.28,2.14)
const RED:=Color(2.25,.095,.16)
var pieces:Array[MeshInstance3D]=[]

func clear():
	for node in pieces:node.hide()

func prepare(g):
	if pieces:return
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.
	for i in 3:
		var node:=MeshInstance3D.new()
		node.mesh=quad
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ink:=ShaderMaterial.new()
		ink.shader=GLYPH
		ink.render_priority=4
		node.material_override=ink
		g.fx.add_child(node)
		pieces.append(node)
		node.hide()

func draw(i:int,p:Vector3,b:Basis,rx:float,ry:float,clock:float,progress:float,strength:float,blade:=0.):
	var node:=pieces[i]
	node.visible=strength>.01
	if not node.visible:return
	node.transform=Transform3D(Basis(b.x*rx,b.y*ry,b.z),p)
	var ink:ShaderMaterial=node.material_override
	ink.set_shader_parameter("clock",clock)
	ink.set_shader_parameter("progress",progress)
	ink.set_shader_parameter("strength",strength)
	ink.set_shader_parameter("blade",blade)

func preview(g,paired:bool,eye:=false):
	prepare(g)
	pieces[0].material_override.shader=EYE if eye else GLYPH
	if eye:return
	var u=g.target
	var b:Basis=u.body.basis.orthonormalized()
	if paired:
		# The introductory camera orbits this aircraft in world space.
		# Keep the two moons clear of the fuselage even on a side view.
		var plane:=Basis.looking_at(Vector3(-.68,-.22,-.74),Vector3.UP)
		for i in 2:
			var sign_:float=1.-2.*i
			draw(i,u.pos+plane*Vector3(-sign_*14.4,1.,-4.),plane.rotated(plane.z,-.38*sign_),3.9,6.1,.0,.12,.91,sign_)
	else:
		draw(0,u.pos+b*Vector3(.0,1.,6.2),b,9.,9.,.0,.15,.7)

func thread(g,u,p:Vector3,tint:Color,age:float):
	var start:Vector3=u.pos
	var d:float=start.distance_to(p)
	if d<16.:return
	var mid:=start.lerp(p,fmod(.91*age,1.))
	g.fx._line(0,start,p,1.7,.61,Color(tint,.38),1.32)
	g.fx.orb(mid,13.,Color(tint,.89))
	g.fx.orb(start,19.,Color(tint,.73))

func wake(g,r):
	for i in r.trail.size():
		var mark:Dictionary=r.trail[i]
		var t:float=r.age-mark.at
		var k:=clampf(t/mark.fuse,.0,1.)
		var burst:=smoothstep(mark.fuse,mark.fuse+.46,t)
		var radius:float=mark.r*(1.+.43*burst)
		var intensity:float=smoothstep(.0,.27,t)*(1.-burst)
		draw(i,mark.p,mark.b,radius/.81,radius/.81,r.age+i,k,intensity*.93*smoothstep(6.,63.,mark.p.distance_to(g.cam.position)))
		if intensity<=.01:continue
		var ink:=AMBER.lerp(RED,k*k)
		if i==r.trail.size()-1 and k<1.:
			thread(g,r.pilots[0],mark.p+mark.b.y*radius,ink,r.age)
		# Orbits tilted into the flight path convey the pulse's depth.
		for j in 3:
			var a:float=r.age*2.15+j*TAU/3.+i
			var v:Vector3=(mark.b.x*cos(a)+mark.b.y*sin(a))
			var prev:Vector3=mark.p+v*radius
			g.fx.orb(prev,11.,Color(ink,intensity))
			for h in range(1,9):
				var s:=h/8.
				var w:Vector3=mark.b.x*cos(a-s*.76)+mark.b.y*sin(a-s*.76)
				var point:Vector3=mark.p+radius*(w*cos(s*1.32)+mark.b.z*sin(s*1.32))
				g.fx._line(0,prev,point,4.-2.9*s,3.45-3.4*s,Color(ink,(1.-s)*.76*intensity),1.74)
				prev=point

func vice(g,r):
	var k:=clampf(r.age/r.crossing,.0,1.)
	var strength:float=smoothstep(.0,.4,r.age)*(1.-smoothstep(r.crossing+.57,r.crossing+.99,r.age))
	var b:Basis=r.axis
	for i in 2:
		var side:float=1.-2.*i
		var wing:Vector3=r.blade_at(i,r.age)
		var ink:Color=(ICE if i==0 else VIOLET).lerp(RED,smoothstep(.6,1.,k))
		var yaw:=b.rotated(b.y,side*.37)
		draw(i,wing-yaw.x*side*16.,yaw,77.,111.,r.age,k,strength*smoothstep(23.,87.,wing.distance_to(g.cam.position)),side)
		if r.age<r.crossing-1.32:
			thread(g,r.pilots[i],wing,ink,r.age)
			for j in 6:
				# Paired chevrons telegraph the closure direction.
				var point:Vector3=wing.lerp(r.center,(j+fmod(1.36*r.age,1.))/6.)
				for sign_ in [-1.,1.]:
					g.fx._line(0,point-b.x*(side*11.)+b.y*sign_*9.,point,1.36,2.7,Color(ink,.81*strength),1.7)
		for j in [-1.,1.]:
			var tip:Vector3=wing+yaw*Vector3(-38.*side,85.*j,0.)
			g.fx.orb(tip,14.,Color(ink,strength))
			g.fx._line(0,tip,tip-b.x*side*118.,3.,.1,Color(ink,.79*strength),1.6)
		g.fx.orb(wing,24.,Color(ink,.83*strength))
		if r.age<r.crossing:
			# Open space above and below remains clear.
			var exit:Vector3=r.center+b.y*side*114.
			for sign_ in [-1.,1.]:
				g.fx._line(0,exit+b.x*sign_*17.,exit+b.y*side*15.,2.,3.5,Color(ICE,.92*strength),1.75)

const EYE=preload("res://air/heraldry/eye.gdshader")

func gaze(g,r):
	var active:bool=r.age<r.focus
	var left:float=r.crossing-r.age
	var p:Vector3=r.center
	var k:float=r.aperture() if active else clampf(left/r.REPLY,.0,1.)
	var tint:=Color(.16,1.68,.84) if active else RED
	var strength:float=smoothstep(.0,.38,r.age)*(1.-smoothstep(.0,.42,-left))
	var radius:=92. if active else 188.
	var fade:=smoothstep(16.,116.,p.distance_to(g.cam.position))
	draw(0,p,r.axis,radius,radius,r.age,k,strength*fade,.0 if active else 1.)
	if active:
		var start:Vector3=r.pilots[0].pos
		for side in [-1.,1.]:
			var edge:Vector3=p+r.axis.x*(side*radius)
			g.fx._line(0,start,edge,1.4,.65,Color(tint,.35*strength),1.2)
			g.fx.orb(edge,8.,Color(tint,.74*strength))
	else:
		var from:Vector3=r.release_point
		var lead:=from.lerp(p,1.-k)
		var tail:=from.lerp(p,1.-minf(1.,k+.19))
		g.fx._line(0,tail,lead,2.,10.,Color(tint,.78*strength),1.7)
		g.fx.orb(lead,32.,Color(tint,strength))
		for j in 8:
			var a:float=TAU*j/8.+r.age*2.85
			var ray:Vector3=r.axis.x*cos(a)+r.axis.y*sin(a)
			g.fx._line(0,p+ray*(81.+k*150.),p+ray*(81.+k*119.),1.5,5.,Color(tint,.8*strength),1.7)
