// Each design is drawn directly on the aircraft, in the same rest-pose
// coordinates as the lacquer. Width and length register the wing patterns.
// The second pair of coordinates is the centre of the individual fin badge.
uniform int rival_paint = -1;
uniform vec4 rival_fit;
uniform vec4 rival_fin;

float ink_cut(float d, float aa) {
	return 1.0-smoothstep(-aa,aa,d);
}

float ink_line(float d, float w, float aa) {
	return ink_cut(abs(d)-w,aa);
}

// A pointed bird in flight. Two dovetailed rows separate its flight feathers.
float feather_mark(vec2 p, float aa) {
	float x=abs(p.x);
	float y=p.y+.54*x;
	float span=ink_cut(x-.78,aa);
	float lea=ink_line(y+.04,.19-.19*x,aa)*span;
	float fleche=ink_line(y-.305,.082-.081*x,aa)*ink_cut(x-.6,aa);
	float head=ink_cut(.73*x+.23*abs(p.y+.05)-.113,aa);
	return max(max(lea,fleche),head);
}

// Eight tapered points with alternating lengths and a second brass outline.
float compass_rose(vec2 p) {
	vec2 v=abs(p);
	float big=max(v.x,v.y)+4.4*min(v.x,v.y);
	vec2 q=vec2(v.x+v.y,abs(v.x-v.y))*.707107;
	return min(big,(max(q.x,q.y)+5.1*min(q.x,q.y))*1.45);
}

vec3 insignia(vec3 p, float fin) {
	// Body coordinates: -1 nose, +1 tail. x=1 at the wingtip.
	vec2 q=vec2(abs(p.x),p.z)/rival_fit.xy;
	float x=q.x;
	float z=q.y;
	float aa=clamp(.62*max(fwidth(x),fwidth(z)),.0007,.073);
	float fa=clamp(.60*max(fwidth(p.y),fwidth(p.z)),.002,.37);
	// Stripe follows the reference chord on each type, preserving the
	// pattern on the moving aircraft's outer wings as they sweep back.
	float chord=z-(x-.55)*rival_fin.z-rival_fin.y;
	vec2 mark=vec2(p.z-rival_fit.z,p.y-rival_fit.w);
	mark.x-=mark.y*rival_fin.x;
	mark/=.718;
	float r=length(mark);
	vec3 night=vec3(.012,.021,.046);
	vec3 milk=vec3(.94,.92,.82);
	vec3 gold=vec3(1.,.535,.095);
	vec3 c;
	vec3 badge;
	if(rival_paint==0){
		vec3 red=vec3(.92,.041,.012);
		// Kestrel: vermilion primary feathers, ivory secondary feathers,
		// lacquered leading edge and a fine brass keyline.
		float sweep=chord-.17*(x-.5);
		c=mix(milk,red,ink_cut(sweep+.086,aa));
		c=mix(c,red,ink_line(sweep-.05,.061,aa));
		c=mix(c,red,ink_line(sweep-.176,.021,aa));
		c=mix(c,gold,ink_line(sweep+.048,.012,aa));
		c=mix(c,night,ink_cut(.92-x-.074*chord,aa));
		c=mix(c,gold,ink_line(.895-x-.074*chord,.008,aa));
		float blade=x-.057-.145*abs(z+.24);
		c=mix(c,night,ink_cut(blade,aa));
		c=mix(c,gold,ink_line(blade,.009,aa));
		c=mix(c,red,ink_cut(blade+.057,aa));
		badge=mix(red,night,ink_cut(-mark.y-.97,fa));
		badge=mix(badge,gold,ink_line(r-.77,.036,fa));
		badge=mix(badge,milk,feather_mark(mark*1.07,fa));
		badge=mix(badge,milk,ink_line(mark.y+.235*mark.x+1.02,.091,fa));
	}else if(rival_paint==1){
		// Vesper: a copper compass over a twilight indigo field.
		vec3 copper=vec3(.965,.334,.117);
		vec3 sky=vec3(.042,.056,.233);
		c=mix(night,sky,smoothstep(-.25,.31,chord));
		vec2 star=vec2((x-.521)*rival_fit.x,(z-rival_fin.w)*rival_fit.y)*.824;
		float arm=compass_rose(star);
		float arc=length(star);
		float da=aa*6.;
		c=mix(c,copper,ink_line(arc-1.064,.026,da)*.88);
		c=mix(c,copper,ink_line(arc-.61,.029,da));
		c=mix(c,copper,ink_line(arm-1.25,.103,da*2.));
		c=mix(c,mix(copper,milk,1.-smoothstep(.12,.43,arc)),ink_cut(arm-.98,da*2.));
		float border=abs(chord+.05*x)-.265;
		c=mix(c,copper,ink_line(border,.012,aa)+.33*ink_line(border-.045,.006,aa));
		c=mix(c,copper,ink_line(x+.15*z-.92,.025,aa));
		c=mix(c,milk,ink_line(x+.15*z-.965,.008,aa));
		c=mix(c,copper,ink_line(x-.035-.17*max(.0,z-.09),.01,aa));
		badge=mix(sky,copper,ink_line(r-.735,.047,fa));
		badge=mix(badge,copper,ink_line(mark.y-1.1,.156,fa));
		badge=mix(badge,milk,ink_cut(compass_rose(mark)-.885,fa*1.8));
	}else if(rival_paint==2){
		// Petrel: double gull wings, broken glacier facets and a sea-green spine.
		vec3 teal=vec3(.009,.49,.55);
		vec3 ice=vec3(.79,.969,1.);
		vec3 dark=vec3(.014,.074,.14);
		float keel=abs(x-.613);
		float crest=z-rival_fin.y-.545*keel+.055;
		c=mix(teal,dark,smoothstep(-.4,.32,crest));
		c=mix(c,ice,ink_line(crest,.070+.052*x,aa));
		c=mix(c,ice,ink_line(crest-.172,.022+.011*x,aa));
		c=mix(c,dark,ink_line(crest+.153,.016,aa));
		c=mix(c,teal,ink_line(crest-.31,.04,aa));
		c=mix(c,ice,ink_cut(x-.23+.46*abs(z-.29),aa));
		c=mix(c,teal,ink_cut(x-.165+.385*abs(z-.29),aa));
		c=mix(c,dark,ink_cut(x-.13+.39*abs(z-.26),aa));
		c=mix(c,ice,ink_line(x+.1*z-.96,.021,aa));
		badge=mix(teal,dark,ink_cut(mark.y+.61*abs(mark.x)-.068,fa));
		badge=mix(badge,ice,feather_mark(mark*.91,fa));
		badge=mix(badge,ice,ink_line(mark.y+.55*abs(mark.x)+.72,.091,fa));
		badge=mix(badge,dark,ink_cut(1.044-mark.y,fa));
	}else{
		// Helios: a black eclipse, a red umbra, broken gold orbital paths.
		vec3 red=vec3(.62,.009,.024);
		vec3 coal=vec3(.009,.008,.015);
		vec2 disk=vec2(x,(z-.19)*rival_fit.y/rival_fit.x);
		float arc=length(disk);
		float orbit=length((disk-vec2(.16,-.07))*vec2(.69,1.13));
		c=mix(coal,red,smoothstep(.39,.47,arc)*(1.-smoothstep(.56,.81,arc)));
		c=mix(c,gold,ink_line(arc-.465,.021,aa));
		c=mix(c,gold,ink_line(arc-.52,.005,aa));
		c=mix(c,gold,ink_line(orbit-.423,.007,aa));
		c=mix(c,gold,ink_line(orbit-.65,.015,aa));
		c=mix(c,red,ink_line(x-.42*z-.61,.046,aa));
		c=mix(c,gold,ink_line(x-.42*z-.676,.011,aa));
		c=mix(c,red,ink_line(chord+.087,.008,aa)*smoothstep(.71,.84,x));
		badge=mix(coal,red,ink_line(r-.633,.17,fa));
		badge=mix(badge,gold,ink_line(r-.54,.046,fa));
		badge=mix(badge,gold,ink_line(r-.82,.018,fa));
		badge=mix(badge,gold,ink_line(mark.y-.31*mark.x,.031,fa)*smoothstep(.28,.46,r));
		badge=mix(badge,gold,ink_line(mark.y-1.09,.116,fa));
	}
	c=mix(c,night,ink_cut(z+.845,aa));
	return mix(c,badge,fin);
}
