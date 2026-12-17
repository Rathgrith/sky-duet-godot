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
	float kind=seed.z;
	 float rate=kind>5.5?.79:kind>4.5?.36:kind>2.5?.47:.193;
	 float t=fract(time*(rate+fract(seed.x*4.15)*.136)+seed.x);
	 float bias=fract(seed.x*97.)*2.-1.;
	 float rise=.63+fract(seed.x*3.);
	 float radius=seed.y*(.42+.68*t);
	 float aspect=.84,alpha=.367;
	 vec2 spread=UV;
	 if(kind<.5){
	   p+=vec3(t*bias*24.,52.-t*92.,t*45.-20.);
	 }else if(kind<1.5){
	   p.x+=(21.+bias*79.)*t;
	   p.y+=(156.-62.*t)*t*rise;
	   p.z+=bias*54.*t;
	 }else if(kind<2.5){
	   // Low wind rolls a broad veil away from the impact line.
	   p+=vec3((55.+bias*105.)*t,(88.-53.*t)*t*rise,99.*t);
	   aspect=.51;
	   alpha=.48;
	 }else if(kind<3.5){
	   // A rim of aerated water rides the forward edge into the fall.
	   p+=vec3(16.*bias*t,8.-59.*t*t,61.*t);
	   aspect=1.29;
	   alpha=.39;
	 }else if(kind<4.5){
	   p+=vec3(22.*t*bias,(39.-53.*t)*t*rise,58.*t);
	   aspect=.78;
	   alpha=.43;
	 }else{
	   float base=1.-step(5.5,kind);
	   float dx=bias*(37.+92.*base);
	   float dy=(39.+104.*base)*rise;
	   float dz=47.+94.*base*fract(64.*seed.x);
	   p+=vec3(dx,dy*(1.-t),dz)*t;
	   // Stretch along the projected velocity, including a banked camera.
	   vec2 speed=(mat3(MODELVIEW_MATRIX)*vec3(dx,dy*(1.-2.*t),dz)).xy;
	   float len=length(speed);
	   vec2 along=len>.001?speed/len:vec2(0.,1.);
	   spread=UV.x*vec2(along.y,-along.x)+UV.y*along*(1.+len*.011);
	   radius=seed.y;
	   aspect=1.;
	   alpha=-1.;
	 }
	 float range=-(MODELVIEW_MATRIX*vec4(p,1.)).z;
	 p+=vec3(spread*vec2(radius,radius*aspect),0.)*mat3(MODELVIEW_MATRIX);
	 data.y=t;
	 data.z=alpha*smoothstep(max(2.,.49*radius),max(8.,1.96*radius),range);
	 if(kind>4.5){
	   data.z*=1.-smoothstep(640.*radius,2240.*radius,range);
	 }
	VERTEX=p;
}
vec4 water_color(float inverse_depth) {
	float r=dot(q,q);
	  if(r>=1.)return vec4(0.);
	  float t=data.y;
	  if(data.z<0.){
	    float alpha=-.75*data.z*sin(3.14159*t)*(1.-r)*(1.-r);
	    vec3 flash=mix(vec3(1.47,1.31,1.16),vec3(.48,.86,1.1),moonlight);
	    return vec4(flash,fade*alpha);
	  }
	  vec2 v=q*.19+data.x-t*vec2(.05,.12);
	  float noise=grain(v);
	  float wisps=grain(v*3.4+.3*noise);
	  float d=noise*.6+wisps*.4;
	  float density=smoothstep(.21,.61,d-.34*r);
	  float a=data.z*sin(3.14159*t)*density*(1.-r);
	  float gleam=smoothstep(.39,.698,d+.072*q.y);
	  vec3 cloud=mix(vec3(.24,.42,.55),vec3(1.17,.91,.812),gleam);
	  if(moonlight>.5)cloud=mix(vec3(.044,.093,.201),vec3(.23,.457,.581),gleam);
	  return vec4(cloud,a*fade);
}
void fragment() {
	vec4 result=water_color(FRAGCOORD.w);
	if(result.a<.004)discard;
	ALBEDO=result.rgb;
	ALPHA=clamp(result.a,0.,1.);
	ALBEDO=valley_paint(ALBEDO);
}