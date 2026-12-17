// Flight paint receives the same directional key, back-left rim and
// hemispherical fill as the original. Evaluate both lobes together so the
// specular shoulder acts once on their sum, without clipping the insignia.
uniform vec4 coat_sky=vec4(1.,0.,0.,0.);

void sun_lobe(vec3 n,vec3 eye,vec3 l,vec3 illuminance,float nv,vec3 f0,float a2,
              inout vec3 diffuse,inout vec3 shine){
	float nl=max(0.,dot(n,l));
	vec3 half_dir=normalize(l+eye);
	float nh=max(0.,dot(n,half_dir));
	float vh=max(0.,dot(eye,half_dir));
	vec3 schlick=f0+(vec3(1.)-f0)*exp2((-5.55473*vh-6.98316)*vh);
	float den=1.+nh*nh*(a2-1.);
	float smith_v=nl*sqrt(a2+(1.-a2)*nv*nv);
	float smith_l=nv*sqrt(a2+(1.-a2)*nl*nl);
	float specular=a2*.5/max(.0000001,den*den*(smith_l+smith_v));
	vec3 incident=illuminance*(nl/PI);
	diffuse+=incident;
	shine+=incident*specular*schlick;
}

vec3 enamel_lighting(vec3 albedo,vec3 n,vec3 eye,float rough,float metal,float proximity,vec3 plane_up){
	float nv=clamp(dot(n,eye),.001,1.);
	vec3 f0=mix(vec3(.04),albedo,metal);
	vec3 ray=reflect(-eye,n);
	vec3 local=sky_return(ray,rough);
	float scarlet=coat_sky.y;
	float squall=coat_sky.z;
	float gold=coat_sky.w;
	float cover=air_light.z;
	float night=air_light.y;
	// Sample the same moving 3D field as the reflective canopy. Its
	// green channel stores sunlight, blue stores hemispherical access.
	vec2 access_light=vec2(1.);
	if(air_origin.y>720. && air_origin.y<6420.){
		access_light=cloud_sample(n,0.).gb;
	}
	float sun=access_light.x;
	float sky=access_light.y;
	vec3 key=vec3(1.-.38*squall,.78-.31*scarlet-.04*squall-.13*gold,.57-.18*scarlet+.43*squall-.28*gold)
		*(3.13-.38*scarlet-1.37*squall+.28*gold);
	vec3 back=vec3(.44+.49*scarlet-.11*squall+.5*gold,.67-.24*scarlet+.06*squall+.03*gold,1.-.08*scarlet-.44*gold)
		*(.65+.34*scarlet+.63*squall+.13*gold);
	vec3 upper=vec3(.77+.1*scarlet-.26*squall+.15*gold,.87-.16*scarlet-.16*squall-.08*gold,1.-.21*gold);
	vec3 lower=vec3(.246,.332,.497);
	float fill=1.29-.19*scarlet-.35*squall-.11*gold;
	float environment=.75-.08*scarlet-.29*squall;
	if(night>.5){
		key=vec3(.56+.32*scarlet,.76-.21*scarlet,1.)*(1.96-.46*squall);
		back=vec3(.24+.54*scarlet+.4*gold,.78-.42*scarlet,1.)*1.18;
		upper=vec3(.37,.53,.95);
		lower=vec3(.19,.18,.38);
		fill=.8;
		environment=.39;
	}
	key*=(.19+.81*sun)*(1.-.44*cover);
	back*=1.+.31*(1.-sun);
	fill*=(.68+.32*sky)*(1.-.18*cover);
	environment*=(.57+.24*sky+.19*sun)*(1.-.26*cover);
	vec3 diffuse=mix(lower,upper,.5+.5*n.y)*(fill/PI);
	vec3 shine=vec3(0.);
	float a2=rough*rough;
	a2*=a2;
	sun_lobe(n,eye,sky_sun,key,nv,f0,a2,diffuse,shine);
	sun_lobe(n,eye,normalize(vec3(-.8,.33,.38)),back,nv,f0,a2,diffuse,shine);
	// Split-sum approximation to the rough-surface environment integral.
	vec4 fit=rough*vec4(-1.,-.0275,-.572,.022)+vec4(1.,.0425,1.04,-.04);
	float horizon=min(fit.x*fit.x,exp2(-9.28*nv))*fit.x+fit.y;
	vec2 brdf=vec2(-1.04,1.04)*horizon+fit.zw;
	vec3 bank=mix(vec3(.32,.412,.58),vec3(.062,.146,.268),night);
	vec3 radiance=mix(bank,local*mix(1.92,3.85,night),.86*proximity);
	shine+=radiance*environment*(f0*brdf.x+brdf.y);
	diffuse+=environment*bank;
	float peak=max(0.,max(shine.r,max(shine.g,shine.b))-.23);
	shine*=1.-.77*peak/(peak+.87);
	vec3 base=albedo*diffuse*(1.-metal);
	// The broader disc is reflected by the smoothed plane of the enamel,
	// while the small highlights above track the changing panel normals.
	float alignment=dot(n,plane_up);
	float plane=smoothstep(.82,.99,alignment);
	float disc=clamp(dot(reflect(-eye,plane_up),sky_sun),0.,1.);
	float side=smoothstep(0.,.18,dot(plane_up,sky_sun));
	float focus=rough*rough;
	float solar=pow(disc,250.-88.*focus);
	vec3 gleam=key*(1.43*solar+.021*pow(disc,51.))*plane*side;
	// Godot applies ACES globally; calibrate the linear paint and the
	// sky highlight independently before the photograph exposure pass.
	float bare=1.-smoothstep(.056,.31,dot(base,vec3(.27,.56,.17)));
	base+=vec3(.002,.004,.008)*bare*night;
	return mix(.74*base+.32*shine,1.21*base+.39*shine,night)+gleam;
}
