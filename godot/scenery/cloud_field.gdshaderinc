// Shared by the sky march and transient illumination.
vec4 field_at(vec3 p,vec2 turn,float cover) {
	vec2 q = p.xz;
	float h = (p.y-720.)/5700.;
	vec4 field = vec4(0.);
	if(cover<.999)field=textureLod(volume,vec3((q+deck)/26000.+.5,h),0.);
	if(cover>.001){
		q-=center+wind*vec2(9.,2.);
		vec2 storm = vec2(turn.x*q.x-turn.y*q.y,turn.y*q.x+turn.x*q.y);
		vec4 wall = textureLod(front,vec3(storm/26000.+.5,h),0.);
		field=mix(field,wall,cover);
	}
	field.r=shaped_cloud(field.r,p.xz-wind*vec2(9.,2.));
	return field;
}

float billow(vec4 n) {
	return dot(n-.49,vec4(.24,.43,.305,.112));
}
