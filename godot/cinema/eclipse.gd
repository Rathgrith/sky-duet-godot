extends Node3D
## The lacquer centre, engraved compass and two gilded rims have separate
## pivots. The compass uses the same vertex finish as the four sockets.
const Hardware=preload("res://citadel/art/hardware.gd")
const Source=preload("res://scenery/fortress.gd")
static var compass_mesh:ArrayMesh
var setting:MeshInstance3D
var disc:MeshInstance3D
var outer:MeshInstance3D
var back:MeshInstance3D

func _compass()->ArrayMesh:
	if compass_mesh:return compass_mesh
	var h:=Hardware.new()
	const BRASS=Color("eeaf5800")
	const RIM=Color("ffbe5d6b")
	const ROSE=Color("f32a5273")
	h._st.begin(Mesh.PRIMITIVE_TRIANGLES)
	h._ring(.713,.037,-.006,Color("47133100"))
	h._ring(.692,.008,.019,RIM)
	h._ring(.858,.014,-.024,BRASS)
	for j in 12:
		var a:=j*TAU/12.
		h._petal(a,BRASS,.815,.012,.132,.057,.047)
		h._petal(a,ROSE if j%3 else RIM,.822,.056,.083,.039,.02)
		h._strip(.76,.012,a+.037,a+TAU/12.-.037,.036,16,RIM)
		for i in 7:
			var theta:=a+(i+1)*TAU/96.
			h._petal(theta,RIM if i==3 else BRASS,.831,0.,.046 if i==3 else .021,.01,.018)
	h._st.index()
	compass_mesh=h._st.commit()
	return compass_mesh

func _rim(tex:Texture2D,size:float,z:float)->MeshInstance3D:
	var mat:=ShaderMaterial.new()
	mat.shader=Source.RADIANCE
	mat.set_shader_parameter("disc",tex)
	mat.render_priority=2
	var plane:=QuadMesh.new()
	plane.size=Vector2.ONE*size*2.
	return Hardware.part(self,plane,Vector3.BACK*z,mat)

func build(stars:Texture2D,gold:Texture2D):
	setting=Hardware.part(self,_compass(),Vector3.ZERO,Hardware.finish)
	var curved:=QuadMesh.new()
	curved.size=Vector2.ONE*2.
	curved.subdivide_width=47
	curved.subdivide_depth=47
	var lacquer:=ShaderMaterial.new()
	lacquer.shader=preload("res://cinema/lacquer.gdshader")
	lacquer.render_priority=10
	lacquer.set_shader_parameter("emblem",ImageTexture.create_from_image(preload("res://cinema/eclipse.res")))
	disc=Hardware.part(self,curved,Vector3.ZERO,lacquer)
	disc.extra_cull_margin=.27
	outer=_rim(stars,1.39,-.092)
	back=_rim(gold,1.7,-.21)

func turn(center:Vector3,q:Basis,t:float,fold:float):
	var k:=smoothstep(2.43,3.32,t)
	visible=k>.001
	if not visible:return
	var flash:=4.*k*(1.-k)
	var s:=146.*(.12+.88*k+.058*flash+.072*smoothstep(3.4,4.3,t))*(1.+.32*fold)
	transform=Transform3D((q*Basis(Vector3.RIGHT,-.14)*Basis(Vector3.UP,-.14+.61*(1.-k))).scaled(Vector3.ONE*s),center)
	setting.basis=Basis.from_euler(Vector3(.18*cos(t*1.3),-.21*sin(t),.29*t+.38*k),EULER_ORDER_XYZ)
	disc.rotation.z=1.13-t*.54-1.02*k
	disc.material_override.set_shader_parameter("gain",k)
	outer.rotation.z=t*.48+.85*k
	outer.material_override.set_shader_parameter("tint",Vector3(1.,.178,.022)*2.8*.88*k)
	back.rotation.z=-t*.23-.7*k
	back.material_override.set_shader_parameter("tint",Vector3(1.,.015,.089)*2.8*.76*k)
