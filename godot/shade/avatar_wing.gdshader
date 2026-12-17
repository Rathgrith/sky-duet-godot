shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform bool amber;
uniform vec2 cue;

float line(float v,float w,float aa){
	return 1.-smoothstep(w,w+aa,abs(v));
}

void fragment(){
	float x=UV.x;
	float y=UV.y;
	float t=cue.x;
	float power=cue.y;
	float aa=clamp(max(fwidth(y),fwidth(x))*.74,.001,.19);
	float edge=min(min(y,1.-y),1.-x);
	float rim=line(edge,.038,.68*aa);
	float shaft=.39+.14*sin(3.1416*x-.67);
	float rail=line(y-shaft,.017,aa);
	float branch=fract((x+.18*abs(y-shaft)+.055*sin(5.*y))*(amber?6.:4.));
	branch=line(branch-.5,.025,aa)*smoothstep(.14,.34,x);
	vec2 st=(UV-vec2(.76,.67))*vec2(2.12,1.46);
	float span=length(st);
	float spot=line(span-.15,.024,aa)*float(!amber);
	float moon=1.-smoothstep(.056,.084,span);
	float lead=exp(-10.*abs(edge-.095));
	float light=pow(max(0.,cos(7.*x-4.4*t+.8*y)),7.);
	float ink=clamp(rim+.53*rail+spot+.39*branch,0.,1.);
	vec3 deep=amber?vec3(.48,.13,.02):vec3(.41,.008,.11);
	vec3 glow=amber?vec3(1.,.54,.047):vec3(.98,.042,.21);
	vec3 pearl=amber?vec3(1.,.93,.58):vec3(1.,.69,.78);
	vec3 col=mix(deep,glow,.32+.58*x+.08*lead);
	col=mix(col,pearl,clamp(.83*rim+.49*rail+.33*spot+.52*moon+.18*light+.14*power,.0,1.));
	float strength=.24+.19*lead+.21*light+.11*power+.48*ink+.21*moon;
	ALBEDO=OUTPUT_IS_SRGB?sqrt(col):col;
	ALPHA=clamp(strength*smoothstep(.0,.15,x),.0,.87);
}
