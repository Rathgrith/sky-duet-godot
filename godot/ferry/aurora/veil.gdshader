shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform float travel;
uniform float strength;
uniform float pulse;
uniform float flank;
varying vec2 ribbon;
void vertex(){
	vec2 p=UV;
	float u=p.x;
	float y=p.y;
	float sway=.09*sin(11.*u+travel*1.46+flank)+.055*sin(24.*u-travel*1.51+flank);
	// Each half bows away from the dogfight. The colors stay attached to
	// physical folds when the player passes through or changes cameras.
	float width=1.+.17*sin(u*12.-travel);
	VERTEX.x=flank*(u+.1*y+.018*sin(24.*u+travel));
	VERTEX.y=.1+.48*u+sway+(.72-y)*width+.055*sin(14.*u+travel*2.)*y;
	VERTEX.z=-.14+.135*sin(17.*u+travel)+.074*sin(36.*u-travel*2.)-.42*u;
	ribbon=p;
}
void fragment(){
	float x=ribbon.x;
	float height=.86-ribbon.y;
	float wind=x+.021*cos(x*14.+travel*1.45)+.007*sin(x*27.-travel);
	float strand=.5+.5*sin(wind*117.+travel*1.13)*sin(wind*57.-travel*1.4);
	float filaments=.35+.31*cos(wind*221.-travel*1.36)+.24*sin(wind*94.+travel*.86);
	float band=.51+.32*cos(33.*wind+travel+flank)+.17*sin(22.*wind-travel);
	float hem=abs(height);
	float low=smoothstep(-.066,.013,height);
	float high=1.-smoothstep(.06,.84+.11*band,height);
	float edge=smoothstep(.0,.17,x)*(1.-smoothstep(.61,1.,x));
	float sparkle=exp(-hem*58.)+exp(-abs(hem-.071)*97.)*.17;
	float glow=low*high*high*(.20+.53*strand+.35*filaments)*(.45+.8*band);
	vec3 jade=vec3(.042,1.93,1.12);
	vec3 lilac=vec3(.69,.13,2.34);
	vec3 ion=vec3(.16,.84,1.99);
	vec3 base=mix(jade,lilac,.5+.5*flank);
	vec3 mist=mix(base,ion,smoothstep(.01,.21,height));
	mist=mix(mist,flank<.0 ? lilac : jade,smoothstep(.26,.69,height));
	ALBEDO=mist*glow+base*sparkle*(.4+.6*strand)+vec3(.56,.83,.99)*sparkle*pow(band,5.);
	ALPHA=clamp(strength*edge*(.69+.45*pulse),.0,1.);
}
