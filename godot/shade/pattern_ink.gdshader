shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
varying vec3 motif;

void vertex() {
	motif=INSTANCE_CUSTOM.xyz;
	VERTEX.z+=.135*cos(4.8*UV.y+motif.x)*UV.y;
	VERTEX.x+=.085*sin(2.9*UV.y+motif.x)*UV.y;
}

float line(float dist,float w){
	return 1.-smoothstep(w,w+.015,abs(dist));
}

void fragment(){
	vec2 p=UV*2.-1.;
	vec2 q=p*vec2(1.,2.45);
	float edge=max(abs(p.x),abs(p.y));
	float gilt=line(edge-.88,.017)+line(edge-.95,.01);
	float crest=line(length(q)-.63,.043)+line(length(q)-.48,.017);
	float bloom=line(length(q)-.28-.1*cos(atan(q.y,q.x)*5.),.049);
	float knot=line(abs(q.x)+abs(abs(q.y)-1.48)-.385,.065);
	float tassel=line(abs(q.x)-.18,.033)*smoothstep(.77,1.,abs(q.y));
	float fold=.5+.5*cos(p.x*4.-motif.x*.12);
	vec3 red=mix(vec3(.47,.004,.018),vec3(1.,.025,.07),.84*fold+.16*motif.y);
	vec3 ivory=vec3(1.28,1.13,.85);
	float seal=clamp(crest+bloom+knot+tassel,0.,1.);
	vec3 ink=mix(red,ivory,seal);
	ALBEDO=mix(ink,vec3(1.5,.75,.21),min(1.,gilt))*(.78+motif.y*.36);
	ALPHA=motif.z*(1.-smoothstep(.975,1.,edge));
}
