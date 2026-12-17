shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;

// A falcon's three curved feathers. The broad arc is the limit of the
// pulse. Its thin inner vane travels outwards to meet it at detonation.
uniform float clock;
uniform float progress;
uniform float strength;
uniform float blade;
varying vec2 q;
void vertex(){
	q=VERTEX.xy;
}
float stroke(float d,float w,float aa) {
	return 1.-smoothstep(w,w+aa,abs(d));
}
void fragment(){
	float r=length(q);
	float a=atan(q.y,q.x+.000001);
	float heat=smoothstep(.52,1.,progress);
	float aa=max(.005,fwidth(r));
	vec3 tint;
	float weight;
	float core;
	if(blade==0.) {
		float tip=.81;
		float shear=3.*a+clock*5.2+3.45*r;
		float wind=.5+.5*cos(shear);
		float ticks=.3+.7*smoothstep(-.32,.25,cos(42.*a-clock*1.2));
		float orbit=stroke(r-tip,.008,aa)*ticks;
		float vane=stroke(r-.24-.57*progress,.007,aa)*smoothstep(-.42,.13,cos(6.*a+clock*3.8));
		float feather=smoothstep(.66,.99,wind)*smoothstep(.20,.53,r)*(1.-smoothstep(.63,.805,r));
		float vein=stroke(wind-.95,.011,aa)*smoothstep(.23,.52,r)*(1.-smoothstep(.6,.8,r));
		core=max(max(vane,orbit),max(vein,feather*.57));
		weight=max(core,.35*feather+.29*exp(-abs(r-tip)*21.))+.1*heat*(1.-smoothstep(.75,.82,r));
		tint=mix(vec3(1.57,.54,.025),vec3(1.88,.088,.032),heat);
	} else {
		// Facing half moons have a straight luminous cutting edge and
		// a curved, translucent skirt on the side they travelled from.
		float x=q.x*blade;
		float h=abs(q.y);
		float lead=x+q.y*q.y*.65-.22;
		float width=max(.02,.32-.32*h*h);
		float tail=lead+width*1.67;
		float band=clamp(1.+lead/width,0.,1.)*(1.-smoothstep(-.025,.03,lead));
		float ripples=.43+.57*smoothstep(.21,.98,cos(48.*tail+12.*h-9.*clock));
		float fade=1.-smoothstep(.74,.97,h);
		core=max(stroke(lead,.02,aa),max(stroke(tail,.007,aa),band*.65))*fade;
		weight=(.72*band+.54*exp(-abs(lead)*9.)+core+.24*ripples*stroke(lead+.34,.19,aa))*fade;
		vec3 cold=blade>0.?vec3(.04,1.16,2.06):vec3(.91,.09,1.98);
		tint=mix(cold,vec3(1.84,.046,.24),heat*.84);
	}
	ALBEDO=mix(tint*.32,tint,clamp(weight,0.,1.))+vec3(1.14,.97,.76)*core*core;
	ALPHA=strength*clamp(weight,.0,1.);
}
