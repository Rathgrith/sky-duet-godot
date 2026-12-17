shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#include "res://vfx/ribbon.gdshaderinc"

void fragment(){
	float band=abs(q.y);
	float outer=1.-smoothstep(.0,.98,band);
	float hot=1.-smoothstep(.0,.34,band);
	ALBEDO=power*COLOR.rgb+vec3(.39,.23,.11)*hot;
	ALPHA=COLOR.a*(outer*.73+.27*hot)*fade;
}
