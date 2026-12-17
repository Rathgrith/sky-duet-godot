shader_type spatial;
uniform sampler2D print_map : source_color, filter_linear_mipmap_anisotropic;
uniform float roll;
uniform float span;
uniform float clock;
uniform float lift;
uniform float pilot;
uniform vec3 stations;
varying vec2 deck;
void vertex(){
	deck = VERTEX.xz-vec2(0.,43.5);
}
float halo(vec2 p,vec2 r) {
	vec2 dist=p/r;
	return exp(-dot(dist,dist));
}
void fragment(){
	vec4 paint = texture(print_map,(deck+vec2(18.,139.))/vec2(36.,191.));
	vec2 px = max(fwidth(deck),vec2(.0001));
	vec2 seams = (fract((deck+vec2(0.,145.))/vec2(3.,4.)+.5)-.5)*vec2(3.,4.);
	vec2 bevel = (1.-smoothstep(vec2(.007),vec2(.089),abs(seams)))*(1.-smoothstep(vec2(.04),vec2(.16),px));
	vec2 slope = -.184*sign(seams)*bevel;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
	float x=abs(deck.x);
	vec3 tint=mix(vec3(.32,.91,1.21),vec3(1.26,.69,.18),pilot);
	float pos=deck.y+roll;
	// The contact patch is locked to the three actual wheel stations.
	float contact=halo(vec2(x-stations.x,pos-stations.z),vec2(.44,.85));
	contact+=halo(vec2(x,pos+stations.y),vec2(.41,.79));
	float shade=.51*halo(vec2(x,pos),vec2(1.82,8.65)*span);
	shade+=.52*halo(vec2(x,pos-x*.47),vec2(5.1,1.84)*span);
	shade=(1.-smoothstep(.04,5.,lift))*clamp(shade+.83*contact,0.,.93);
	ALBEDO=paint.rgb*mix(.42,1.,paint.a)*(1.-shade);
	METALLIC=.31;
	ROUGHNESS=.54+.15*paint.r;
	vec3 light=vec3(0.);
	if (x<1.8) {
		float centre=clamp(8.*floor((-deck.y-7.)/8.+.5)+7.,7.,135.);
		vec2 uv=abs(vec2(x-.68,deck.y+centre));
		float lead=(clock-3.01)*225.-centre;
		float intensity=smoothstep(-10.,8.,lead)*smoothstep(-8.,4.,centre-roll);
		intensity*=1.48+1.64*(1.-smoothstep(2.,31.,abs(lead-8.)));
		vec2 lens=1.-smoothstep(vec2(.103,.53)-.5*px,vec2(.103,.53)+.5*px,uv);
		light=tint*intensity*(lens.x*lens.y+.17*halo(uv,vec2(.29,.89)));
	} else {
		float slot=clamp(floor((deck.y+135.71)/5.+.5),0.,35.);
		float pulse=.54+5.6*exp(-1.6*pow(abs(mod(slot+clock*15.+roll*.115,9.)-1.88),2.));
		vec2 pool=vec2(x-8.365,max(0.,abs(deck.y+135.71-5.*slot)-.72));
		vec2 lens=1.-smoothstep(vec2(.087,.05)-.5*px,vec2(.087,.05)+.5*px,abs(pool));
		light=tint*pulse*(lens.x*lens.y+.16*halo(pool,vec2(.32,.43)));
	}
	EMISSION=light+paint.rgb*.037;
}
