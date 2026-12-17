// A narrow angular footprint on the glass samples the local cloud deck;
// the larger lobe of a satin panel sees its spatially filtered average.
// air_light = dusk, night, storm, outdoor. Zero origin denotes the gallery.
uniform vec4 air_light;
uniform vec3 sky_sun=vec3(.381,.247,-.892);
uniform sampler2D high_cloud : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler3D sky_field : filter_linear, repeat_enable;
uniform vec4 air_origin;

vec3 cloud_sample(vec3 dir,float meters){
	vec3 p=air_origin.xyz+dir*meters;
	float s=sin(air_origin.w), c=cos(air_origin.w);
	vec2 uv=mat2(vec2(c,s),vec2(-s,c))*p.xz/26000.+.5;
	float h=(p.y-720.)/5700.;
	vec3 field=textureLod(sky_field,vec3(uv,clamp(h,.012,.988)),0.).rgb;
	field.x*=smoothstep(0.,.075,h)*(1.-smoothstep(.9,1.,h));
	return field;
}

vec3 sky_return(vec3 ray,float rough){
	float dusk=air_light.x,night=air_light.y,storm=air_light.z;
	float mu=max(0.,dot(ray,sky_sun));
	float blur=rough*rough;
	float horizon=exp(-abs(ray.y)*(11.-6.*blur));
	vec3 vault=mix(vec3(.026,.092,.249),vec3(.067,.063,.145),dusk);
	vec3 lower=mix(vec3(.086,.18,.331),vec3(.33,.15,.122),dusk);
	vec3 edge=mix(vec3(.61,.79,1.03),vec3(1.37,.642,.251),dusk);
	vec3 sunlight=mix(vec3(1.,.82,.64),vec3(1.45,.658,.245),dusk);
	float ground=smoothstep(-.13-.4*blur,.028+.28*blur,ray.y);
	vec3 sky=mix(lower,vault,ground);
	sky=mix(sky,edge,horizon);
	// Filter in angular space to avoid a discontinuity about +/- pi.
	float cone=max(length(dFdx(ray)),length(dFdy(ray)));
	float mip=max(7.5*blur,log2(max(40.744*cone,1.)));
	vec2 q=ray.xz*(.18/max(.072,abs(ray.y)));
	float w=textureLod(high_cloud,q*vec2(.51,1.27),mip).a;
	w+=.46*textureLod(high_cloud,q*vec2(1.,6.9)+vec2(0.,.4*w),mip+.54).a;
	sky+=mix(vec3(.18,.234,.29),vec3(.375,.188,.14),dusk)*smoothstep(.72,1.19,w)*ground;
	float glint=1./max(.0035,1.004-mu+blur*.18);
	sky+=sunlight*(.28*pow(mu,11.)+.0056*glint);
	sky=mix(sky,vec3(.021,.049,.118)+vec3(.081,.19,.30)*horizon+vec3(.14,.21,.31)*pow(mu,9.),storm);
	sky=mix(sky,vec3(.003,.009,.038)+vec3(.012,.035,.09)*horizon+vec3(.30,.57,1.)*(.11*pow(mu,12.)+.0017*glint),night);
	// Four taps in the same altitude and deck coordinates as the world.
	if(abs(air_origin.y)>.01){
		vec3 cloud=cloud_sample(ray,730.);
		vec3 next=cloud_sample(ray,1820.);
		if(next.r>cloud.r)cloud=next;
		next=cloud_sample(ray,3670.);
		if(next.r>cloud.r)cloud=next;
		next=cloud_sample(ray,6950.);
		if(next.r>cloud.r)cloud=next;
		float density=smoothstep(.169-.038*blur,.332+.14*blur,cloud.r);
		vec3 lit=mix(vec3(.90,.954,1.18),vec3(1.30,.685,.347),dusk);
		vec3 shadow=mix(vec3(.11,.23,.415),vec3(.39,.149,.139),dusk);
		vec3 scatter=mix(shadow,lit,.48*cloud.g+.52*cloud.b);
		scatter*=1.-storm*.71;
		scatter=mix(scatter,vec3(.012,.037,.108)*(.26+.74*cloud.b),night);
		sky=mix(sky,scatter,density*(.93-.42*blur));
	}
	return sky;
}
