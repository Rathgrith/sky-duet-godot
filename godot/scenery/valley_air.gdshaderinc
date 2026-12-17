// Shared by the valley floor and the crowns growing on it. All coordinates
// here are metres relative to the active shrine. These profiles follow
// ridge-environment.js and woodland.js, with Godot handling global air fog.
float valley_snow(vec3 p, float grain_value){
	float uphill=smoothstep(5880.,7600.,-p.z+670.*(grain_value-.5));
	float shelf=smoothstep(-494.,-115.,p.y);
	return uphill*shelf*(1.-smoothstep(10000.,12600.,length(p.xz+vec2(.0,1600.))));
}

vec3 valley_air(vec3 source, vec3 point, float range_m, float drift, float facing){
	float low=smoothstep(127.,812.,-point.y+(drift-.5)*295.);
	vec3 shade=mix(vec3(.018,.055,.096),vec3(.171,.097,.132),drift);
	vec3 base=mix(source,shade,.23*low);
	float distant=1.-exp(-range_m*range_m*.000000009);
	vec3 haze=vec3(.159,.099,.174)+vec3(.123,.067,.057)*pow(facing,5.);
	return mix(base,haze,distant*.72);
}
