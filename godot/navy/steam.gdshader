shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D spray : repeat_enable, filter_linear_mipmap;
uniform vec4 sortie[2];
uniform float moment;
uniform float night;
varying vec2 drift;
varying float density;
void vertex(){
	vec4 jet=sortie[int(VERTEX.x)];
	int i=int(VERTEX.y);
	float k=(VERTEX.y+.5)/32.;
	float phase=6.283*float((17*i+13*int(VERTEX.x))%43)/43.+moment*2.73;
	float z=jet.z+13.+k*73.;
	float x=jet.x+VERTEX.z*(1.36+k*7.1+k*2.3*sin(phase));
	float h=26.54+k*(2.05+sin(phase*.83));
	vec4 p=MODELVIEW_MATRIX*vec4(x,h,z,1.);
	float scale=(1.12+sqrt(k)*5.7)*(1.+.22*cos(phase));
	float mask=1.-smoothstep(27.,48.,jet.y);
	float opacity=jet.w*mask*(1.-smoothstep(127.,164.,z))*smoothstep(-169.,-144.,z);
	density=opacity*(1.-smoothstep(.17,1.,k))*.27;
	p.xy+=UV*vec2(scale,scale*.59)*step(.001,density);
	drift=vec2(phase,k);
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	vec2 uv=UV*.033+vec2(drift.x*.018,drift.y);
	float gas=.65*texture(spray,uv).x+.35*texture(spray,uv*2.87).g;
	float falloff=1.-smoothstep(.0,1.,dot(UV,UV));
	vec3 tint=mix(vec3(.63,.77,.87),vec3(.107,.182,.34),night);
	ALBEDO=tint+vec3(1.65,.36,.061)*exp2(-drift.y*12.);
	ALPHA=density*falloff*smoothstep(.19,.78,gas);
}
