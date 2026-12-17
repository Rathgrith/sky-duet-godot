shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
uniform vec4 state;
uniform bool reversed;
uniform vec3 arrival;
varying vec2 map;
varying vec3 rim;
varying float seed;
varying float opening;

mat2 spin(float a) {
	return mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a)));
}

void vertex(){
	float t=state.x;
	float f=state.w;
	seed=COLOR.a;
	map=VERTEX.xy/vec2(330.,235.);
	rim=COLOR.rgb;
	vec3 pivot=vec3(UV2,0.);
	float lag=seed*.17+.21*length(UV2/vec2(330.,235.));
	float spread=1.-smoothstep(lag,lag+.6,state.y);
	opening=1.-spread;
	vec3 rel=VERTEX-pivot;
	float r=seed*2.-1.;
	float curl=spread*(.4+r*.8)+f*(1.+1.25*r);
	rel.xy=spin(.5*r*curl)*rel.xy;
	rel.yz=spin(curl*1.8)*rel.yz;
	rel.xz=spin(curl*2.34)*rel.xz;
	pivot.z+=spread*88.*sin(seed*17.+t);
	pivot.xy*=1.+spread*.08;
	float jump=smoothstep(0.,.42,f);
	if(reversed){
		float trip=smoothstep(.07+seed*.16,.86+seed*.14,f);
		pivot.xy=spin(r*jump)*pivot.xy*(1.+jump*.54);
		pivot.z+=jump*87.*r;
		pivot=mix(pivot,arrival,trip);
		rel*=1.-.68*trip;
	} else {
		pivot.xy*=1.+f*.54;
		pivot.y-=f*f*100.;
		pivot.z+=f*r*159.;
	}
	VERTEX=pivot+rel*(1.-spread*.4);
}

void fragment(){
	float t=state.x;
	float f=state.w;
	float r=length(map);
	float dist=min(min(rim.r,rim.g),rim.b);
	float width=max(.005,fwidth(dist));
	float edge=1.-smoothstep(.003,.012+width*.9,dist);
	float glint=pow(.5+.5*cos(map.y*7.+map.x*5.+seed*5.-t*1.94),5.);
	float scale=clamp(.85-r*.4+seed*.31,.0,1.);
	float active=smoothstep(.21,.96,state.y);
	float reverse=reversed?1.:state.z*(1.-smoothstep(state.z+.03,state.z+.26,r));
	vec3 cold=mix(vec3(.014,.018,.103),vec3(.07,.22,.38),seed);
	vec3 hot=mix(vec3(.073,.004,.061),vec3(.86,.018,.044),seed);
	vec3 deep=mix(cold,hot,.18+.7*active);
	vec3 tip=mix(vec3(1.,.18,.042),vec3(1.34,.095,.062),active);
	deep=mix(deep,vec3(.003,.18,.41),reverse);
	tip=mix(tip,vec3(.024,.89,1.53),reverse);
	float caustic=.5+.5*sin(17.*r+.6*seed-3.4*t);
	vec3 ink=deep*(.7+.45*caustic)+tip*(glint*.6+.23*scale);
	float fire=smoothstep(.02,.18,f);
	vec3 bevel=mix(tip,vec3(1.5,1.16,.73),glint*.78+.22);
	ALBEDO=mix(ink,bevel,clamp(edge+.22*glint+fire*.41,0.,1.));
	float opacity=(.18+.58*active+.2*opening)*(.99-.28*r)+.52*edge+.1*glint;
	float near=smoothstep(20.,225.,length(VERTEX));
	ALPHA=clamp(opacity,0.,.96)*smoothstep(0.,.21,state.x+.06)*near*(1.-smoothstep(reversed?.61:.06,.995,f));
}
