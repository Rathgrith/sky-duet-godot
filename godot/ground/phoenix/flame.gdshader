shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;

// One curved surface for each of the spread feathers, edge rails, the
// overlapping horizontal vanes and the enamel rings around the eye.
uniform float pulse_time=0.;
uniform float charge=0.;
uniform float live=0.;
varying float distance_to_eye;
void vertex(){
	distance_to_eye=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
float band(float x,float w){
	float aa=max(.0005,fwidth(x));
	return 1.-smoothstep(max(.0,w-aa),w+aa,abs(x));
}
void fragment(){
	float s=UV.x;
	float t=UV.y;
	float clock=pulse_time;
	float part=UV2.x;
	float blue=step(2.5,part);
	float edge=abs(t);
	float p=sin(clock*4.9+s*38.)*.5+.5;
	float power=0.;
	float glow=0.;
	float white=0.;
	float fade=1.;
	if(part<1.5){
		// Fine ribs follow the curve of each plume, with a brighter quill.
		float ripple=.07*sin(32.*s-4.*clock)+.025*sin(54.*s+clock*3.);
		float tip=1.-smoothstep(.93,1.02,s);
		float vane=s*10.5-edge*(1.5+ripple);
		float row=fract(vane);
		float flute=sin(3.141593*row);
		float vane_edge=.69+.29*flute+.04*ripple;
		float wing=1.-smoothstep(vane_edge-.14,vane_edge,edge);
		float spine=band(t,.027);
		float filigree=band(row-.23,.023)+band(row-.81,.009);
		float spots=length(vec2((row-.53)*1.65,(edge-.55)*2.9));
		float gem=1.-smoothstep(.14,.205,spots);
		float streak=1.-smoothstep(.025,.19,abs(fract(s-.45*clock)-.5));
		float outline=band(edge-.98,.014)+band(edge-vane_edge,.012);
		power=wing*(.34+.22*flute+.16*streak+.06*p+.30*filigree)*tip+spine*.95+outline*.88+gem*.8;
		glow=.9*spine+.82*gem+.65*filigree+.44*streak+.11*flute+.15*(1.-edge)+.46*outline;
		white=.7*spine+.45*gem+.24*outline;
		fade=mix(.20+.36*charge,.98,live)+.38*outline+.31*spine;
		if(part>.5){power*=.75;fade*=.82;}
	}else if(part<2.5){
		float k=fract(s*24.-clock*.4);
		float arrow=band(k-.33-edge*.23,.09);
		power=(.24+.65*arrow+.62*band(t,.26))*(1.-smoothstep(.7,1.,edge));
		glow=.55+.31*arrow;
		white=.55*band(t,.16);
	}else{
		float pieces=part>3.5?8.:24.;
		float k=fract(s*pieces+.11);
		float tooth=band(k-.5,.06);
		float inner=band(t+.44,.10);
		float outer=band(t-.81,.14);
		float diamond=band(abs(k-.5)*3.+abs(t)*.63-.52,.08);
		power=.19+outer+inner+.6*diamond+tooth*.47;
		glow=.61+.26*p+.4*inner;
		white=.4*outer+.42*diamond;
	}
	vec3 pigment=mix(vec3(.80,.004,.008),vec3(1.32,.46,.028),clamp(glow,0.,1.));
	pigment=mix(pigment,mix(vec3(.025,.51,.86),vec3(.13,1.13,1.2),glow),blue);
	pigment=mix(pigment,vec3(1.62,1.52,1.31),clamp(white,0.,1.));
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(pigment,vec3(.0))):pigment;
	ALPHA=clamp(power*fade,.0,.94)*smoothstep(16.,118.,distance_to_eye)*(1.-smoothstep(6000.,8400.,distance_to_eye));
}
