shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;
uniform sampler2D track:filter_nearest,repeat_disable;
uniform sampler2D drops:filter_nearest,repeat_disable;
uniform sampler3D field:filter_linear,repeat_enable;
uniform int start;
uniform float moment;
uniform float level;
uniform float night;
varying vec4 wave;
varying float kind;
void vertex(){
	int count=textureSize(track,0).x;
	int row=(start-INSTANCE_ID+count)%count;
	int pair=(row+count-1)%count;
	int idx=VERTEX.y>.5?pair:row;
	vec4 base=texelFetch(track,ivec2(idx,0),0);
	vec4 move=texelFetch(track,ivec2(idx,1),0);
	float t=max(.001,moment-base.z);
	float k=move.z;
	float side=sign(VERTEX.x);
	float x=abs(VERTEX.x);
	float fade=smoothstep(0.,.045,t)*(1.-smoothstep(.45,1.84,t))*k;
	float rise=k*smoothstep(.0,.113,t)*exp(-3.8*t);
	float phase=move.w*.42+side*3.9;
	float swell=1.+.27*cos(phase*.62)+.19*sin(phase*1.4);
	float lift=exp(-80.*(x-.71)*(x-.71))*(.21+2.9*rise*swell)*(1.-smoothstep(.0,1.84,t));
	float r=VERTEX.x*(3.5+sqrt(t)*(16.+7.*k)+.51*swell);
	float shift=5.8*(1.-smoothstep(.0,.8,t));
	float radius=.0;
	kind=VERTEX.z;
	if(kind>.5){
		int id=(int(round(base.z*90.))*7+int(kind)-1+(side>0.?213:0))%480;
		vec4 seed=texelFetch(drops,ivec2(id,0),0);
		lift=t*((9.+28.*seed.x)*k-42.*t);
		r=side*(3.5+2.9*seed.y+(11.+36.*seed.z)*t);
		shift=4.24+(seed.w-.5)*5.;
		fade*=1.-smoothstep(.18,.84,t);
		radius=mod(kind,2.)<.5?(.72+1.21*seed.w)*(.69+rise+t)*.74:.028+.052*seed.y;
		fade*=smoothstep(.0,.22,lift);
	}
	vec2 plane=base.xy+move.xy*r+vec2(move.y,-move.x)*shift;
	vec3 pos=vec3(plane.x,level+.043+lift,plane.y);
	VERTEX=(VIEW_MATRIX*vec4(pos,1.)).xyz;
	if(kind>.5){
		VERTEX.xy+=UV*vec2(radius,radius*.91);
	}else if(texelFetch(track,ivec2(row,0),0).w!=texelFetch(track,ivec2(pair,0),0).w){
		VERTEX=vec3(0.,0.,1.);
		fade=.0;
	}
	wave=vec4(side*x,move.w,t,fade);
}
void fragment(){
	if(kind>.5){
		float dist=dot(UV,UV);
		if(dist>=1. || wave.w<.001) discard;
		float f=texture(field,vec3(UV*.39+wave.y*.02,wave.z*.62)).g;
		bool mist=mod(kind,2.)<.5;
		ALBEDO=mix(vec3(.68,.88,1.),vec3(.08,.18,.44),night)*(mist?1.02:1.6);
		ALPHA=wave.w*(1.-dist)*(mist?.058+f*.255:.58);
	}else{
		float side=abs(wave.x);
		vec3 uv=vec3(wave.y*.028,wave.x*1.15,wave.z*.36);
		vec3 body=texture(field,uv).rgb;
		vec3 foam=texture(field,uv*3.57+body*.43).rgb;
		float seed=body.g*.32+foam.b*.24+.44*foam.r;
		float crest=side+.13*(foam.r-.5)+.19*(body.r-.5);
		float d=abs(crest-.7);
		float lip=exp(-d*d*79.);
		float turbulence=smoothstep(.27,.81,seed+.19*body.r);
		float lace=smoothstep(.36,.69,seed-.33*d+.11*lip);
		float edge=1.-smoothstep(.77,1.,side);
		float strength=wave.w*edge*(.12*turbulence+lace*.96+.17*lip);
		vec3 light=mix(vec3(.71,.86,.94),vec3(.088,.19,.299),night);
		vec3 cold=mix(vec3(.018,.16,.21),vec3(.018,.05,.095),night);
		ALBEDO=mix(cold,light,smoothstep(.09,1.,.32*turbulence+.25*lip+.6*lace));
		ALPHA=clamp(strength,.0,.81);
	}
}
