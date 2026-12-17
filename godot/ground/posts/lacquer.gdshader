shader_type spatial;
render_mode cull_disabled, fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform float hit=0.;
uniform float intensity=1.;
uniform vec3 gain=vec3(1.);
uniform vec3 light_mix=vec3(1.);
uniform float moonlight=0.;
void fragment(){
	// Keep lit crests and walls on the same atmospheric profile as the ridge.
	float depth=max(0.,-VERTEX.z);
	if(depth<28. && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))>=smoothstep(7.,28.,depth))discard;
	float trans=exp(-depth*depth*.000000018);
	vec3 mist=mix(vec3(.169,.103,.173),vec3(.021,.014,.053),moonlight);
	vec3 pigment=COLOR.rgb*COLOR.rgb;
	vec3 light;
	if(COLOR.a>.21){
		ALBEDO=vec3(0.);
		light=pigment*((255.*COLOR.a-127.)/23.)*intensity*light_mix;
	}else{
		vec3 paint=pigment*gain;
		ALBEDO=paint*trans;
		METALLIC=.47;
		ROUGHNESS=.44;
		vec3 bounce=mix(vec3(.135,.18,.39),vec3(.019,.036,.087),moonlight);
		light=paint*bounce+vec3(1.9,1.6,1.3)*hit;
	}
	EMISSION=mix(mist,light,trans);
	ALBEDO=valley_paint(ALBEDO);
	EMISSION=valley_paint(EMISSION);
}
