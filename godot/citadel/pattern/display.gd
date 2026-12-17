extends Node3D
## One sheet and three batches, all anchored to the moving front. The
## trailing lights and braided ornaments never change its hit contours.
const Batch=preload("res://duet/portal.gd").Batch
const Sheet=preload("res://citadel/pattern/veil.gdshader")
const Plasma=preload("res://citadel/pattern/sweep.gdshader")
const Bead=preload("res://citadel/pattern/bead.gdshader")
const Glow=preload("res://vfx/light.gdshader")
const Ray=preload("res://duet/portal_ray.gdshader")
var ink:=ShaderMaterial.new()
var hot:=ShaderMaterial.new()
var paper:=MeshInstance3D.new()
var arcs:=MeshInstance3D.new()
var lines:Batch
var cards:Batch
var lights:Batch
var pink:=Color("ff165f").srgb_to_linear()
var gold:=Color("ff8624").srgb_to_linear()
var purple:=Color("893aff").srgb_to_linear()
var mint:=Color("36ffec").srgb_to_linear()
var violet:=Color("782eff").srgb_to_linear()
var blue:=Color("286dff").srgb_to_linear()
var ice:=Color("97faff").srgb_to_linear()
var white:=Color("e8faff").srgb_to_linear()

func _init():
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(2.,2.)
	paper.mesh=mesh
	ink.shader=Sheet
	paper.material_override=ink
	arcs.mesh=_ribbons()
	hot.shader=Plasma
	arcs.material_override=hot
	arcs.custom_aabb=AABB(Vector3(-900,-640,-2),Vector3(1800,1280,4))
	for node in [paper,arcs]:
		node.material_override.render_priority=4
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
	lines=Batch.new(self,Ray,1024,7)
	cards=Batch.new(self,Bead,192,8)
	lights=Batch.new(self,Glow,224,9)
	for batch in [lines,cards,lights]:
		batch.data.custom_aabb=AABB(Vector3.ONE*-10000.,Vector3.ONE*20000.)

func _ribbons()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(-1,2):
		var a:=4*(j+1)
		for pt in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			st.add_vertex(Vector3(pt.x,pt.y,j))
		for k in [0,1,2,0,2,3]: st.add_index(a+k)
	return st.commit()

func draw_spell(g,p:Dictionary):
	global_position=p.center
	var basis_:=Basis(p.side,Vector3.UP,-p.normal)
	var gap:float=(p.center-g.pos).dot(p.normal)
	arcs.hide()
	paper.hide()
	if p.kind=="arc": _sweep(g,p,gap,basis_)
	else: _sheet(g,p,gap,basis_)
	lines.publish()
	cards.publish()
	lights.publish()

func _sheet(g,p:Dictionary,gap:float,frame:Basis):
	var span:=maxf(p.radius+absf(p.shift)+60.,p.height+50.)
	var alpha:=smoothstep(0.,.37,p.age)
	paper.visible=true
	paper.basis=frame.scaled(Vector3.ONE*span)
	ink.set_shader_parameter("kind",0. if p.kind=="cross" else 1. if p.kind=="halo" else 2.)
	ink.set_shader_parameter("radius",p.radius)
	ink.set_shader_parameter("halfBand",p.width)
	ink.set_shader_parameter("height",p.height)
	ink.set_shader_parameter("shift",p.shift)
	ink.set_shader_parameter("hand",p.hand)
	ink.set_shader_parameter("age",p.age)
	ink.set_shader_parameter("span",span)
	ink.set_shader_parameter("opacity",alpha)
	ink.set_shader_parameter("release",smoothstep(p.windup-.17,p.windup+.2,p.age))
	var a:=alpha*smoothstep(30.,180.,gap)
	if a<.01: return
	match p.kind:
		"cross": _cross(g,p,a)
		"halo": _halo(g,p,a)
		"tide": _tide(g,p,a)

static func _point(p:Dictionary,x:float,y:float,z:float)->Vector3:
	return p.side*x+p.normal*z+Vector3.UP*y

func _bead(p:Dictionary,x:float,y:float,z:float,c:Color,size:float,spin:float,a:float,style:float):
	var point:=_point(p,x,y,z)
	cards.sprite(point,size,c,a,style,1.6,1.4 if style==6. else 1.,spin)
	lights.sprite(point,size*2.65,c,.32*a,0.,2.8)
	lines.line(point,point+p.normal*(24.+size*3.),size*.61,c,.55*a,2.7,.08)

func _cable(g,p:Dictionary,x:float,y:float,z:float,c:Color,a:float):
	var tip:=_point(p,x,y,z)
	lights.sprite(tip,69.,c,.85*a,3.,5.,1.,p.age*.76,1.5)
	lights.sprite(tip,46.,c,.7*a,5.,4.)
	var u:=clampf(p.age/p.windup,0.,1.)
	if u>=1.: return
	var source:Vector3=g.boss.body.basis*Vector3(0,35,215)+g.boss.pos-p.center
	var energy:=(1.-smoothstep(.81,1.,u))*a
	lines.line(source,tip,1.9,c,energy*.46,1.8,.91)
	lights.sprite(source.lerp(tip,fposmod(u*2.3,1.)),36.,c,energy*.62,3.,3.)

func _cross(g,p:Dictionary,a:float):
	var s:=sqrt(.5)
	for dx:float in [-1.,1.]:
		for dy:float in [-1.,1.]:
			var hue:=pink if dx==dy else purple
			_cable(g,p,dx*s*p.radius,dy*s*p.radius,1.,hue,a)
			for i in 21:
				var along:=fposmod(i/21.+p.age*.138,1.)
				var r:float=along*(p.radius-28.)+10.
				var phase:float=along*TAU*3.2+p.age*1.4
				var cross_:float=p.width*.55*sin(phase)
				_bead(p,dx*(r-cross_)*s,dy*(r+cross_)*s,31.+34.*cos(phase),hue,13. if i%3==0 else 7.,dx*dy*.78,a,6. if i%3==0 else 1.)
			for i in 4:
				var d:=115.+41.*fposmod(i+p.age*3.1,4.)
				var pos:=_point(p,dx*d if dx==dy else 0.,0. if dx==dy else dy*d,6.)
				lights.sprite(pos,8.,mint,.78*a,3.,3.)

func _halo(g,p:Dictionary,a:float):
	for k in 4:
		var angle:=k*TAU*.25
		_cable(g,p,p.radius*cos(angle),p.shift+p.radius*sin(angle),0.,gold,a)
	for ring in 3:
		var n:=28+ring*19
		var spin:float=p.age*(-.34 if ring==1 else .22)*p.hand
		var radius:=lerpf(p.width+30.,p.radius-24.,ring*.5)
		for i in n:
			var angle:=i*TAU/n+spin
			var r:=radius+(58. if ring==1 else 10.)*sin(angle*9.+1.8*p.age)
			var z:=31.+31.*cos(angle*7.-p.age*2.)+32.*ring
			_bead(p,cos(angle)*r,sin(angle)*r+p.shift,z,pink if ring==1 else gold,14. if i%4==0 else 8.,angle,a,8. if i%4==0 else 1.)

func _tide(g,p:Dictionary,a:float):
	for side:float in [-1.,1.]:
		var hue:=purple if side>0. else pink
		for edge:float in [-1.,1.]:
			var x:float=p.radius*edge
			_cable(g,p,x,get_parent().tide_y(p,x)+side*p.width,5.,hue,a)
		for row in 2:
			for i in 45:
				var x:float=(fmod(i/45.+1.+side*(p.age*.087+row*.5),1.)*2.-1.)*p.radius
				var crest:=sin(x*.026+side*p.age*3.2)
				var y:float=get_parent().tide_y(p,x)+side*(p.width+18.+row*98.+crest*(32. if row else 9.))
				if absf(y)>p.height: continue
				var z:=33.+row*72.+30.*cos(x*.013+p.age*2.)
				_bead(p,x,y,z,hue,14. if row else 9.,p.age*side*.75,a,6. if row else 1.)

func _sweep(g,p:Dictionary,gap:float,frame:Basis):
	var alpha:=smoothstep(0.,.32,p.age)*smoothstep(38.,235.,gap)
	if alpha<=.005: return
	var quiet:bool=not g.host.hud_shake
	var t:float=0. if quiet else p.age
	var surge:=smoothstep(.07,1.,p.age/p.windup)
	var fire:=clampf((p.age-p.windup)/(.32 if quiet else .15),0.,1.)
	var feed:=alpha*smoothstep(0.,.46,p.age)*(1.-smoothstep(p.windup-.36,p.windup,p.age))
	arcs.visible=true
	arcs.basis=frame
	hot.set_shader_parameter("radius",p.radius)
	hot.set_shader_parameter("halfBand",p.width)
	hot.set_shader_parameter("slope",.26*p.hand)
	hot.set_shader_parameter("pitch",260.)
	hot.set_shader_parameter("charge",surge)
	hot.set_shader_parameter("age",t)
	hot.set_shader_parameter("fire",fire)
	hot.set_shader_parameter("opacity",alpha*(.74 if quiet else 1.)*(.46+.54*smoothstep(130.,580.,gap)))
	var amount:=alpha*smoothstep(110.,352.,gap)*(.55 if quiet else 1.)
	if amount<.01: return
	for j in range(-1,2):
		var delay:=(j+1)*.18
		var pulse:=smoothstep(delay,delay+.64,fire)
		for side in [-1,1]:
			_terminal(g,p,j,side,t,amount,surge,pulse,feed,quiet)
			_bolt(p,j,side,t,amount*(.56+.33*surge+.11*pulse),pulse,quiet)

# Exact 32-bit wraparound and signed conversion of the original hash.
static func _hash32(n:int)->float:
	var x:=n&0xffffffff
	x=((x^(x>>16))*0x45d9f3b)&0xffffffff
	x=((x^(x>>16))*0x45d9f3b)&0xffffffff
	x=x^(x>>16)
	return (x-4294967296 if x>2147483647 else x)/2147483648.

static func _noise(n:int,t:float)->float:
	var i:=floori(t)
	var start:=n+113*i
	return lerpf(_hash32(start),_hash32(start+113),smoothstep(0.,1.,t-i))

static func _arc_point(p:Dictionary,x:float,j:int,y:=0.,z:=0.)->Vector3:
	return _point(p,x,p.hand*.26*x+j*260.+y,z)

func _bolt(p:Dictionary,j:int,side:int,t:float,a:float,fire:float,quiet:bool):
	var key:=317*j+951*side+1772
	var sign_:=side*(-1. if j==0 else 1.)
	var width:float=p.width
	var steps:=22 if quiet else 36
	var tint:=blue if side==1 else violet
	var old:=1.
	var prev:=_arc_point(p,p.radius*side,j)
	for i in range(1,steps+1):
		var u:=float(i)/steps
		var x:float=p.radius*side*(1.-u)
		var envelope:=smoothstep(0.,.16,u)*(1.-smoothstep(.77,1.,u))
		var crack:=_noise(key+11*i,t*6.2)
		var off:=.45+.26*crack+.19*sin(i*1.54+key+2.*t)+.08*sin(i*4.97-t)
		var y:=width*sign_*off*envelope
		var z:=-envelope*(13.+10.*_noise(key-i,t*3.))
		var point:=_arc_point(p,x,j,y,z)
		var w:=(1.32+.98*fire)*(.83+.31*crack)
		var gain:=a*(.41+.59*envelope)
		lines.line(prev,point,w*3.8,tint,.37*gain,2.84)
		lines.line(prev,point,old,ice,gain,3.,w)
		if not quiet and i in [7,17,26]:
			var twig:=point
			var branch:=-1. if i==17 else 1.
			for k in range(1,7):
				var v:=k/6.
				var offset:=lerpf(y,branch*sign_*width*.94,v)+_noise(key+i+9*k,t*7.)*.14*width
				var end:=_arc_point(p,x-side*k*16.,j,clampf(offset,-width,width),z-12.*v)
				lines.line(twig,end,w*(1.12-v),ice,gain*(1.-.73*v),2.,.23)
				twig=end
		prev=point
		old=w

func _terminal(g,p:Dictionary,j:int,s:int,t:float,a:float,surge:float,fire:float,feed:float,quiet:bool):
	var tip:=_arc_point(p,s*p.radius,j)
	var r:float=p.width
	var gain:=a*(.65+.22*surge+.13*fire)
	var spin:=t*.76*s+1.24*j
	var prev:=Vector3.ZERO
	for i in 33:
		var phi:=TAU*i/32.+spin
		var c:=cos(phi)
		var point:Vector3=tip+p.side*r*.69*c+p.normal*r*.94*c+Vector3.UP*r*sin(phi)
		if i%8>1: lines.line(prev,point,2.3,ice,gain,2.25)
		if i%8==0 and i<32: cards.sprite(point,7.5,ice,gain,6.,1.,1.24,-phi)
		prev=point
	lights.sprite(tip,110.,blue,gain*.57)
	lights.sprite(tip,58.,violet,gain*.81,5.)
	lights.sprite(tip,72.,white,gain,3.,2.,1.,.44)
	if feed<.01: return
	var h:float=j*.67+s*p.hand*.21
	var emit:=Vector3(s*327.*sqrt(1.-h*h),29.+327.*h*cos(.04),8.+327.*h*sin(.04))
	var source:Vector3=g.boss.pos+g.boss.body.basis*emit-p.center
	var strength:=feed*smoothstep(128.,435.,(source+p.center-g.pos).dot(p.normal))
	if strength<.01: return
	lights.sprite(source,56.,ice,strength,3.)
	var run:=.43 if quiet else fposmod(t*.92+.17*j+1.,1.)
	prev=source
	for i in range(1,26):
		var u:=i/25.
		var bend:=4.*u*(1.-u)
		var spark:=_noise(3167+713*j+i*s,t*4.)
		var point:Vector3=source.lerp(tip,u)+p.side*s*(68.+spark*14.)*bend
		point.y+=bend*(j*49.+spark*19.)
		var wave:=1.-smoothstep(0.,.16,absf(u-run))
		var amount:=strength*(.44+.56*wave)
		lines.line(prev,point,5.4,blue,.45*amount,1.97)
		lines.line(prev,point,1.53,ice,amount,2.45)
		prev=point
