extends MultiMeshInstance3D
## Each row holds one 350 ms strip. Index order is shared by all shots.
## The origin follows the player for precision, but samples stay in world
## space so that changing heading cannot rotate a previous wake.
const RIBBON:=preload("res://magic/chant_ribbon.gdshader")
const CAP:=48
const LENGTH:=42
const STEP:=1./120.
const PALETTE:=["ff1839","ff9021","ffef31","2fff96","1aceff","873bff","ff36c6"]
var ivory:=Color("fff8d2").srgb_to_linear()
var marks:Dictionary={}
var shots:Dictionary={}
var record:Image
var atlas:ImageTexture
var paint:=ShaderMaterial.new()
var count:=0

class Stroke:
	var path:=PackedVector3Array()
	var n:=0
	var last:=.0
	var origin:Vector3
	var nova:bool
	var kind:float
	var angle:float
	var tint:Color
	func push(p:Vector3,age:float):
		while (n+1)*STEP<=age+.000001:
			var k:=clampf(((n+1)*STEP-last)/maxf(.000001,age-last),.0,1.)
			path[n%LENGTH]=origin.lerp(p,k)
			n+=1
		origin=p
		last=age

func _init():
	name="DreamRibbons"
	hide()

func _pair(st:SurfaceTool,k:int,x:int,y:float,kind:float,join:bool):
	for side in [-1.,1.]:
		st.set_uv(Vector2(side,y))
		st.add_vertex(Vector3(x,side,kind))
	if join:
		for j in [k-2,k-1,k,k,k-1,k+1]:st.add_index(j)

func _build():
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LENGTH+1:_pair(st,2*i,i,.0,.0,i>0)
	_pair(st,2*LENGTH+2,0,-1.,1.,false)
	_pair(st,2*LENGTH+4,0,1.,1.,true)
	multimesh=MultiMesh.new()
	multimesh.mesh=st.commit()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.use_custom_data=true
	multimesh.instance_count=CAP
	multimesh.visible_instance_count=0
	multimesh.custom_aabb=AABB(Vector3.ONE*-16000.,Vector3.ONE*32000.)
	record=Image.create(LENGTH+1,CAP,false,Image.FORMAT_RGBAF)
	atlas=ImageTexture.create_from_image(record)
	paint.shader=RIBBON
	paint.set_shader_parameter("history",atlas)
	paint.render_priority=5
	material_override=paint
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in CAP:multimesh.set_instance_transform(i,Transform3D.IDENTITY)

func clear():
	hide()
	count=0
	shots.clear()
	marks.clear()

func thread(shot,angle:float,index:int,nova:bool):
	if shots.size()>=CAP:return
	var s:=Stroke.new()
	s.nova=nova
	s.origin=shot.p
	s.kind=1. if index%2 else -1.
	s.path.resize(LENGTH)
	s.angle=angle
	var hue:String=PALETTE[index%7]
	if nova:hue="36dfff" if index%2 else "ffab36"
	s.tint=Color(hue).srgb_to_linear()
	shots[shot]=s

func contact(g,shot,p:Vector3):
	var s:Stroke=shots.get(shot)
	if not s:return
	shots.erase(shot)
	var u=shot.who
	var t:float=g.duo.simulation_time
	var mark:Dictionary=marks.get(u,{})
	if not mark or t-mark.last>.38:
		mark={"first":t,"hits":0}
		marks[u]=mark
	mark.hits+=1
	mark.last=t
	mark.nova=s.nova
	mark.p=p
	mark.offset=p-g.aim(u)
	mark.radius=u.radius

func _sample(g,o,s:Stroke,t:float,quiet:bool):
	s.push(o.p,o.age)
	var dt:float=o.age
	var distance:float=g.pos.distance_to(o.p)
	var energy:=.8 if s.nova else 1.
	var a:=smoothstep(2.,24.,distance)*smoothstep(0.,.06,dt)
	var tail:=.62 if quiet else 1.
	var radius:=clampf(distance*.023,1.2,14.)*energy
	var prior:Vector3=o.p
	var pos:Vector3=prior-g.pos
	record.set_pixel(0,count,Color(pos.x,pos.y,pos.z,1.))
	var n:=0
	for j in mini(LENGTH,s.n):
		var p:=s.path[(s.n-1-j)%LENGTH]
		if p.distance_squared_to(prior)<.0001:continue
		prior=p
		pos=p-g.pos
		n+=1
		record.set_pixel(n,count,Color(pos.x,pos.y,pos.z,1.))
		if not quiet and j%6==2:
			var dist:=pos.length()
			var u:=float(j+1)/LENGTH
			var taper:=(1.-smoothstep(.03,1.,u))*smoothstep(.0,22.,dist)
			var width:=clampf(dist*.018,.19,9.6)*(.36+.64*taper)*energy
			var angle:=j*9.1+s.angle+t*2.8
			p+=Vector3(cos(angle),sin(angle),0.)*width*(.56+1.4*u)
			g.fx._sprite(1,p,width*.63,Color(ivory,a*taper*.83),3.,.74,1.,angle*.05)
	var mode:=-1. if s.nova and (g.host.pilot or s.kind>0.) else 1.
	multimesh.set_instance_color(count,Color(s.tint,a))
	multimesh.set_instance_custom_data(count,Color(n,energy,tail*(.74 if s.nova else .94),mode*(1.+s.angle)))
	count+=1
	g.fx._sprite(1,o.p,radius*2.96,Color(s.tint,a*.43*tail),.0,.0)
	if not quiet:g.fx._sprite(1,o.p+Vector3.UP*radius*.63,radius*.85,Color(ivory,a*.64),3.,.0,1.,-.19)

func _bloom(g,m:Dictionary,t:float,quiet:bool):
	var age:float=t-m.first
	var last:float=t-m.last
	var gain:=smoothstep(.0,.077,age)*(1.-smoothstep(.11,.46,last))
	var head:Vector3=m.p-g.pos
	var dist:=head.length()
	if dist<24. or gain<.001:return
	head=head.normalized()
	var side:=head.cross(Vector3.RIGHT if absf(head.y)>.98 else Vector3.UP).normalized()
	var lift:=side.cross(head)
	var n:=10 if m.nova else 8
	var radius:=clampf(m.radius*1.72,dist*.043,dist*.102)*(.64+.46*smoothstep(.0,.34,age)+.26*smoothstep(.12,.46,last))
	var power:=gain*(.53 if quiet else .83)*smoothstep(24.,105.,dist)
	var phi:=.1 if quiet else age*(1.54 if m.nova else -1.17)
	for j in n:
		var angle:=TAU*j/n+phi
		var radial:=side*cos(angle)+lift*sin(angle)
		var tint:=Color(("72e7ff" if j%2 else "ffbc53") if m.nova else "f51642").srgb_to_linear()
		var p:Vector3=m.p+radial*radius
		var lit:bool=j<=m.hits
		g.fx._sprite(2,p,radius*(.135 if m.nova else .082),Color(tint,power*(1. if lit else .68)),20. if m.nova else 21.,1.2,1. if m.nova else 2.13,angle-.45)
		if lit:g.fx._sprite(1,p,.221*radius,Color(tint,.65*power),.0,.0)
		for k in 7:
			var d:=angle+TAU/n*(.11+.78*k/6.)
			var r:=radius*.93
			var at:Vector3=m.p+(side*cos(d)+lift*sin(d))*r
			if k:
				g.fx._line(0,p,at,r*.039,r*.039,Color(tint,power*.74),1.39)
				g.fx._line(0,p,at,r*.011,r*.011,Color(ivory,power*.82),2.38)
			p=at
		if quiet:continue
		var u:=fposmod(j*.719+age*2.7,1.)
		p=m.p+radial*radius*(1.09+.66*u)-head*.51*radius*u
		g.fx._sprite(2,p,radius*.045,Color(tint,4.*u*(1.-u)*power),20. if m.nova else 21.,1.24,.7,angle*.74+age*3.7)

func draw(g):
	count=0
	hide()
	if not shots and not marks:return
	var t:float=g.duo.simulation_time
	var quiet:bool=not g.host.hud_shake
	for shot in shots.keys():
		if shot.left<=.0 or not g.projectiles.has(shot):
			shots.erase(shot)
			continue
		if not record:_build()
		_sample(g,shot,shots[shot],t,quiet)
	if count:
		global_position=g.pos
		atlas.update(record)
		multimesh.visible_instance_count=count
		paint.set_shader_parameter("t",.0 if quiet else t)
		show()
	for u in marks.keys():
		var m:Dictionary=marks[u]
		if t-m.last>.46 or not g.human:
			marks.erase(u)
			continue
		if u.alive:m.p=g.aim(u)+m.offset
		_bloom(g,m,t,quiet)
