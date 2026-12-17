// The golden trial's marine layer replaces the pink sunset fog. Both
// sides of the shoreline use the same air column, including over cliffs.
vec4 marine_air(vec3 p,vec3 rd,float dist,vec3 base){
	float mu=clamp(dot(rd,sun),0.,1.);
	vec3 mist=vec3(.57,.295,.169)+vec3(.49,.41,.29)*smoothstep(8000.,54000.,dist);
	mist+=vec3(.051,.035,.018)*pow(mu,10.);
	vec3 radiance=mix(base,mist,1.-exp(-dist*.000062));
	// Unresolved sunlit haze between the water and low cloud base.
	// Sample the same advected light field as the cloud march.
	float far_air=smoothstep(8700.,22400.,dist);
	if(far_air>.0){
		vec3 air=p-rd*min(dist*.38,1350./max(.08,-rd.y));
		vec2 uv=(air.xz+deck+wind*vec2(9.,2.))/26000.+.5;
		vec4 light=textureLod(volume,vec3(uv,clamp((air.y-lift-720.)/5700.,.018,.98)),0.);
		vec2 water=(p.xz+deck+wind*vec2(9.,2.))/26000.+.5;
		vec4 low=textureLod(volume,vec3(water,clamp((p.y-lift-720.)/5700.,.018,.98)),0.);
		float column=1.35*light.g*light.g*(.37+.63*light.a);
		column+=.65*low.g*low.g*(.37+.63*low.a);
		float sunlit=smoothstep(.48,1.76,column);
		vec3 shafts=vec3(1.39,.871,.406)*.062+vec3(1.58,.77,.116)*.68*sunlit*sunlit;
		radiance+=shafts*far_air;
	}
	return vec4(radiance,smoothstep(0.,390.,dist));
}
