extends RefCounted
## Two swept, lacquered wing fans. The plated rear facets catch the sun
## as the outer frame flexes independently from the fuselage.
const HULL=preload("res://vault/ibis/ibis.gdshader")
const Air=preload("res://aircraft.gd")
const GOLD:=Color("ffcb58")
const MILK:=Color("fff7e1")
const SCARLET:=Color("da2326")
const BLOSSOM:=Color("ff855f")
const SHADE:=Color("45162a")

static func _facet(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,t:Color):
	s.set_normal((c-a).cross(b-a).normalized())
	s.set_color(t)
	s.add_vertex(a)
	s.add_vertex(b)
	s.add_vertex(c)

static func _quill(s:SurfaceTool,origin:Vector3,tangent:Vector3,hand:float,width:float,color:Color):
	var lead:Vector3=tangent.normalized().cross(Vector3.UP)*width*hand
	var old: Array[Vector3]=[]
	var lanes:=[-1.,-.88,-.05,.05,.72,.82,1.]
	for j in 11:
		var v:=j*.1
		var arc:=sin(PI*v)
		var crown:=origin+v*tangent-lead*(.46*arc+.17*v*v)+Vector3.UP*(.36*arc+.24*v*v)
		var row:Array[Vector3]=[]
		var size:=lerpf(.28,.03,v)+.79*pow(maxf(0.,arc),.76)
		for f:float in lanes:
			row.append(crown+size*(lead*f-Vector3.UP*(absf(f)*.155)))
		if j:
			for i in lanes.size()-1:
				var body:=color if i==1 else color.darkened(.23)
				if j>=9:body=SHADE
				var coat:=body if i in [1,3] else SCARLET if i==5 else GOLD
				_facet(s,old[i],row[i],row[i+1],coat)
				_facet(s,old[i],row[i+1],old[i+1],coat)
		old=row

static func _fan(hand:float)->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 6:
		var a:=.13+.219*n
		var reach:=3.1+1.86*sin(a*2.)+.42*a
		var tint:Color=[MILK,MILK,BLOSSOM,SCARLET,MILK,SHADE][n]
		var tip:=Vector3(hand*sin(a)*reach,.16*n+.21,cos(a)*reach)
		_quill(s,Vector3(-.5*hand,.07*n,.63-.17*n),tip,hand,.355,tint)
	_quill(s,Vector3(-.62*hand,.34,.23),Vector3(hand*2.47,1.39,-.26),hand,.31,SCARLET)
	return s.commit()

static func fit(body:Node3D)->Node3D:
	var frame:=body.get_node_or_null("Formation")
	if not frame:frame=body
	var old:=frame.get_node_or_null("SunFans")
	if old:return old
	var coat:=ShaderMaterial.new()
	coat.shader=HULL
	if body.has_meta(&"deck_finish"):body.set_meta(&"deck_finish",coat)
	if frame.get_child_count():
		for panel:MeshInstance3D in frame.get_child(0).find_children("*","MeshInstance3D",true,false):
			if panel.mesh:
				for i in panel.mesh.get_surface_count():panel.set_surface_override_material(i,coat)
	var base:=Node3D.new()
	base.name="SunFans"
	frame.add_child(base)
	base.set_meta(&"hull",coat)
	var finish:=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.metallic=.34
	finish.roughness=.31
	finish.emission_enabled=true
	finish.emission=Color("ff8739")
	finish.emission_energy_multiplier=.13
	var p:Vector3=Air.TIPS[5]
	for hand in [-1.,1.]:
		var plumes:=MeshInstance3D.new()
		plumes.mesh=_fan(hand)
		plumes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plumes.material_override=finish
		plumes.visibility_range_end=2280.
		plumes.position=Vector3(hand*(p.x-.66),p.y+.017,p.z-.84)
		base.add_child(plumes)
	flex(base,.0,.0,false)
	return base

static func flex(base:Node3D,t:float,charge:float,spent:bool):
	if not is_instance_valid(base):return
	var material:ShaderMaterial=base.get_meta(&"hull")
	material.set_shader_parameter("flame",.0 if spent else charge)
	for i in 2:
		var side:=1. if i else -1.
		var wing:Node3D=base.get_child(i)
		var swell:=.09*sin(t*3.51+side*.37)
		wing.rotation=Vector3(-.15+swell,side*(-.35 if spent else swell*.79),side*(.19+.37*charge+swell))
