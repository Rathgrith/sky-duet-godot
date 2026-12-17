// The game applies the native ACES pass to the whole scene. Approximate the
// independent-channel response and cool shadow lift from output.glsl on the
// atmospheric radiance only, before HDR airframes and effects are composited.
vec3 moon_response(vec3 light){
	float lum=dot(light,vec3(.2126,.7152,.0722));
	float shadow=(1.-smoothstep(.014,.163,lum))*smoothstep(.001,.015,lum);
	vec3 toe=light*(1.04+.125/(1.+19.*light));
	return toe+max(-.5*light,vec3(-.008,.011,.025)*.32*shadow);
}

vec3 sea_haze(float blush){
	return vec3(.012,.033,.078)+blush*vec3(.026,.012,.021);
}
