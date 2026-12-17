shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://vfx/billboard.gdshaderinc"

void fragment(){
	if(depth<.32) discard;
	float rr=dot(q,q), r=sqrt(rr);
	vec3 c=COLOR.rgb;
	float a=COLOR.a;
	if(style<1.5){
		float edge=1.-smoothstep(.67,.81,r);
		float core=1.-smoothstep(.28,.54,r);
		float rim=1.-smoothstep(.55,.72,r);
		c=mix(c*.16,c*2.37,rim)+vec3(3.5)*core;
		a*=edge+.19*exp(-rr*3.7);
	}else if(style<6.5){
		a*=1.-smoothstep(.76,.88,abs(q.x)+abs(q.y*.84));
		c*=2.3;
	}else{
		float l=.54+.32*cos(atan(q.y,q.x)*5.);
		a*=1.-smoothstep(l-.11,l+.09,r);
		c=c*2.13+vec3(2.5)*(1.-smoothstep(.1,.47,r));
	}
	if(a<.006)discard;
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.);
}
