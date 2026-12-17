float hash(vec2 p){
	vec3 x=fract(vec3(p.xyx)*vec3(.1031,.1097,.0973));
	x+=dot(x,x.yzx+31.32);
	return fract((x.x+x.y)*x.z);
}
vec3 paint_space(vec3 rgb){
	if(!OUTPUT_IS_SRGB)return rgb;
	vec3 v=max(rgb,vec3(.0));
	return mix(12.92*v,1.055*pow(v,vec3(1./2.4))-.055,step(vec3(.0031308),v));
}
vec3 cast_metal(vec3 pigment,vec3 view,vec3 n,float shine){
	vec3 sun=normalize(vec3(.726,.36,-.57));
	vec3 ray=reflect(-view,n);
	float direct=max(.0,dot(sun,n));
	float glint=pow(max(dot(ray,sun),.0),27.);
	float frost=pow(1.-max(0.,dot(n,view)),3.);
	vec3 diffuse=mix(vec3(.33,.23,.235),vec3(.78,.84,1.),.5+.5*n.y);
	vec3 sky=mix(vec3(.176,.043,.018),vec3(.113,.138,.301),smoothstep(-.15,.16,ray.y));
	float horizon=1.-smoothstep(.0,.25,abs(ray.y-.06));
	vec3 reflected=sky+vec3(.42,.165,.062)*horizon;
	return pigment*(diffuse*.66+direct*vec3(1.26,.628,.22))+shine*reflected*(.19+.61*frost)+vec3(1.,.685,.272)*glint*shine;
}
