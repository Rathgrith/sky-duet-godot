shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
uniform float night = 0.;
void fragment(){
	vec2 q=UV;
	float flow=texture(field,vec2(q.x*1.9,q.y*.27-TIME*.157)).r;
	float foam=texture(field,vec2(q.x*.61,q.y*.65-TIME*.214)).r;
	float stream=texture(field,vec2(q.x*3.53,q.y*.42-TIME*.21)).r;
	float edge=1.-smoothstep(.31,.49,abs(q.x-.5)+(flow-.5)*.246);
	vec3 light=mix(vec3(.357,.597,.862),vec3(1.224,1.49,1.72),smoothstep(.26,.72,flow+.13*stream));
	ALBEDO=light*mix(vec3(1.),vec3(.135,.32,.54),night);
	ALPHA=smoothstep(.001,.088,q.y)*(1.-smoothstep(.77,1.,q.y))*edge*(.7+.3*foam);
}
