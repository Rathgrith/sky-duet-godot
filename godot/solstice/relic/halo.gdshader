shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
// The gold setting is an actual screen-facing particle around the gem, not
// a map marker. A thin umber edge keeps its facets readable against sand.
varying vec2 uv;
varying float far_;
varying float alpha;
varying float pulse;
void vertex(){
	vec4 eye=VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.);
	uv=VERTEX.xy;
	far_=smoothstep(1400.,7400.,-eye.z);
	float radius=MODEL_MATRIX[0].x;
	eye.xy+=uv*radius;
	alpha=COLOR.a*smoothstep(20.,110.,-eye.z)*(1.-smoothstep(15300.,20700.,-eye.z));
	pulse=INSTANCE_CUSTOM.x;
	POSITION=PROJECTION_MATRIX*eye;
}
void fragment(){
	vec2 p=abs(uv);
	float r=length(p);
	if(r>=1.)discard;
	float d=p.x+p.y*.693;
	float width=.008+far_*.018;
	float edge=abs(d-.532);
	float band=1.-smoothstep(width,width+.010,edge);
	float outline=1.-smoothstep(width+.018,width+.036,edge);
	float bevel=exp(-abs(d-.48)*13.);
	float flare=exp(-85.*p.x-1.61*p.y)*p.y;
	float ray=exp(-127.*p.y-2.7*p.x)*p.x;
	float opacity=outline*.8+bevel*.39;
	vec3 pigment=mix(vec3(2.2,1.04,.052),vec3(3.25,2.86,1.22),smoothstep(.22,.71,p.y));
	vec3 light=pigment*(band*(.67+.35*pulse)+.19*bevel);
	light+=vec3(1.82,.72,.024)*(ray+flare)*1.29;
	float smooth_edge=alpha*(1.-smoothstep(.84,.99,r));
	if(OUTPUT_IS_SRGB)light=sqrt(max(light,vec3(.0)));
	ALBEDO=light*smooth_edge;
	ALPHA=clamp(opacity*smooth_edge,.0,.98);
}
