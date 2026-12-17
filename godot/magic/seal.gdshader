shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 tint : source_color;
uniform float intensity;
uniform sampler2D lines : filter_linear_mipmap_anisotropic;
void fragment(){
	ALBEDO=tint*2.8;
	ALPHA=texture(lines,UV).a*intensity;
}
