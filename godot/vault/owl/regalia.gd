extends Node3D
## Silver coverts, barred primaries and a pair of folded ears. Geometry
## and enamel are shared by both sides, while each shoulder can lift.
var skin:=ShaderMaterial.new()
var pivots:Array[Node3D]=[]
var enamel:=StandardMaterial3D.new()
var clock:=-1.

static func _tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,paint:Color):
	s.set_color(paint)
	s.set_normal((c-a).cross(b-a).normalized())
	s.add_vertex(a)
	s.add_vertex(b)
	s.add_vertex(c)

static func _quill(wing:float)->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark:=Color("221c49")
	var mist:=Color("a0bded")
	var silver:=Color("93b9e3")
	var dawn:=Color("feb95f")
	var violet:=Color("6748b9")
	for side in [-1.,1.]:
		var ridge:=Vector3.ZERO
		var edge:=Vector3.ZERO
		var keel:=Vector3.ZERO
		for i in range(1,19):
			var t:=i/18.
			var curve:=pow(sin(t*PI),.61)
			var c:=Vector3(wing*.31*t*t,1.1*t*t-.22*t,t*6.4)
			var spine:=c+Vector3.UP*.21*curve
			var side_:Vector3=c+Vector3(.81*curve*side,-.038,t*.12)
			var trim:=side_.lerp(spine,.85)
			var old:=edge.lerp(ridge,.85)
			var shade:=silver if i<7 else violet if i in [8,9,12,13] else dark if i<16 else mist
			var vein:=dawn if i>=10 else mist
			_tri(s,ridge,spine,old,vein)
			_tri(s,spine,trim,old,vein)
			_tri(s,old,trim,edge,shade)
			_tri(s,trim,side_,edge,shade)
			_tri(s,edge,side_,keel,shade.darkened(.24))
			_tri(s,side_,c,keel,shade.darkened(.24))
			ridge=spine
			edge=side_
			keel=c
	return s.commit()

func _mount(frame:Node3D,mesh:Mesh,p:Vector3,angle:Vector3,k:float):
	var piece:=MeshInstance3D.new()
	piece.material_override=enamel
	piece.mesh=mesh
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position=p
	piece.rotation=angle
	piece.scale=Vector3.ONE*k
	piece.visibility_range_end=2070.
	frame.add_child(piece)

func build(body:Node3D):
	name="OwlPlumage"
	var form:=body.get_node_or_null("Formation")
	var frame:=form if form else body
	if form:scale=form.scale
	skin.shader=preload("res://vault/owl/moonlit.gdshader")
	if body.has_meta(&"deck_finish"):body.set_meta(&"deck_finish",skin)
	if frame.get_child_count():
		for panel:MeshInstance3D in frame.get_child(0).find_children("*","MeshInstance3D",true,false):
			if not panel.mesh:continue
			for j in panel.mesh.get_surface_count():panel.set_surface_override_material(j,skin)
	enamel.vertex_color_use_as_albedo=true
	enamel.vertex_color_is_srgb=true
	enamel.metallic=.36
	enamel.roughness=.33
	enamel.cull_mode=BaseMaterial3D.CULL_DISABLED
	enamel.emission_enabled=true
	enamel.emission=Color("915bc8")
	for side in [-1.,1.]:
		var quill:=_quill(side)
		var root:=Node3D.new()
		add_child(root)
		root.position=Vector3(6.33*side,.03,3.58)
		pivots.append(root)
		for j in 5:
			var a:=.026+j*.265
			_mount(root,quill,Vector3(side*(-.56+j*.31),.058*j,1.31-j*.31),Vector3(-.037-.039*j,side*a,.2*side),.82+.094*(2.-absf(2.-j)))
		_mount(self,quill,Vector3(side*2.68,1.,5.72),Vector3(-.77,side*.48,.0),.61)
	pose(.0,.37,false)

func pose(t:float,level:float,open:bool):
	clock=t
	var weight:=.0 if open else level
	skin.set_shader_parameter("glow",.0 if open else .21+weight)
	enamel.emission_energy_multiplier=.05+.21*weight
	for j in 2:
		var side:=2.*j-1.
		var a:=.0 if open else .051*sin(2.46*t)
		var pivot:=pivots[j]
		pivot.rotation=Vector3(-.035-.17*weight+a,side*.16*weight,side*(.05+.34*weight))

func _process(_dt:float):
	var actor=get_parent()
	if actor and "time" in actor and actor.time!=clock:pose(actor.time,.39,false)
