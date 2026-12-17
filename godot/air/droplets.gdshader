shader_type spatial;
render_mode blend_add,unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform vec3 velocity;
uniform vec3 mist;
uniform float amount;
uniform float clock;
uniform bool glide;
uniform vec3 flow;
uniform float wake;
uniform vec3 sun;
uniform vec3 focus;
uniform vec2 target;
varying vec4 stream;
void vertex(){
	vec4 grain=INSTANCE_CUSTOM;
	vec2 corner=VERTEX.xy;
	vec3 drift=glide?vec3(-3.6,-.43,-1.24):vec3(-8.,-.4,-2.);
	float tile=glide?50.:166.;
	vec3 world=mod(tile*(grain.xyz-.5)+drift*clock-CAMERA_POSITION_WORLD+tile*.5,tile)-tile*.5;
	vec3 p=mat3(VIEW_MATRIX)*world;
	float r=length(world);
	vec3 swirl=cross(flow,world)*.073;
	vec3 air=flow*(.72+.47*grain.w)+swirl;
	vec3 v=mat3(VIEW_MATRIX)*(glide?velocity-drift-air*(wake*68.):velocity);
	v*=glide?.0043+.0087*grain.w:.010+.019*grain.w;
	vec2 axis=v.xy*p.z-p.xy*v.z;
	vec2 n=vec2(-axis.y,axis.x)/max(.0001,length(axis));
	float z=max(.1,-p.z);
	float size=1./(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
	float alpha,width,sparkle=0.;
	if(glide){
		float fade=(1.-smoothstep(15.,24.5,r))*smoothstep(2.3,6.8,-p.z);
		vec2 at=p.xy/z;
		float reach=.54*length(axis)/(z*z);
		vec2 gap=abs(at-focus.xy)-vec2(.75,1.18)*focus.z;
		fade*=smoothstep(.01,.104,max(gap.x,gap.y)-reach);
		fade*=smoothstep(.09,.235,length(at)-reach);
		fade*=smoothstep(.079,.186,length(at-target)-reach);
		fade*=smoothstep(0.,.27,amount-grain.w*.52+.21);
		float shine=max(0.,dot(world,sun)/max(.1,r));
		sparkle=pow(shine,7.)+.32*pow(grain.w,6.);
		width=max(.0036+.0035*grain.w,z*2.69*size)*(1.+sparkle*.31);
		alpha=fade*amount*(.095+.21*grain.w);
	}else{
		float fade=(1.-smoothstep(49.,81.,r))*smoothstep(6.,17.,-p.z)*smoothstep(.0,.3,amount-grain.w*.52+.16);
		fade*=smoothstep(.17,.65,length(PROJECTION_MATRIX[0].x*p.xy)/max(1.,-p.z));
		width=max(.014+.024*grain.w,-p.z*2.43*size);
		alpha=fade*amount*(.08+.18*grain.w);
	}
	p.xy+=corner.y*width*n;
	p+=corner.x*v*.5;
	POSITION=PROJECTION_MATRIX*vec4(p,1.);
	stream=vec4(corner,alpha,sparkle);
}
void fragment(){
	float x=stream.x;
	float alpha=(1.-smoothstep(0.,1.,abs(stream.y)))*(1.-x*x);
	ALBEDO=mist+vec3(1.35,1.,.59)*stream.w;
	ALPHA=stream.z*alpha*(glide?1.+.34*x:1.);
}
