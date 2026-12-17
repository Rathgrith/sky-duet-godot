shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, cull_disabled;
uniform float night;
varying vec2 q;
varying vec4 shine;
void vertex(){
	vec4 p=MODELVIEW_MATRIX[3];
	float d=-p.z;
	float value=INSTANCE_CUSTOM.x;
	float strength=abs(value);
	float reach=smoothstep(6.,54.,d)*(1.-smoothstep(2080.,6700.,d));
	float glass=step(value,0.);
	float r=mix(13.5*strength+.006*d,10.5*min(1.24,strength)+.0042*d,glass);
	p.xy+=VERTEX.xy*r;
	p.z+=min(4.2,strength*3.);
	q=VERTEX.xy;
	vec3 flame=mix(vec3(1.9,.415,.094),vec3(1.75,.75,.24),smoothstep(.76,1.25,strength));
	shine=vec4(mix(flame,vec3(1.83,.81,.26),glass),
		reach*mix(.09,1.,night)*min(1.15,strength)*mix(.74,.32,glass));
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	float r=dot(q,q);
	float core=exp(-r*290.);
	float fall=exp(-r*11.)*.25+exp(-r*52.)*.28;
	ALBEDO=shine.rgb+vec3(.58,.64,.27)*core;
	ALPHA=shine.a*(fall+2.25*core);
}
