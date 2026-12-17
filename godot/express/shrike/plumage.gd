extends RefCounted
## Folded barbs, ivory inlays and the gold quill share a single mesh. The
## outboard pair fan open as the larger, projected feather materialises.
const Airframe=preload("res://aircraft.gd")
const SEAL=preload("res://express/shrike/seal.gdshader")
const GOLD:=Color("ffc857")
const BLACK:=Color("471330")
const IVORY:=Color("ffefce")
const INK:=Color("d51c46")
const RED:=Color("ff4624")
const CYAN:=Color(.12,1.61,1.47,.92)
const CARMINE:=Color(2.1,.065,.096,.76)
var wings:Node3D
var coat:ShaderMaterial
var phantom:Node3D
var plume:MeshInstance3D
var ink:StandardMaterial3D
var wax:StandardMaterial3D
var hoops:Array[MeshInstance3D]=[]

static func _face(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,col:Color):
	s.set_normal((c-a).cross(b-a).normalized())
	s.set_color(col)
	s.add_vertex(a)
	s.add_vertex(b)
	s.add_vertex(c)

static func _vane(s:SurfaceTool,start:Vector3,tip:Vector3,width:float,tint:Color,trim:Color):
	var middle:=start.lerp(tip,.56)
	var ridge:=middle+Vector3.BACK*width*.47
	var groove:=middle-Vector3.BACK*width*.31
	var edge:=Vector3.BACK.cross(tip-start).normalized()*width
	for j in [-1.,1.]:
		var flank:Vector3=middle+edge*j
		var line:=flank.lerp(ridge,.77)
		_face(s,start,flank,line,tint if j<0. else tint.darkened(.28))
		_face(s,tip,line,flank,tint)
		_face(s,start,line,ridge,trim)
		_face(s,tip,ridge,line,trim)
		_face(s,groove,flank,start,trim.darkened(.4))
		_face(s,tip,flank,groove,tint.darkened(.24))

static func _feather()->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in [-1.,1.]:
		for i in 10:
			var t:=i/9.
			var length:=1.-.79*t*t
			var root:=Vector3(0.,-.75+t*1.48,.0)
			var end:=root+Vector3(j*length*(.34+.22*t),.56-.24*t,-.043)
			var accent:=i in [1,2,6]
			_vane(s,root,end,.102-.036*t,IVORY if accent else RED if i%3 else INK,GOLD if i%2 else INK)
			if accent or i==0:
				_vane(s,root.lerp(end,.42)+Vector3.BACK*.031,end+Vector3.BACK*.026,.06,BLACK,GOLD)
		_vane(s,Vector3(0.,-.79,.0),Vector3(j*.21,-.71,.06),.063,BLACK,IVORY)
	_vane(s,Vector3(.0,-1.08,.0),Vector3(.0,1.02,.08),.092,GOLD,IVORY)
	_vane(s,Vector3(.0,-1.22,.0),Vector3(.0,-.46,.12),.111,RED,GOLD)
	_vane(s,Vector3(.0,.83,.09),Vector3(.0,1.29,.09),.051,IVORY,GOLD)
	return s.commit()

static func _piece(base:Node3D,mesh:Mesh,coat:Material)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=mesh
	piece.material_override=coat
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(piece)
	return piece

static func _pose(pivot:Node3D,i:int,level:float):
	var sign_:float=-1. if i==0 else 1.
	pivot.rotation=Vector3(.0,sign_*(.18+.29*level),sign_*(.11+.42*level))

static func furnish(body:Node3D)->Node3D:
	var frame:=body.get_node_or_null("Formation")
	if not frame:frame=body
	var previous:=frame.get_node_or_null("ScarletQuills")
	if previous and not previous.is_queued_for_deletion():return previous
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://express/shrike/cinnabar.gdshader")
	if body.has_meta(&"deck_finish"):body.set_meta(&"deck_finish",paint)
	if frame.get_child_count():
		for panel:MeshInstance3D in frame.get_child(0).find_children("*","MeshInstance3D",true,false):
			if not panel.mesh:continue
			for i in panel.mesh.get_surface_count():panel.set_surface_override_material(i,paint)
	var base:=Node3D.new()
	base.set_meta(&"plumage",paint)
	base.name="ScarletQuills"
	frame.add_child(base)
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.metallic=.46
	material.roughness=.32
	material.emission_enabled=true
	material.emission=INK
	material.emission_energy_multiplier=.12
	var mount:Vector3=Airframe.TIPS[body.index if body is Airframe.Unit else 4]
	var mesh:=_feather()
	for i in 2:
		var sign_:float=-1. if i==0 else 1.
		var joint:=Node3D.new()
		base.add_child(joint)
		joint.position=Vector3(sign_*(mount.x-.43),mount.y,mount.z-.52)
		_pose(joint,i,.43)
		for n in 3:
			var feather:=_piece(joint,mesh,material)
			var angle:=.86-n*.46
			var scale_:=3.-.43*n
			feather.rotation=Vector3(PI/2.-.04-n*.08,sign_*angle,.0)
			feather.scale=Vector3.ONE*scale_
			feather.position=Vector3(.06*sign_*n,.03*n,.0)+feather.basis.y*.79
			feather.visibility_range_end=1900.
	return base

func mount(g,body:Node3D):
	wings=furnish(body)
	coat=wings.get_meta(&"plumage")
	var first:MeshInstance3D=wings.get_child(0).get_child(0)
	ink=first.material_override
	phantom=Node3D.new()
	phantom.name="FallingPlume"
	g.fx.add_child(phantom)
	wax=ink.duplicate()
	wax.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	wax.emission_energy_multiplier=.29
	wax.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wax.render_priority=2
	plume=_piece(phantom,first.mesh,wax)
	var sheet:=QuadMesh.new()
	sheet.size=Vector2.ONE*2.
	for i in 2:
		var seal:=ShaderMaterial.new()
		seal.shader=SEAL
		seal.set_shader_parameter("foot",i==1)
		seal.render_priority=1
		hoops.append(_piece(phantom,sheet,seal))
	hide_spell()

func hide_spell():
	if is_instance_valid(phantom):phantom.hide()

func clear():
	for n in [wings,phantom]:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			n.hide()
			if n.get_parent():n.get_parent().remove_child(n)
			n.queue_free()
	hoops.clear()

func animate(g,u,age:float,gathering:bool,exposed:bool):
	var value:=.0 if exposed else .8+.2*cos(age*6.) if gathering else .28+.12*sin(age*3.1)
	ink.emission_energy_multiplier=.037+.146*value
	coat.set_shader_parameter("chant",value)
	var d:float=u.pos.distance_to(g.cam.position)
	for i in 2:
		var j:Node3D=wings.get_child(i)
		_pose(j,i,value)
		if exposed:continue
		var root:Vector3=u.pos+u.body.basis*(j.position*wings.get_parent().scale.x)
		var wing:Vector3=u.body.basis*j.basis*Vector3((-1. if not i else 1.)*6.,2.1,13.)
		var tint:=Color(CARMINE,(.41+.49*value)*smoothstep(45.,140.,d))
		var amount:=smoothstep(68.,280.,d)
		g.fx.orb(root,lerpf(.34,6.7,amount)*(.7+value),tint)
		g.fx._line(0,root,root+wing*(1.+3.*value),lerpf(.093,2.,amount),.07,tint,1.75)

func spell(g,u,age:float,point:Vector3,foot:Vector3,left:float,fall:float,radius:float):
	phantom.show()
	var open:=left<=fall
	var rise:=smoothstep(.0,.85,fall+2.2-left)
	var k:=clampf(1.-left/fall,.0,1.)
	var fade:=rise*smoothstep(53.,203.,point.distance_to(g.cam.position))
	var read:Basis=g.cam.basis
	var tilt:=.34*sin(age*3.1)+.14
	var scale_:=104.*(.46+.54*rise)
	plume.transform=Transform3D(read*Basis.from_euler(Vector3(.0,.43*sin(age*3.),tilt)).scaled(Vector3.ONE*scale_),point)
	wax.albedo_color=Color(1.,1.,1.,fade)
	for i in 2:
		var hoop:=hoops[i]
		var reach:float=(radius if i==0 else 140.+53.*(1.-k))/.81
		var basis:=read if i==0 else Basis(Vector3.RIGHT,-PI/2.)
		hoop.transform=Transform3D(Basis(basis.x*reach,basis.y*reach,basis.z),point if i==0 else foot)
		var seal:ShaderMaterial=hoop.material_override
		seal.set_shader_parameter("progress",k)
		seal.set_shader_parameter("coverage",fade if i==0 else .82*rise)
		seal.set_shader_parameter("age",age)
		seal.set_shader_parameter("armed",open)
	if not open and g.visible_contact(point,u):
		g.fx._line(0,u.pos,point,.28,1.95,Color(CARMINE,.55*fade),1.46)
	if fade<=.005:return
	var tip:=point-plume.basis.y
	g.fx.orb(tip,33.,Color(2.,.87,.11,.72*fade))
	# The projected ribbon ends on the roof of the actual moving coach.
	if tip.y>foot.y and g.clear_path(foot,point):
		g.fx._line(0,foot,point,.56,1.51,Color(CARMINE,.37*fade),1.61)
	for i in 3:
		var p:=tip
		for j in 11:
			var t:float=(j+1.)/11.
			var a:float=age*3.6+TAU*i/3.+t*5.2
			var q:Vector3=tip+Vector3(cos(a),.0,sin(a))*(78.+34.*k)*sin(PI*t*.88)+Vector3.UP*t*(290.+142.*k)
			g.fx._line(0,p,q,(3.3-2.9*t),.45,Color(CARMINE,fade*(.87-.52*t)),1.84)
			p=q

func bloom(g,point:Vector3,k:float,save:bool):
	var tint:=Color(CYAN if save else CARMINE,k)
	var zoom:float=1.-k*k
	for i in 22:
		var ray:Vector3=g.cam.basis*Vector3(cos(i*TAU/22.),sin(i*TAU/22.),sin(i*7.)*.55)
		var at:=point+ray*zoom*(156.+i%3*38.)
		g.fx._line(0,at,at-ray*(k*91.),3.4,.16,tint,1.65)
