// Generated from src/ridge-falls.js by scenery/source/falls.mjs
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://scenery/valley_color.gdshaderinc"
uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform float moonlight;
uniform float time;
const float fade = 1.;
varying vec2 q;
varying vec3 data;
float grain(vec2 p) {
	return texture(rock,p).r;
}
void vertex() {
	vec3 seed=CUSTOM0.xyz;
	data=seed;
	q=UV;
	vec3 p=VERTEX;
	VERTEX=p;
}
vec4 water_color(float inverse_depth) {
	vec2 st=q;
	   st.x*=.81;
	   float dist=length(st);
	   if(dist>240.)return vec4(0.);
	   vec2 p=q/391.+data.y;
	   vec2 outflow=st/(dist+1.);
	   // Advect each curl in a bounded interval. Unbounded radial
	   // texture offsets would eventually smear out the foam in the pool.
	   float wave=grain(p*1.37+vec2(.013,-.021)*time);
	   float eddy=grain(p*3.2+wave*.51+vec2(.032,.024)*time);
	   float swirl=sin(.123*dist-2.3*time+wave*2.1);
	   float fizz=grain(p*9.6+eddy*.45-.034*swirl*outflow);
	   float d=dist+(wave-.47)*63.+(eddy-.46)*34.;
	   float phase=.155*d-3.1*time;
	   float res=1.-smoothstep(.74,3.14,fwidth(phase));
	   float ridges=.5+.5*cos(phase);
	   float crest=mix(.17,pow(ridges,7.),res)*(1.-smoothstep(49.,197.,dist));
	   crest*=smoothstep(.31,.59,.65*eddy+.35*fizz);
	   float foam=1.-smoothstep(21.,137.,d+(fizz-.49)*159.);
	   float sea=1.-smoothstep(105.,218.,d);
	   float strength=.27*sea+.59*foam+.41*crest;
	   vec3 c=mix(vec3(.016,.181,.217),vec3(.117,.405,.436),wave*wave*1.67);
	   c=mix(c,vec3(.87,.90,.96),foam*(.44+fizz*.83));
	   c+=vec3(.625,.52,.47)*crest*(.28+eddy);
	   if(moonlight>.5)c*=vec3(.119,.257,.416);
	   return vec4(c,fade*min(1.,strength)*(1.-smoothstep(168.,224.,dist)));
}
void fragment() {
	vec4 result=water_color(FRAGCOORD.w);
	if(result.a<.004)discard;
	ALBEDO=result.rgb;
	ALPHA=clamp(result.a,0.,1.);
	ALBEDO=valley_paint(ALBEDO);
}