shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D history : filter_nearest, repeat_disable;
uniform sampler3D noiseMap : filter_linear, repeat_enable;
uniform sampler3D volume : filter_linear, repeat_enable;
uniform vec3 mistLight;
uniform vec2 deck;
uniform float wind;
uniform float lift;
uniform bool valley;
uniform float clock;
uniform float motion;
uniform vec3 observer;
varying vec4 path;
varying vec3 nrm;
varying vec3 ember;
varying vec3 noiseAt;
varying float sun;
vec4 read_cell(int row,int cursor,int j){
	return texelFetch(history,ivec2(2+(cursor+70-j)%70,row),0);
}
vec3 weather(vec3 p) {
	vec2 xz=p.xz+deck+wind*vec2(9.,2.);
	float height=p.y-lift;
	vec3 air=textureLod(volume,vec3(xz/26000.+.5,clamp((height-720.)/5700.,.018,.98)),0.).rgb;
	float sky=step(720.,height)*(1.-step(6420.,height));
	if(valley) sky*=smoothstep(2340.,3410.,p.y);
	return mix(vec3(0.,1.,1.),air,sky);
}
void vertex(){
	int row=int(UV.y+.5);
	vec4 state=texelFetch(history,ivec2(0,row),0);
	int cursor=int(state.x+.5);
	int count=int(state.y+.5);
	if(count<2) {
		POSITION=vec4(2.,2.,2.,1.);
	} else {
		int j=min(int(UV.x+.5),count-1);
		vec4 info=texelFetch(history,ivec2(1,row),0);
		vec4 p=read_cell(row,cursor,j);
		vec3 axis=read_cell(row,cursor,max(j-1,0)).xyz-read_cell(row,cursor,min(j+1,count-1)).xyz;
		axis=dot(axis,axis)<.00001?vec3(0.,0.,-1.):normalize(axis);
		vec3 across=normalize(cross(abs(axis.y)<.94?vec3(0.,1.,0.):vec3(0.,0.,1.),axis));
		vec3 radial=across*VERTEX.x+cross(axis,across)*VERTEX.y;
		float age=max(0.,clock-p.w);
		float u=age/state.z;
		float pulse=p.w*14.2+float(row)*2.764;
		float t=age*smoothstep(0.,.29,age);
		vec3 world=p.xyz+vec3(-6.35,age*1.74,-1.53)*t;
		world+=t*motion*vec3(1.04*sin(pulse)+.59*sin(pulse*2.64),1.46*cos(pulse*.97),.76*sin(pulse*.73));
		float d=length(observer-world);
		float r=(.48+age*(2.19+1.33*age))*(.31+.69*smoothstep(16.,186.,d))*state.w;
		r*=1.+(.084*sin(pulse*2.46)+.143*cos(pulse*.923))*smoothstep(.02,.43,u);
		float alpha=info.a*(1.-smoothstep(.06,1.,u))*(1.-.23*u);
		alpha*=smoothstep(6.,37.,d)*(1.-smoothstep(3100.,6400.,d));
		vec3 v=(VIEW_MATRIX*vec4(world,1.)).xyz;
		float depth=max(.0,-v.z);
		float px=max(.00001,2.*depth/(VIEWPORT_SIZE.y*PROJECTION_MATRIX[1][1]));
		float w=clamp(max(r,px*1.65),0.,depth*.026);
		float cover=clamp(r/max(.001,w),.24,1.);
		float nearEye=smoothstep(5.+8.*r,17.+26.*r,depth);
		vec3 normalEye=mat3(VIEW_MATRIX)*radial;
		float frontal=clamp(dot(normalEye,-v)/max(length(v),.01),0.,1.);
		vec3 air=weather(world);
		float density=air.r+weather(mix(CAMERA_POSITION_WORLD,world,.52)).r;
		float shade=exp2(-length(v)*(.00022+.009*density));
		sun=.44+.43*air.g+.13*air.b;
		path=vec4(age,pulse*.876,nearEye*alpha*shade*cover,frontal);
		ember=info.rgb;
		nrm=radial;
		noiseAt=radial*.18+vec3(path.y*.83,age*.25,path.y*.34-age*.17);
		POSITION=PROJECTION_MATRIX*vec4(v+normalEye*w,1.);
	}
}
void fragment(){
	if(path.w<.001 || path.z<.001) discard;
	float age=path.x;
	vec3 cloud=texture(noiseMap,noiseAt).rgb;
	vec3 billow=texture(noiseMap,noiseAt*2.83+vec3(0.,age*.12,0.)).rgb;
	float swell=smoothstep(.015,.27,age);
	float turbulence=.72*(cloud.r-.51)+.53*(cloud.g-.5)+.28*(billow.r-.48);
	float detail=clamp(.84+1.78*turbulence,.07,1.12);
	// Tangential views become fleecy at the edges. The core stays
	// narrower and brighter than the shaded vapour round it.
	float edge=smoothstep(.0,.53,path.w+.28*turbulence*swell);
	float shaft=smoothstep(.46,.96,path.w+.12*turbulence);
	float mass=(.41+.59*edge)*mix(1.,detail,swell);
	float lit=clamp(.54+dot(nrm,vec3(.19,.38,-.08))+.42*turbulence,.16,1.);
	vec3 tint=mix(vec3(.19,.235,.32),vec3(1.13,1.08,1.),lit);
	vec3 veil=mistLight*sun*tint;
	float heat=1.-smoothstep(.0,.32,age);
	// Cool trails retain a shadowed outer roll against lit cloud, and
	// a pale core against the dark valley. Warm exhaust is unchanged.
	float ice=smoothstep(.60,.80,ember.g)*smoothstep(.8,1.,ember.b);
	vec3 rim=vec3(.23,.46,.63)+lit*vec3(.19,.21,.23);
	veil=mix(veil,veil*mix(rim,vec3(.82,1.04,1.16),shaft)+vec3(.01,.05,.075)*shaft,ice);
	vec3 vapor=veil*(.81+.31*shaft)+ember*heat*(.26+shaft*.41);
	float gleam=heat*heat*(1.-smoothstep(.01,.065,age));
	vec3 color=mix(vapor,ember*2.62+vec3(1.2,1.05,.74),gleam*shaft);
	ALBEDO=color;
	ALPHA=min(.93,mass*path.z*(.88+.17*shaft));
}
