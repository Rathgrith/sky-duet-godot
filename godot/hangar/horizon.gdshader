shader_type sky;
uniform sampler2D moon : source_color, filter_linear_mipmap;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
uniform float dusk = 0.0;
uniform float night = 0.0;
uniform float clock = 0.0;
uniform float ocean = 0.0;
uniform vec3 light_dir = vec3(-.26,.16,.953);

float hash1(vec2 p) {
	vec3 h=fract(p.xyx*vec3(.14369,.16743,.17791));
	h+=dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
float noise(vec2 uv){return texture(field,uv).r;}
float surface(vec2 p){
	return noise(p*.25)*.67+noise(p*.89)*.22+noise(p*1.73)*.11;
}
void sky(){
	vec3 dir=EYEDIR;
	float y=dir.y;
	float h=max(.0,y);
	float sun=clamp(dot(dir,light_dir),.0,1.);
	vec3 sky_day=mix(vec3(.074,.319,.72),vec3(.008,.037,.185),smoothstep(.06,1.,h));
	vec3 sky_late=mix(vec3(1.2,.27,.078),vec3(.103,.045,.159),smoothstep(.0,.39,h));
	vec3 midnight=mix(vec3(.022,.058,.151),vec3(.002,.004,.036),smoothstep(.0,.34,h));
	vec3 horizon=mix(mix(vec3(.67,.84,1.),vec3(1.46,.55,.21),dusk),vec3(.03,.116,.187),night);
	vec3 color=mix(mix(sky_day,sky_late,dusk),midnight,night);
	vec3 shine=mix(mix(vec3(1.2,.9,.51),vec3(1.,.49,.17),dusk),vec3(.216,.354,.647),night);
	color=mix(color,horizon,exp(-h*13.));
	if(y>-.01){
		vec2 uv=dir.xz/(.06+h);
		float thin=noise(uv*vec2(.022,.074)+vec2(clock*.001,0.));
		float streak=noise(uv*vec2(.13,.45)+thin*.39);
		float cirrus=smoothstep(.487,.69,thin*.79+streak*.21)*smoothstep(.005,.16,y);
		color+=mix(vec3(.35,.331,.35),vec3(.009,.022,.035),night)*cirrus;
		if(night>.005){
			vec2 s=uv*61.;
			float star=hash1(floor(s));
			float point=smoothstep(.983,1.,star)*(1.-smoothstep(.04,.29,length(fract(s)-.5)));
			float ribbon=.27+.063*sin(5.8*dir.x+clock*.04)+.074*sin(3.1*dir.z);
			float band=exp(-abs(y-ribbon)*17.)*smoothstep(.065,.138,y);
			float veil=noise(vec2(dir.x*2.6+clock*.004,dir.z*.52+y*.23));
			color+=night*(point*vec3(.91,.924,1.)+vec3(.024,.41,.312)*band*veil);
		}
		float halo=max(0.,1.-sun);
		color+=shine*(.0024/(halo+.004)+.00017/(halo+.00011));
		vec3 axis=normalize(cross(light_dir,vec3(0.,1.,0.)));
		vec2 delta=vec2(dot(axis,dir),dot(cross(axis,light_dir),dir));
		float r=length(delta);
		if(sun>.9 && r<.059) {
			float disc=1.-smoothstep(.055,.057,r);
			float lunar=texture(moon,.5+delta*8.70).r;
			color=mix(color,vec3(.31,.49,.84)*(.45+lunar*3.6),night*disc);
			color+=shine*(1.-night)*11.*(1.-smoothstep(.012,.015,r));
		}
	}
	if(y<.018){
		vec2 p=dir.xz/(.039+abs(y));
		vec2 base=p*.29+vec2(.003,-.001)*clock;
		float shade=surface(base);
		float top=surface(base+shade*.11);
		float bank=smoothstep(.382,.631,top);
		float sunlit=clamp(.45+(top-surface(base+vec2(.043,-.011)))*7.9,0.,1.);
		vec3 clouds=mix(vec3(.139,.284,.473),vec3(.99,1.12,1.3),bank*.61+sunlit*.39);
		clouds=mix(clouds,clouds*vec3(1.12,.51,.45),dusk);
		clouds=mix(clouds,clouds*vec3(.035,.064,.142),night);
		vec3 reflection=mix(vec3(.013,.208,.342),vec3(.005,.017,.064),night);
		float glint=noise(p*vec2(.25,3.1)+clock*.002);
		float scatter=pow(clamp(dot(vec3(dir.x,-y,dir.z),light_dir),0.,1.),112.);
		vec3 sea=reflection*(.54+.62*glint)+shine*scatter*smoothstep(.44,.59,glint);
		vec3 low=mix(clouds,sea,ocean);
		color=mix(low,color,smoothstep(-.096,.018,y));
	}
	COLOR=color;
}
