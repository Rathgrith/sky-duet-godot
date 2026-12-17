shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;
uniform sampler2D spray : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float harbor;
uniform float night;
varying vec4 tide;
void vertex(){
	tide=CUSTOM0;
	VERTEX.y+=(VERTEX.y-.15)*.19*sin(VERTEX.z*.83+clock*2.53+tide.x*2.);
}
void fragment(){
	float u=tide.x;
	vec2 uv=vec2(u*.077,(tide.y-clock*7.7)*.00153);
	vec4 a=texture(spray,uv);
	vec4 b=texture(spray,uv*2.81+a.rg*.019+vec2(.0,.007)*clock);
	vec4 c=texture(spray,uv*8.9+b.ba*.023);
	float n=.51*a.g+.29*b.b+.2*c.r;
	float x=u+(b.r-.5)*.19+(a.b-.5)*.29;
	float front=exp(-42.*pow(abs(x-.25),2.));
	float shell=1.-smoothstep(.47,1.,u);
	if(tide.w>1.5){
		front=exp(-19.*pow(abs(x-.57),2.))+.37*(1.-u);
	}else if(tide.w>.5){
		shell*=smoothstep(.0,.25,u);
	}
	float lace=smoothstep(.34,.83,n+.28*front);
	float opacity=tide.z*shell*(.074+.81*lace+.35*front);
	opacity*=1.-harbor*(tide.w>1.5?.94:.5);
	vec3 cold=mix(vec3(.035,.237,.295),vec3(.015,.039,.085),night);
	vec3 white=mix(vec3(.73,.92,.94),vec3(.089,.18,.29),night);
	ALBEDO=mix(cold,white,clamp(1.1*lace+.2*front,.0,1.));
	ALPHA=min(.9,opacity);
}
