shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
uniform vec3 pulse;
varying vec2 cursor;
varying float intensity;
void vertex(){
	vec4 seed=INSTANCE_CUSTOM;
	float age=pulse.x-((seed.x*6.-3.)*pulse.y+3.)*.252;
	float t=max(0.,age);
	float size;
	cursor=VERTEX.xy;
	vec3 p=vec3(0.);
	bool pool=(INSTANCE_ID%24)==0;
	if(pool){
		size=88.+t*23.;
		intensity=1.65*exp(-t*2.76);
	}else{
		float a=seed.y*6.283;
		float r=15.+t*(24.+45.*seed.z);
		p=vec3(cos(a)*r,(seed.w-.27)*r*1.77-24.*t*t,sin(a)*r);
		size=1.36+seed.z*3.1;
		intensity=5.2*smoothstep(0.,.11,t)*(1.-smoothstep(.4,1.42,t))*(.74+.26*sin(seed.y*16.+t*11.));
	}
	VERTEX=(MODELVIEW_MATRIX*vec4(p,1.)).xyz;
	intensity*=pulse.z*step(0.,age)*smoothstep(55.,170.,-VERTEX.z);
	VERTEX.xy+=cursor*size;
	if(pool)VERTEX.z+=min(22.,-VERTEX.z*.09);
}
void fragment(){
	float d=dot(cursor,cursor);
	float glow=.67*exp(-9.2*d)+1.77*exp(-61.*d);
	float rays=exp(-357.*abs(cursor.x*cursor.y))*.38*(1.-smoothstep(.02,.62,d));
	ALBEDO=vec3(1.,.46,.105)*(glow+rays)*intensity;
	ALPHA=1.;
}
