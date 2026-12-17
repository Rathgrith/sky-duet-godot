shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 tint : source_color;
uniform float intensity;
void vertex() {
	vec4 p = MODELVIEW_MATRIX[3];
	p.xy += VERTEX.xy*length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX*p;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=length(p);
	float soft=pow(max(0.,1.-d),3.);
	float ray=exp(-dot(p*p,vec2(6.,218.)));
	ALBEDO=tint+vec3(.84,.48,.23)*soft;
	ALPHA=(soft+.14*ray)*intensity;
}
