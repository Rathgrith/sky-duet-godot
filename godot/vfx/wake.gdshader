shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://vfx/ribbon.gdshaderinc"

void fragment(){
	float band=abs(q.y);
	float core=1.-smoothstep(.0,.58,band);
	float veil=1.-smoothstep(.06,.99,band);
	ALBEDO=COLOR.rgb*(.79+.28*core);
	ALPHA=COLOR.a*(.48*core+.52*veil)*fade;
}
