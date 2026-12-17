shader_type spatial;
render_mode cull_disabled;
#include "res://hangar/insignia.gdshaderinc"
varying vec3 plan;
void vertex() { plan = VERTEX; }
void fragment() {
	vec3 c = insignia(plan,smoothstep(.76,1.32,plan.y)*smoothstep(2.,3.,plan.z));
	ALBEDO=c;
	METALLIC=.24;
	ROUGHNESS=.58;
	EMISSION=.094*c;
}
