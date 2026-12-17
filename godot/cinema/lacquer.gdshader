shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded, fog_disabled;
uniform sampler2D emblem : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gain;
void vertex(){
	VERTEX.z=.27*sqrt(max(0.,1.-dot(VERTEX.xy,VERTEX.xy)*2.28));
}
void fragment(){
	vec4 ink=texture(emblem,UV);
	ALBEDO=ink.rgb*vec3(1.57,1.27,1.2);
	ALPHA=ink.a*gain;
}
