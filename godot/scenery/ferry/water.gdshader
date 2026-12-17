shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D ocean : filter_linear_mipmap, repeat_enable;
uniform sampler3D detail : filter_linear, repeat_enable;
uniform vec3 sun;
uniform float wind;
#include "res://scenery/ferry/borealis.gdshaderinc"
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 delta=pos-CAMERA_POSITION_WORLD;
	float range=length(delta);
	vec3 v=normalize(delta);
	vec2 p=pos.xz;
	vec4 swell=texture(ocean,p*.00052+wind*vec2(.00037,-.0011));
	vec4 roll=texture(ocean,p*.00164+.016*swell.rg+wind*vec2(-.002,.0037));
	vec4 wave=texture(ocean,p*.00632+.019*roll.gb+wind*vec2(.0062,-.021));
	vec4 fine=texture(ocean,p*.063+.014*wave.rg+wind*vec2(.034,.13));
	vec2 slope=(swell.rg-.5)*.088+(roll.rg-.5)*.14+(wave.rg-.5)*.19+(fine.rg-.5)*.22;
	vec3 n=normalize(vec3(slope.x,1.,slope.y));
	vec3 rd=reflect(v,n);
	float mu=clamp(dot(rd,sun),.0,1.);
	float fresnel=pow(1.-max(.0,-v.y),3.);
	vec3 emission=borealis(rd,wind,.019);
	float shine=pow(mu,109.)*.107+pow(mu,516.)*.43+pow(mu,1256.)*1.33;
	vec3 deep=mix(vec3(.002,.006,.016),vec3(.003,.027,.044),swell.a)*(.39+roll.b+.4*wave.r);
	vec3 sea=deep+polar_air(rd.y)*(.16+.39*fresnel);
	sea+=emission*(.26+.47*fresnel)*(.62+.58*roll.r);
	sea+=vec3(.48,.73,1.)*shine*(.53+wave.b);
	float crest=smoothstep(.674,.808,swell.b*.38+roll.b*.34+wave.b*.28);
	sea+=vec3(.041,.082,.137)*crest*smoothstep(.36,.81,fine.r);
	ALBEDO=mix(sea,vec3(.014,.04,.085),smoothstep(5800.,26000.,range)*.79);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO=pow(max(vec3(0.),ALBEDO),vec3(1./2.2));
	#endif
}
