shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_mix;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint;
uniform float clock;
uniform float loss;
uniform float power;
uniform float activity;
uniform float flare;
uniform bool buoy;
uniform vec4 spine[33];
varying vec2 sea;
varying vec2 deck;

void vertex(){
	deck=VERTEX.xz;
	vec3 point=VERTEX;
	if(!buoy && VERTEX.z>90.0){
		vec4 p=spine[int(round((VERTEX.z-90.)/25.))];
		point.xz=p.xy+p.zw*VERTEX.x;
	}
	sea=(MODEL_MATRIX*vec4(point,1.)).xz;
	VERTEX=point;
	// A 16 cm cockpit near plane leaves less than a depth step between
	// the sea and foam on Compatibility. Bias those decals in clip space.
	POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(point,1.);
	if(OUTPUT_IS_SRGB)POSITION.z+=3.e-7*POSITION.w;
}
void fragment(){
	vec2 st=sea*.00093+clock*vec2(.00035,-.00061);
	vec4 a=texture(noise_tex,st);
	vec4 b=texture(noise_tex,3.35*st+.025*a.rg+clock*.0013);
	vec4 c=texture(noise_tex,12.5*st+.031*b.bg-clock*.0026);
	float foam=.38*a.g+.31*b.r+.31*c.b;
	float flecks=smoothstep(.23,.76,foam);
	float ripple=(a.r-.5)*2.35+(b.r-.5)*1.8+(c.a-.5)*.73;
	float range=length(CAMERA_POSITION_WORLD.xz-sea);
	float distance_fade=1.-smoothstep(5500.,12000.,range);
	vec3 color;
	float strength;
	if(buoy){
		float r=length(deck);
		float radius=r+ripple*3.3;
		float whitecap=1.-smoothstep(33.,49.,radius);
		float echo=.55+.36*cos(radius*.31-clock*2.7)+.09*sin(radius*.59+clock*1.3);
		float shine=exp(-max(.0,radius-34.)*.029)*(.38+.6*flecks);
		float reflection=max(.0,dot(normalize(CAMERA_POSITION_WORLD.xz-sea+.00001),normalize(deck+.00001)));
		float trace=pow(reflection,14.)*exp(-max(.0,radius-34.)*.012)*(.1+.87*flecks);
		color=tint*(.087+activity*.31+flare*.12)*(shine*echo+.86*trace)+vec3(.138,.25,.31)*whitecap;
		strength=(.54*whitecap+.69*shine+trace)*(1.-smoothstep(84.,145.,r));
	}else{
		float age=max(.0,deck.y-88.)/805.;
		float k=abs(deck.x)+ripple*(1.1+6.9*age);
		float bow=deck.y+99.;
		float drift=smoothstep(-6.,72.,bow);
		float body=2.+22.*drift;
		float width=13.+21.*sqrt(max(.0,age));
		float distance_to_side=k-body;
		float nearfield=smoothstep(-5.,10.,bow)*(1.-smoothstep(142.,287.,bow));
		float whitecap=exp(-abs(distance_to_side)*.128)*nearfield;
		float fan=abs(k-(body+max(.0,bow-25.)*.18));
		float ridge=exp(-fan/(3.+age*13.))*smoothstep(15.,92.,bow)*(1.-smoothstep(.03,.79,age));
		float curl=abs(k-(10.+age*113.+3.*sin(deck.y*.09+ripple)));
		float broken=exp(-curl/(5.+age*16.))*smoothstep(80.,167.,deck.y);
		float stain=(1.-smoothstep(.27,1.68,k/width))*smoothstep(84.,117.,deck.y);
		float eddy=stain*(.54+.46*cos(k*.21+age*12.+.66*ripple));
		float wash=whitecap+ridge*.72+broken*.86+eddy+stain*.54;
		float decay=(1.-smoothstep(.36,1.,age))*(1.-smoothstep(.12,6.,loss));
		float glow=exp(-abs(k-27.)*.062)*nearfield*(.37+.61*flecks);
		float reflection=glow*(.85+.15*sin(deck.y*1.39+ripple));
		float wave=length(deck*vec2(1.,.61))-28.-loss*18.+ripple*2.56;
		float ring=exp(-abs(wave)/7.)*smoothstep(.16,1.46,loss)*(1.-smoothstep(3.6,7.4,loss));
		float turbulence=(wash*decay*activity+ring)*(.15+.96*flecks);
		vec3 fire=vec3(1.13,.16,.019)*flare;
		color=vec3(.125,.33,.52)*(.19+.84*flecks)+vec3(.06,.13,.27)*eddy;
		color+=reflection*(tint*power+fire);
		color+=fire*exp(-abs(deck.y-23.)*.025)*exp(-abs(k-17.)*.061);
		strength=(turbulence+.64*reflection*power+.39*glow*flare);
		strength*=1.-smoothstep(158.,196.,abs(deck.x));
		if(OUTPUT_IS_SRGB)strength*=max(ring,max(smoothstep(.0,4.,abs(deck.x)-15.*drift),smoothstep(87.,112.,deck.y)));
	}
	if(OUTPUT_IS_SRGB)color=sqrt(max(vec3(.0),color));
	ALBEDO=color;
	ALPHA=distance_fade*clamp(strength,.0,.94);
}
