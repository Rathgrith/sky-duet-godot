shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 deck_fill=vec3(0.);
uniform float flame=.0;
varying vec3 v;
void vertex(){v=VERTEX;}
float pen(float d,float w) {
	float aa=clamp(fwidth(d)*.48,.005,.7);
	return (1.-smoothstep(w-aa,w+aa,abs(d)))*min(1.,1.8*w/aa);
}
// Folded white crest and long, curved bill. Distances are authored in
// the local two-dimensional disk and re-used on the canted rudders.
float stroke(vec2 p,vec2 a,vec2 b,float r){
	vec2 d=b-a;
	float t=clamp(dot(p-a,d)/dot(d,d),0.,1.);
	return pen(length(p-(a+t*d)),r*(1.-.72*t));
}

float ibis(vec2 p){
	float s=stroke(p,vec2(-.16,-.22),vec2(.41,-.14),.076);
	s=max(s,stroke(p,vec2(.37,-.15),vec2(.6,.01),.036));
	s=max(s,pen(length(p-vec2(-.15,-.22)),.127));
	s=max(s,stroke(p,vec2(-.17,-.115),vec2(-.06,.26),.117));
	s=max(s,stroke(p,vec2(-.08,.25),vec2(-.24,.46),.084));
	for(int i=0;i<3;i++){
		float k=float(i);
		s=max(s,stroke(p,vec2(-.081,.19),vec2(.33-.097*k,-.017+.21*k),.092));
		s=max(s,stroke(p,vec2(-.121,.104),vec2(-.51+.101*k,-.17+.24*k),.074));
	}
	return s;
}

void fragment(){
	float x=abs(v.x);
	float y=v.y;
	float z=v.z;
	vec3 porcelain=vec3(.94,.835,.713);
	vec3 night=vec3(.057,.008,.032);
	vec3 vermilion=vec3(.75,.019,.024);
	vec3 gold=vec3(1.,.57,.061);
	float run=z-.93*x;
	float dye=run-1.45*cos(x*.87);
	float flank=smoothstep(.58,1.32,x);
	float plume=smoothstep(-3.18,-3.11,dye)*flank;
	vec3 pigment=mix(porcelain,vermilion,plume);
	pigment=mix(pigment,night,smoothstep(-.79,-.71,dye)*flank);
	float white=pen(dye-.02,.252)*flank;
	float edge=(pen(dye+3.25,.065)+pen(dye+.69,.092)+pen(dye-1.36,.076))*flank;
	// A rising sun on the ivory shoulders with curled ink bands.
	vec2 q=vec2(x-3.69,z-1.86);
	float disc=length(q);
	pigment=mix(pigment,porcelain,max(white,pen(disc,.967)));
	pigment=mix(pigment,vermilion,pen(disc,.58));
	edge=mix(edge,pen(disc-.71,.043),pen(disc,1.036));
	pigment=mix(pigment,porcelain,ibis(q));
	float sweep=x-.121*(z+6.);
	pigment=mix(pigment,vermilion,pen(sweep,.18)*smoothstep(-8.,-6.,z));
	edge+=pen(sweep+.23,.045)*smoothstep(-7.,-6.,z);
	float cell=sin(floor(run*1.83)*.38+floor(x*1.32)*.6);
	float panel=pen(fract(x*1.32)-.5,.019)+pen(fract(run*1.83)-.5,.022);
	pigment*=.952+.048*cell-.139*panel;
	if(y>.54 && z>3.22 && x>1.4){
		vec2 l=vec2(5.54-z-(y-1.52)*.18,1.52-y);
		float radius=length(l);
		pigment=mix(night,vermilion,smoothstep(.58,.72,-l.y));
		pigment=mix(pigment,porcelain,pen(radius,.61));
		pigment=mix(pigment,vermilion,pen(radius,.42));
		edge=pen(radius-.66,.026)+pen(y-2.32,.046);
		pigment=mix(pigment,porcelain,ibis(l*1.47));
	}
	if(z< -7.8){pigment=night;edge=pen(z+7.89,.08);}
	if(z>6.92 && x<1.6){pigment=night;edge=pen(z-7.23,.06);}
	float window_z=(z+5.12)*.59;
	float window=pen(max(length(vec2(x/.45,window_z)),1.+(.59+.073*window_z-y)*2.8),1.);
	vec3 glass=mix(vec3(.007,.009,.023),vec3(.35,.51,.66),smoothstep(-.13,.455,reflect(-VIEW,NORMAL).y));
	edge=clamp(edge,.0,1.)*(1.-window);
	pigment=mix(mix(pigment,glass,window),gold,edge);
	ALBEDO=OUTPUT_IS_SRGB?sqrt(pigment):pigment;
	EMISSION=pigment*(.14+deck_fill)+gold*edge*(.39+1.52*flame)+glass*.17*window;
	METALLIC=.335+.35*window;
	ROUGHNESS=.315-.16*window;
}
