shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#include "res://vfx/ribbon.gdshaderinc"

void fragment(){
	float band = abs(q.y);
	float shape = .73*(1.-smoothstep(.0,.93,band))+.27*(1.-smoothstep(.0,.34,band));
	ALBEDO = COLOR.rgb * power;
	ALPHA = COLOR.a * shape * fade;
}
