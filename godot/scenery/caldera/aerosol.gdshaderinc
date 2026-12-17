// Work in linear light until the final stage on both renderers. Terrain
// extinction and sky use one continuous scattering lobe at the far plane.
uniform vec3 sun;
uniform float eclipse;
vec3 atmos(vec3 ray) {
	float t=smoothstep(0.,1.,eclipse);
	float q=t*t;
	float h=.5*(ray.y+sqrt(ray.y*ray.y+.0049));
	float mu=max(0.,dot(ray,sun));
	vec3 zenith=mix(vec3(.034,.078,.178),vec3(.002,.004,.018),q);
	vec3 middle=mix(vec3(.32,.092,.088),vec3(.058,.012,.054),q);
	vec3 horizon=mix(vec3(.488,.147,.083),vec3(.131,.024,.052),t);
	vec3 air=mix(zenith,middle,exp(-h*4.71));
	air=mix(air,horizon,exp(-h*13.5));
	float breeze=exp(-max(0.,h-.022)*5.7);
	air+=vec3(.321,.136,.042)*breeze*pow(mu,5.)*(1.-.68*q);
	air+=mix(vec3(.117,.054,.024),vec3(.076,.013,.004),q)*exp(-pow(abs(ray.y-.021)*9.1,1.51));
	air+=mix(vec3(.72,.215,.043),vec3(.161,.014,.004),q)*pow(mu,10.);
	return air;
}
vec3 display_color(vec3 c){
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(max(c,vec3(0.)),vec3(1./2.2));
	#else
	return c;
	#endif
}
