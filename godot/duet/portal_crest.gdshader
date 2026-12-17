shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D crest : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float opacity;
void fragment(){
	vec4 mark = texture(crest, UV, -.34);
	// Preserve the colour of narrow ink lines under the mobile ACES curve.
	float pigment = clamp((mark.r-mark.b)*1.24,0.,1.);
	vec3 color = mix(mark.rgb,pow(mark.rgb,vec3(1.,1.17,1.34)),pigment);
	ALBEDO = color * vec3(2.15,1.92,1.91);
	ALPHA = mark.a * opacity;
}
