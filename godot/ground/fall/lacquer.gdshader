shader_type spatial;
render_mode cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"

uniform vec3 gain = vec3(1.);
uniform vec3 light_mix = vec3(1.);
uniform float impact = 0.;
uniform float plaza = 0.;
uniform float burn = 0.;
varying vec3 pigment;
varying vec3 site;
void vertex(){
	pigment=COLOR.rgb*COLOR.rgb;
	site=VERTEX;
}
float grain(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec3 paint=pigment;
	float shine=smoothstep(.045,.27,paint.r-1.35*paint.b);
	if(plaza>0.&&site.y>1.97&&site.y<2.05&&length(site.xz)<.914*plaza&&COLOR.a<.1){
		vec2 p=site.xz;
		vec2 tile=(p+plaza)/vec2(20.,10.);
		tile.x+=.5*mod(floor(tile.y),2.);
		vec2 d=(.5-abs(fract(tile)-.5))*vec2(20.,10.);
		float aa=max(.12,length(fwidth(p)));
		float joint=smoothstep(.21,.5+aa,min(d.x,d.y));
		paint=vec3(.247,.227,.254)*mix(.54,1.,mix(joint,.91,smoothstep(.8,5.,aa)));
		vec2 uv=p/plaza;
		float r=length(uv);
		paint*=.11+.89*smoothstep(.04,.82,r);
		float a=atan(p.x,p.y+.001);
		float lamp=length(p-.87*plaza*vec2(sin(round(a*2.54648)*.392699),cos(round(a*2.54648)*.392699)));
		paint+=vec3(.72,.125,.016)*(1.-smoothstep(.0,18.,lamp));
		float f=grain(floor(p));
		float soot=1.-smoothstep(.38,.9,r+.64*(grain(floor(uv*37.))-.5)+.36*(f-.5));
		float wave=1.-smoothstep(burn-.14,burn,r+.11*(f-.5));
		paint=mix(paint,vec3(.31,.29,.35)*min(dot(paint,vec3(.21,.72,.07)),.19)*(1.-.84*soot),wave);
	}
	ALBEDO=paint*gain;
	ROUGHNESS=.7-.26*shine;
	METALLIC=.23+.28*shine;
	EMISSION=paint*impact*vec3(2.1,1.1,.83);
	if(COLOR.a>.21){
		ALBEDO=vec3(0.);
		EMISSION=paint*max(1.,(COLOR.a*255.-127.)/23.)*light_mix;
	}
	ALBEDO=valley_paint(ALBEDO);
	EMISSION=valley_paint(EMISSION);
}
