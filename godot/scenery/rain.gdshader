shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float elapsed;
uniform vec3 velocity;
uniform float intensity;
uniform float flash;
varying vec2 strip;
varying float light;

void vertex(){
	// Wrap world-space drops only beyond the edge of each visible sphere.
	vec4 seed=INSTANCE_CUSTOM;
	float size=seed.w;
	float span=INSTANCE_ID%3==2?39.:126.;
	vec3 drift=vec3(11.+seed.y*11.,-11.-11.*size,2.+seed.z*6.);
	vec3 offset=fract(seed.xyz+(drift*elapsed-CAMERA_POSITION_WORLD)/span)-.5;
	vec3 p=mat3(VIEW_MATRIX)*(offset*span);
	vec3 speed=mat3(VIEW_MATRIX)*(drift-velocity);
	float d=-p.z;
	float fade=(1.-smoothstep(.37,.50,length(offset)))*smoothstep(1.4,6.5,d);
	strip=vec2(VERTEX.x,.5+.5*VERTEX.y);
	light=0.;
	if(fade<=0.){
		POSITION=vec4(2.,2.,2.,1.);
	}else{
		vec2 screen=p.xy/d;
		vec2 motion=speed.xy+screen*speed.z;
		float travel=length(motion);
		float lens=abs(PROJECTION_MATRIX[1][1]);
		float shutter=min(.006+.011*size,.16*d/(lens*travel+.01));
		shutter=min(shutter,.31*d/max(.01,-speed.z));
		float clear=mix(.075,1.,smoothstep(.18,.84,length(screen)*lens));
		float broad=1.-smoothstep(3.,29.,d);
		float width=.00107+.00106*size+.0013*broad;
		vec2 across=vec2(-motion.y,motion.x)/max(.01,travel);
		p-=speed*(1.-strip.y)*shutter;
		p.xy+=across*(strip.x*width*(-p.z)/lens);
		light=intensity*fade*clear*(.134+.23*size*size*size+.056*broad)*smoothstep(0.,3.,travel);
		POSITION=PROJECTION_MATRIX*vec4(p,1.);
	}
}

void fragment(){
	float head=smoothstep(0.,.77,strip.y)*(1.-smoothstep(.85,1.,strip.y));
	float edge=1.-smoothstep(.0,1.,abs(strip.x));
	ALBEDO=vec3(.57,.75,.99)+vec3(.84,1.06,1.38)*flash;
	ALPHA=light*edge*(head*.82+.18*4.*strip.y*(1.-strip.y));
}
