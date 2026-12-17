extends Node3D
## The three rest frames are authored in the local space of the original prop.
const PARTS=[preload("res://duet/staff.res"),preload("res://duet/sheaf.res"),preload("res://duet/charm.res")]
static var surfaces: Array[ShaderMaterial]=[]
var sheaf:MeshInstance3D
var pendant:MeshInstance3D
var wind:=0.

func _init():
	if surfaces.is_empty():
		var shader:=Shader.new()
		shader.code="""
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 finish;
void fragment(){
	vec3 ink=2.*COLOR.rgb;
	float lamp=finish.z;
	ALBEDO=ink*(1.-lamp);
	EMISSION=ink*(lamp+.08);
	ROUGHNESS=finish.x;
	METALLIC=finish.y;
}
"""
		for coat in [Vector3(.4,.32,0.),Vector3(.73,.04,0.),Vector3(.44,.47,0.),Vector3(1.,0.,1.)]:
			var m:=ShaderMaterial.new()
			m.shader=shader
			m.set_shader_parameter("finish",coat)
			surfaces.append(m)
	name="Stargazer"
	for i in 3:
		var part:=MeshInstance3D.new()
		part.name=["Shaft","Sorghum","Comet"][i]
		part.mesh=PARTS[i]
		part.set_surface_override_material(0,surfaces[i])
		if part.mesh.get_surface_count()>1: part.set_surface_override_material(1,surfaces[3])
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		if i==1: sheaf=part
		if i==2: pendant=part
	sheaf.position=Vector3(0,.014,.54)
	pendant.position=Vector3(0,-.035,-1.145)
	position=Vector3(0,-.28,.114)
	flutter(0.,0.)

func flutter(t:float,intensity:float):
	wind=clampf(intensity,0.,1.)
	sheaf.basis=Basis.from_euler(Vector3(.032*wind-(.013+.016*wind)*sin(t*5.6),(.012+.013*wind)*cos(t*4.2+.31),0),EULER_ORDER_XYZ)
	pendant.basis=Basis.from_euler(Vector3(-.1-.72*wind+.09*sin(t*5.27),.79+.39*sin(t*3.55),.13*sin(t*4.7)),EULER_ORDER_XYZ)
