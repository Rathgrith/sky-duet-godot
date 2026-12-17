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
	// Low-pass displacement at the grid scale. The faster eddies
	// live in the colour field and cannot kink a narrow ribbon.
	float t=q.y;
	float drift=textureLod(rock,vec2(data.y*.7+data.x,t*.51-time*.053),2.04).r-.48;
	float gust=textureLod(rock,vec2(VERTEX.x*.0019,t*.52-time*.051),2.67).r-.47;
	float drag=smoothstep(.17,.94,t);
	p.x+=drift*(9.+t*41.)+drag*gust*57.;
	p.y+=drift*(5.+t*12.);
	p.z+=drift*(5.+t*38.)+drag*gust*32.;
	VERTEX=p;
}
vec4 water_color(float inverse_depth) {
	float t=q.y, s=data.y;
	 float col=s+data.x;
	 float v=t-time*.109;
	 float wiggle=grain(vec2(.32*col,v*.31))-.46;
	 float bank=grain(vec2(.78*col+wiggle*.04,t*.11));
	 float fall=smoothstep(.03,.91,t);
	 float w=col+wiggle*(.042+.165*t);
	 // Rounded heads and fine tails share a moving phase. Foaming
	 // eddies are short at the lip and stretch as the sheet accelerates.
	 float pocket=grain(vec2(w*.71,v*1.38+bank*.31));
	 float fold=grain(vec2(w*1.29,v*3.16+.31*pocket+wiggle*.22));
	 w+=(pocket-.47)*(.062+fall*.19);
	 float plait=grain(vec2(w*1.83,v*.714));
	 float spume=grain(vec2(w*3.68,v*2.2+plait*.14));
	 float bubbles=grain(vec2(w*6.76,v*5.7+wiggle*.21));
	 float billow=grain(vec2(w*.68,t*.75-time*.059));
	 float churn=.6*pocket+.4*fold;
	 float tuft=.21*bank+.24*plait+.17*spume+.12*bubbles+.18*billow+.08*fold;
	 float thickness=1.-smoothstep(.34,1.,abs(q.x*2.-1.)+(.49-tuft)*2.2+(.47-churn)*(.64+.37*fall));
	 thickness*=1.-smoothstep(.92,1.,abs(q.x*2.-1.));
	 float core=step(.98,data.z);
	 float depth=smoothstep(.296,.611,tuft+.047*core-.023*t);
	 float tongues=grain(vec2(s*.44+.04*wiggle,t*.046));
	 float channel=smoothstep(.185,.56,tongues-.085*abs(s)+.033*plait);
	 float drift=fall*(.38+.62*smoothstep(.29,.55,abs(s)));
	 float shreds=mix(1.,smoothstep(.32,.61,tuft+.45*(billow-.47)+.38*(churn-.47)),drift);
	 float a=thickness*(.12+.86*depth)*data.z*mix(.27,1.,channel)*shreds*smoothstep(-.031,.032,t);
	 float wisps=smoothstep(.31,.57,abs(s))*smoothstep(.11,.61,t);
	 float beads=smoothstep(.37,.65,.76*churn+.24*plait);
	 a*=mix(1.,.058+.942*beads,wisps);
	 // The river writes depth. Carry the curtain through the waterline
	 // so low views cannot see a gap between the mist and the pool.
	 if(a<.005)return vec4(0.);
	 vec3 deep=vec3(.023,.155,.24);
	 vec3 cool=vec3(.127,.345,.492);
	 vec3 light=vec3(.893,.966,1.022);
	 float lather=smoothstep(.388,.665,tuft+.022*(1.-core)+.041*t+.029*sin(t*3.14159)+.24*(tongues-.495));
	 float crest=1.-smoothstep(.044,.234,t);
	 float froth=smoothstep(.41,.68,.56*churn+.44*spume);
	 lather=clamp(lather+.39*(churn-.5)+.18*crest*froth,.0,1.);
	 vec3 water=mix(deep,cool,lather);
	 water=mix(water,light,lather*lather);
	 float lightSide=smoothstep(-.45,.47,s+bank-.48);
	 water*=mix(vec3(.49,.56,.78),vec3(1.22,.977,.817),lightSide);
	 water+=vec3(1.53,.94,.68)*smoothstep(.563,.76,.61*bubbles+.39*spume)*lather;
	 water=mix(water,vec3(.211,.158,.259),min(.58,.000089/inverse_depth));
	 if(moonlight>.5){
	   float moon=smoothstep(.31,.82,lather+.23*(fold-.44));
	   water*=mix(vec3(.045,.146,.29),vec3(.146,.312,.474),moon);
	   water+=vec3(.037,.155,.175)*moon*froth*(.49+.51*fall);
	 }
	 return vec4(water,a*fade);
}
void fragment() {
	vec4 result=water_color(FRAGCOORD.w);
	if(result.a<.004)discard;
	ALBEDO=result.rgb;
	ALPHA=clamp(result.a,0.,1.);
	ALBEDO=valley_paint(ALBEDO);
}