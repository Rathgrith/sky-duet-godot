shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform float beat=0.;
uniform float start=0.;
uniform float spread=1.;
uniform float shelter=0.;
varying float dist;

void vertex(){
	dist=VERTEX.y+.5;
	VERTEX.xz*=1.+dist*spread;
}
float rim(float x,float width){
	float aa=clamp(fwidth(x)*.57,.00019,.025);
	return (1.-smoothstep(width-aa,width+aa,abs(x)))*min(1.,2.*width/aa);
}
void fragment(){
	float u=UV.x;
	float x=dist;
	float p=beat*8.4;
	float fade=smoothstep(.0,.109,beat)*(1.-smoothstep(.85,1.,x))*smoothstep(start-.01,start+.012,x);
	// Very close surfaces would project a single strand across the whole
	// cockpit. Fade them in view space, even outside the safe volume.
	float air=smoothstep(131.,1090.,-VERTEX.z);
	float far_side=smoothstep(510.,1380.,-VERTEX.z);
	float quiet=1.-shelter;
	float long_arc=.5+.5*cos(6.283*(u*4.+.21*p-x*.72));
	float fringe=.5+.5*cos(6.283*(x*3.1-.68*p));
	float spokes=abs(fract(u*6.+.5)-.5);
	float pulse=abs(fract(x*4.7-.57*p)-.5);
	float guiding=fract(x*3.5-p*.51+.86*spokes);
	float arrow=rim(guiding-.052,.014)*(1.-smoothstep(.018,.092,spokes));
	float hairline=.41*rim(spokes,.0045)*(.4+.6*fringe);
	float flow=exp(-spokes*23.)*pow(fringe,6.);
	float shaft=(hairline+.16*flow)*(.67+.33*quiet);
	float chord=(.78*rim(pulse,.0036)+.16*exp(-pulse*65.))*(.07+.47*long_arc);
	float haze=.016+.029*long_arc+.071*exp(-pulse*16.);
	float crest=shaft+chord+.86*arrow*far_side*quiet;
	float signal=pow(smoothstep(.78,.98,beat),2.);
	vec3 azure=mix(vec3(.042,.78,1.12),vec3(.16,.99,.78),shelter);
	vec3 mist=mix(vec3(.024,.40,.61),vec3(.018,.60,.53),shelter);
	vec3 c=mix(mist,azure,min(1.,crest*2.45+long_arc*.35));
	ALBEDO=c+vec3(.45,.67,.82)*(crest+.18*signal);
	float strength=haze*(.94+.36*signal)+crest*(.145+.855*quiet);
	ALPHA=fade*air*min(.69,strength);
}
