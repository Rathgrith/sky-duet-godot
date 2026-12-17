// Concentric curtains. Parameterise a fold by horizontal direction, never
// screen UV or longitude, so the colours meet on both sides of the pole.
// Both passes use the simulation clock. Photo mode holds the reflection too.
vec3 polar_air(float h) {
	return vec3(.0018,.0038,.016)+vec3(.014,.041,.105)*exp(-max(h,0.)*6.9)
		+vec3(.021,.022,.029)*exp(-abs(h)*35.);
}
vec3 ribbon(vec2 axis,float altitude,float phase,float t,float frequency,float softness){
	float yaw=axis.x*.79+axis.y*.56;
	vec2 drift=vec2(t*.25,t*.065);
	vec3 swirl=textureLod(detail,vec3(axis*.47+drift,phase+t*.106),0.).rgb-.5;
	float fold=dot(axis,vec2(4.73,2.1))+1.78*swirl.r+phase*11.+t*.7;
	float wave=sin(fold+.47*sin(2.7*fold+phase*21.+t));
	vec2 u=axis*frequency+drift+vec2(swirl.g*.048+wave*.024,swirl.r*.038);
	vec3 twists=textureLod(detail,vec3(u*.91,phase+t*.22),0.).rgb-.5;
	float base=.125+.051*wave+.076*swirl.x+.058*twists.y+.016*sin(fold*3.+t);
	float a=altitude-base;
	float h=max(a,0.);
	float width=.011+softness+.072*h;
	// The soft upper ends fan away from the field lines.
	vec2 lean=vec2(.057,-.099)*h;
	vec2 beam_uv=u+lean+twists.xy*.023;
	float beam=textureLod(detail,vec3(beam_uv*6.3+drift*1.3,phase+.22+t*.087),0.).g;
	float filament=textureLod(detail,vec3((beam_uv+lean*.11)*17.3-drift,phase+.53),0.).r;
	float power=.14+.99*smoothstep(.13,.84,swirl.y+.53+twists.r*.65+wave*.18);
	float rays=.38+1.57*beam*beam+(.55-softness*7.)*(filament-.5);
	float glow=smoothstep(-width,width*.87,a)*exp(-h*(8.6-2.7*swirl.g-3.8*twists.b));
	glow*=rays*power;
	glow+=.132*exp(-abs(a+.008)*21.)*power;
	float tip=smoothstep(.014,.231,h+swirl.y*.051);
	vec3 jade=mix(vec3(.017,.34,.21),vec3(.028,.34,.53),smoothstep(.04,.98,yaw+swirl.z));
	vec3 violet=mix(vec3(.18,.055,.48),vec3(.47,.042,.247),smoothstep(.04,.75,swirl.x+twists.y+.28));
	return mix(jade,violet,tip)*glow;
}
vec3 borealis(vec3 d,float clock,float rough){
	if(d.y<.0||d.y>.93)return vec3(.0);
	vec2 axis=d.xz*inversesqrt(max(.0001,dot(d.xz,d.xz)));
	// Perspective makes the nearer drape climb into the zenith. A much
	// lower blue-green layer curls behind it above the opposite bank.
	float t=clock*.015;
	float top=.139+.109*sin(2.91*axis.x+2.53*axis.y+t*.35+.94)+.068*sin(3.73*axis.x+1.11*axis.y+t*.74);
	vec3 light=ribbon(axis,d.y-top,.39,t,1.41,rough);
	vec3 far=ribbon(axis,d.y*1.47+.033,.73,-t*.67,1.86,rough);
	light+=far*vec3(.45,.53,.71);
	return light*smoothstep(.0,.064,d.y)*(1.-smoothstep(.66,.93,d.y));
}
