extends RefCounted
## Each ornament and its projected echo share the same set of folded facets.
## Local geometry is authored once. Only the hinges and shader uniforms move.
const Wing=preload("res://aircraft.gd")
const SIGNET=preload("res://rival/sky/signet.gdshader")
const RED:=Color("f0371e")
const BONE:=Color("fff0c8")
const GOLD:=Color("ffc06d")
const NIGHT:=Color("2b2860")
const EMBER:=Color(2.4,.28,.055)
const BRASS:=Color(2.1,.83,.16)
const MINT:=Color(.18,1.55,1.17)
var holder:Node3D
var echo:Node3D
var tips:Array[Node3D]=[]
var wings:Array[Node3D]=[]
var halos:Array[MeshInstance3D]=[]
var stars:Array[Node3D]=[]
var star:=false
var ink:StandardMaterial3D
var ghost:StandardMaterial3D
var metal:ArrayMesh
var spinner:ArrayMesh

func _face(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color):
	var n:Vector3=(c-a).cross(b-a).normalized()
	st.set_color(color)
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _blade(st:SurfaceTool,a:Vector3,b:Vector3,half:float,up:Vector3,c:Color,inlay:Color):
	var d:Vector3=b-a
	var flank:=up.cross(d).normalized()*half
	var shaft:=a.lerp(b,.35)
	var high:=shaft+up*half*.36
	var low:=shaft-up*half*.26
	# Gold along the spine, a dark lower bevel, enamel on the broad faces.
	for s in [-1.,1.]:
		var edge:Vector3=shaft+flank*s
		var groove:Vector3=high.lerp(edge,.17)
		_face(st,a,groove,high,inlay)
		_face(st,b,high,groove,inlay)
		_face(st,a,edge,groove,c.darkened(.16))
		_face(st,b,groove,edge,c if s>0. else c.darkened(.33))
		_face(st,a,low,edge,inlay.darkened(.37))
		_face(st,b,edge,low,c.darkened(.16))

func _fan()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var k:=i/6.
		var root:=Vector3(k*1.54,.11*k,-1.31+.93*k)
		var tip:=Vector3(1.31+3.17*k,.36+k*k*.76,3.87-.85*k-1.27*k*k)
		_blade(st,root,tip,.36-.09*k,Vector3.UP,RED if i%3 else BONE,GOLD)
		_blade(st,root+Vector3.UP*.13,tip.lerp(root,.47)+Vector3.UP*.12,.15,Vector3.UP,BONE if i%3 else RED,GOLD)
	_blade(st,Vector3(-.3,.0,-1.5),Vector3(3.9,.98,.38),.32,Vector3.UP,RED,BONE)
	return st.commit()

func _body()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blade(st,Vector3.BACK*2.8,Vector3.FORWARD*2.6,.58,Vector3.UP,BONE,GOLD)
	for s in [-1.,1.]:
		_blade(st,Vector3(.0,.0,-1.6),Vector3(1.22*s,.17,.33),.37,Vector3.UP,RED,BONE)
		_blade(st,Vector3(.0,.0,.41),Vector3(.71*s,.44,3.56),.32,Vector3.UP,RED,GOLD)
		_blade(st,Vector3(.0,.0,-1.9),Vector3(.48*s,.34,-1.02),.17,Vector3.UP,GOLD,RED)
	return st.commit()

func _rose()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a:=TAU*i/8.
		var ray:=Vector3(cos(a),sin(a),.0)
		var tip:=ray*(2.46 if not i%2 else 1.53)
		_blade(st,ray*.19+Vector3.BACK*.31,tip,.31,Vector3.BACK,GOLD if not i%2 else NIGHT,BONE)
		_blade(st,ray*.43,tip*.79+Vector3.FORWARD*.44,.22,Vector3.FORWARD,BONE,NIGHT)
	_blade(st,Vector3.FORWARD*.88,Vector3.BACK*1.4,.6,Vector3.UP,NIGHT,GOLD)
	return st.commit()

func _dial()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		var a:=TAU*i/32.
		var p:=Vector3(cos(a),sin(a),.0)
		var n:=Vector3(cos(a+.198),sin(a+.198),.0)
		_blade(st,p*1.68,n*1.68,.125 if i%8 else .29,Vector3.BACK,GOLD if i%2 else NIGHT,BONE)
	return st.commit()

func _mesh(base:Node3D,shape:Mesh,paint:Material,p:=Vector3.ZERO)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=shape
	piece.material_override=paint
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position=p
	if paint==ink:piece.visibility_range_end=1800.
	base.add_child(piece)
	return piece

func _mirrored(base:Node3D,shape:Mesh,paint:Material,p:Vector3,s:float)->Node3D:
	var joint:=Node3D.new()
	base.add_child(joint)
	joint.position=p
	var piece:=_mesh(joint,shape,paint)
	piece.scale=Vector3(s,1.,1.)
	return joint

func mount(g,u,is_star:bool):
	star=is_star
	holder=Node3D.new()
	holder.name="Compass" if star else "RedKites"
	u.body.add_child(holder)
	ink=StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo=true
	ink.vertex_color_is_srgb=true
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	ink.metallic=.49
	ink.roughness=.31
	ink.emission_enabled=true
	ink.emission=GOLD if star else RED
	ghost=ink.duplicate()
	ghost.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.render_priority=3
	ghost.emission_energy_multiplier=.53
	ghost.albedo_color=Color(1.,1.,1.,.83)
	metal=_rose() if star else _fan()
	if star:spinner=_dial()
	var tip:Vector3=Wing.TIPS[u.body.index]
	for side in [-1.,1.]:
		var pivot:=_mirrored(holder,metal,ink,Vector3((tip.x-.82)*side,tip.y,tip.z-.57),side)
		tips.append(pivot)
		if star:
			pivot.scale=Vector3.ONE*.73
			_mesh(pivot,spinner,ink)
	if not g:return
	echo=Node3D.new()
	echo.name="SiderealPrism" if star else "Phoenix"
	g.fx.add_child(echo)
	echo.hide()
	if star:
		for i in 3:
			var node:=Node3D.new()
			echo.add_child(node)
			_mesh(node,metal,ghost)
			_mesh(node,spinner,ghost)
			stars.append(node)
	else:
		_mesh(echo,_body(),ghost)
		for side in [-1.,1.]:
			wings.append(_mirrored(echo,metal,ghost,Vector3(side*.58,.0,-.03),side))
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.
	for i in (3 if star else 1):
		var surface:=ShaderMaterial.new()
		surface.shader=SIGNET
		surface.render_priority=2
		surface.set_shader_parameter("stellar",star)
		var halo:=_mesh(g.fx,quad,surface)
		halo.hide()
		halos.append(halo)

func clear():
	if is_instance_valid(holder):holder.queue_free()
	if is_instance_valid(echo):echo.queue_free()
	for node in halos:
		if is_instance_valid(node):node.queue_free()
	halos.clear()
	tips.clear()
	stars.clear()
	wings.clear()

func animate(g,u,t:float,k:float):
	ink.emission_energy_multiplier=.04+.39*k
	# Leave the facets readable as the follow camera moves close to a wing.
	var distance:float=g.cam.position.distance_to(u.pos) if g else 0.
	var halo:=smoothstep(28.,211.,distance)
	for i in 2:
		var s:float=i*2.-1.
		var p:=tips[i]
		if star:
			p.rotation=Vector3(-.79+.93*k,.0,s*(.38*t+k*1.3))
			p.get_child(1).rotation.y=t*1.36
		else:p.rotation=Vector3(-.18*k,.41*s*(k-.49),s*(.22+.1*sin(t*3.)+.56*k))
		if not g:continue
		var at:Vector3=u.pos+u.body.basis*p.position
		var color:=Color(BRASS if star else EMBER,(.57+.39*k)*(.58+.42*halo))
		g.fx.orb(at,lerpf(.85,4.6+k*6.2,halo),color)
		var end:Vector3=at+u.body.basis*Vector3(s*k*7.,7.*k,16.+58.*k)
		g.fx._line(0,at,end,lerpf(.21,1.7+k,halo),.08,color,1.1)

func ring(g,i:int,at:Vector3,b:Basis,radius:float,t:float,k:float,fade:float,safe:bool):
	var halo:=halos[i]
	var amount:=fade*smoothstep(14.,radius*.54,at.distance_to(g.cam.position))
	halo.visible=amount>.01
	if not halo.visible:return
	var size:=radius/.82
	halo.transform=Transform3D(Basis(b.x*size,b.y*size,b.z),at)
	var m:ShaderMaterial=halo.material_override
	m.set_shader_parameter("clock",t)
	m.set_shader_parameter("closing",k)
	m.set_shader_parameter("alpha",amount)
	m.set_shader_parameter("safe",safe)

func hide():
	echo.hide()
	for halo in halos:halo.hide()
