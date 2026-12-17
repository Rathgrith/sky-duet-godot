shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#include "res://vfx/billboard.gdshaderinc"

void fragment(){
	float rr=dot(q,q),r=sqrt(rr);
	if(rr>1. || depth<.32)discard;
	vec3 c=COLOR.rgb*energy;
	float a=COLOR.a;
	if(style<.5){
		c*=1.86;
		a*=max(0.,exp(-rr*5.8)-.003)+exp(-rr*29.)*.78;
	}else if(style<1.5){
		float edge=1.-smoothstep(.67,.81,r);
		float core=1.-smoothstep(.28,.54,r);
		float rim=1.-smoothstep(.55,.72,r);
		c=mix(c*.16,c*2.37,rim)+vec3(3.5)*core;
		a*=edge+.19*exp(-rr*3.7);
	}else if(style<3.5){
		float d=abs(q.x*q.y);
		float stars=exp(-d*152.)*pow(max(0.,1.-r),1.87);
		c=c*1.89+vec3(3.)*exp(-rr*28.);
		a*=stars+exp(-rr*13.);
	}else if(style<5.5){
		float d=abs(r-.837);
		a*=.75*exp(-d*37.)+.25*exp(-d*11.);
		c*=3.6;
	}else{
		vec2 uv=q*3.6+vec2(seed,moment*1.4);
		float n=fnoise(uv+1.12*fnoise(uv*1.33+seed));
		float f=r*.87+.61*n;
		float cell=1.-smoothstep(.37,.88,f);
		float core=1.-smoothstep(.18,.57,f);
		a*=(1.-smoothstep(.55,1.05,f))*(1.-smoothstep(.76,1.,r));
		c=mix(c*vec3(.59,.18,.12),c*1.28+vec3(.18,.053,.014),cell);
		c+=vec3(1.83,1.26,.61)*core;
	}
	if(a<.0002)discard;
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.)*contact(SCREEN_UV,INV_PROJECTION_MATRIX,textureLod(opaque_depth,SCREEN_UV,0.).r)*exp(-depth*.000088);
}
