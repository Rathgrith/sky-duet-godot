extends Node3D
## Each split tail has layered, bevelled feathers around a turquoise vane.
## The stationary hangar preview and the live actor share the same pivots.
const Coating=preload("res://express/magpie/ink.gdshader")
var skin:=ShaderMaterial.new()
var fins:Array[Node3D]=[]
var glow:=StandardMaterial3D.new()
var gem:MeshInstance3D
var clock:=-1.

func _material(tint:String,power:float)->StandardMaterial3D:
	var coat:=StandardMaterial3D.new()
	coat.albedo_color=Color(tint)
	coat.emission_enabled=true
	coat.emission=coat.albedo_color
	coat.emission_energy_multiplier=power
	coat.roughness=.21
	coat.metallic=.58
	coat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return coat

func _piece(p:Node3D,mesh:Mesh,material:Material,at:Vector3)->MeshInstance3D:
	var q:=MeshInstance3D.new()
	q.mesh=mesh
	q.material_override=material
	q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position=at
	q.visibility_range_end=2050.
	p.add_child(q)
	return q

func _quill(reach:float,width:float,depth:float)->Mesh:
	var ridge:=Vector3(0.,0.,reach*.41)
	var sides:=[Vector3.LEFT*width,Vector3.UP*depth,Vector3.RIGHT*width,Vector3.DOWN*depth]
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a:Vector3=ridge+sides[i]
		var b:Vector3=ridge+sides[(i+1)%4]
		for p in [Vector3.ZERO,b,a,a,b,Vector3.BACK*reach]:s.add_vertex(p)
	s.generate_normals()
	return s.commit()

func build(body:Node3D):
	name=&"MagpieFan"
	var formation:=body.get_node_or_null("Formation")
	var frame:=formation if formation else body
	if formation:scale=formation.scale
	skin.shader=Coating
	if body.has_meta(&"deck_finish"):body.set_meta(&"deck_finish",skin)
	if frame.get_child_count():
		for piece:MeshInstance3D in frame.get_child(0).find_children("*","MeshInstance3D",true,false):
			for i in piece.mesh.get_surface_count():piece.set_surface_override_material(i,skin)
	var dark:=_material("102445",.24)
	var green:=_material("008080",.34)
	var argent:=_material("e2f4ff",.33)
	glow=_material("52f6e0",1.25)
	var feather:=_quill(1.,.63,.22)
	var bead:=_quill(1.,.96,.96)
	for sign_ in [-1,1]:
		var fin:=Node3D.new()
		add_child(fin)
		fin.position=Vector3(2.41*sign_,.39,4.84)
		fins.append(fin)
		for i in 4:
			var length_:float=[9.8,7.7,5.9,4.5][i]
			var base:=_piece(fin,feather,[dark,argent,green,dark][i],Vector3(sign_*.27*i,.058*i,-.49*i))
			base.scale=Vector3(1.,1.,length_)
			base.rotation=Vector3(-.126+.035*i,sign_*(.066+.245*i),-.21*sign_)
			var silver:=_piece(base,feather,glow if i%2==0 else dark,Vector3(0.,.132,.084))
			silver.scale=Vector3(.21,.59,.88)
			if not i:
				var stud:=_piece(base,bead,argent,Vector3(0.,.116,.62))
				stud.scale=Vector3(.49,.16,.21)
				var dot:=_piece(base,bead,glow,Vector3(0.,.22,.656))
				dot.scale=Vector3(.25,.18,.12)
		var tip:=_piece(self,feather,argent,Vector3(5.82*sign_,-.24,2.27))
		tip.rotation=Vector3(-.12,.55*sign_,.41*sign_)
		tip.scale=Vector3(.87,1.,5.55)
		_piece(tip,feather,glow,Vector3(0.,.088,.127)).scale=Vector3(.18,.73,.85)
	var frame_mesh:=TorusMesh.new()
	frame_mesh.inner_radius=.78
	frame_mesh.outer_radius=.91
	frame_mesh.ring_segments=6
	frame_mesh.rings=32
	_piece(self,frame_mesh,argent,Vector3(0.,1.27,1.37)).rotation.x=1.1
	gem=_piece(self,bead,glow,Vector3(0.,1.27,1.37))
	gem.scale=Vector3(.43,.43,1.69)
	pose(.0,.0,false)

func pose(t:float,weight:float,down:bool):
	clock=t
	var power:=.0 if down else weight
	glow.emission_energy_multiplier=.27 if down else 1.2+power*2.
	skin.set_shader_parameter("shine",power)
	for j in 2:
		var side:=2.*j-1.
		var spread:=.035 if down else .118+.39*power
		fins[j].rotation=Vector3(-.077-.195*power+.04*sin(t*3.66),spread*side,side*(.051+.23*power))
	var hinge:=Vector3(0.,1.31+power*.8,1.37)
	gem.rotation=Vector3(-1.57,0.,1.91*t)
	gem.position=hinge-gem.basis.z*.845

func _process(_dt:float):
	var body=get_parent()
	if body and "time" in body and body.time!=clock:pose(body.time,.0,false)
