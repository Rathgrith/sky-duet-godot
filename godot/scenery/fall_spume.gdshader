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
	p.y+=sin(10.*time+seed.x+UV.y*12.)*seed.z*.067*UV.y;
	VERTEX=p;
}
vec4 water_color(float inverse_depth) {
	float t=q.y;
	  vec2 uv=vec2(q.x*.21,(t-time*.86)*.33)+data.x;
	  float trail=grain(uv);
	  float droplets=grain(uv*2.4);
	  float b=.51*trail+.49*droplets;
	  float edge=smoothstep(.0,.28,q.x)*(1.-smoothstep(.72,1.,q.x));
	  float brow=1.-step(0.,data.z);
	  float a=smoothstep(.416,.632,b+.049*edge-.096*t+.025*brow);
	  a*=smoothstep(0.,.22*brow+.02,t);
	  vec3 tint=mix(vec3(.31,.597,.83),vec3(1.47,1.16,1.03),b*b*1.94);
	  if(moonlight>.5)tint*=vec3(.17,.336,.462);
	  return vec4(tint,fade*a*edge*data.y*(1.-t)*.59);
}
void fragment() {
	vec4 result=water_color(FRAGCOORD.w);
	if(result.a<.004)discard;
	ALBEDO=result.rgb;
	ALPHA=clamp(result.a,0.,1.);
	ALBEDO=valley_paint(ALBEDO);
}