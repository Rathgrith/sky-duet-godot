shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform bool amber;
uniform float intensity;
void fragment(){
	float u=abs(UV.x);
	float v=1.-UV.y;
	float band=1.-smoothstep(.03,.92,u);
	float hairline=1.-smoothstep(.0,.16,u);
	vec3 a=amber?vec3(1.,.47,.065):vec3(1.,.038,.173);
	vec3 b=amber?vec3(1.,.93,.50):vec3(1.,.51,.55);
	ALBEDO=mix(a,b,hairline);
	ALPHA=(.49*band+.45*hairline)*v*v*intensity;
}
