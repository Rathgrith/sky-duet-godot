// Linear airlight shared by the rock face and the canopy. The flight
// camera already composites clouds, so never apply environment fog twice.
vec3 gorge_sky(vec3 source, float h, float depth, float wisps, float moon){
	float low=smoothstep(127.,812.,-h+wisps*295.);
	float distant=1.-exp(-depth*depth*.000000016);
	vec3 shade=mix(vec3(.018,.055,.096),vec3(.171,.097,.132),wisps+.5);
	source=mix(source,shade,.27*low);
	if(moon>.5){
		source*=vec3(.18,.169,.311);
		source+=vec3(.005,.013,.033)*low;
		return mix(source,vec3(.032,.035,.094),distant*.95);
	}
	return mix(source,vec3(.169,.103,.173),distant*.91);
}

vec3 gorge_scatter(vec3 color,vec3 p,vec3 eye,float sunlit,float drift,float moon){
	float y=min(eye.y,p.y);
	float span=length(eye-p);
	if(y>7.||span<38.)return color;
	float through=clamp((7.-y)/max(1.,abs(eye.y-p.y)),0.,1.);
	float lit=mix(sunlit,1.,.36*through);
	float facing=max(0.,dot((p-eye)/span,vec3(.381,.247,-.892)));
	float scatter=.018+.044*pow(facing,4.)+.046*pow(facing,14.);
	float density=(1.-exp(-min(3200.,span*through)*.00078))*(1.-smoothstep(-273.,7.,y))*(.69+.59*drift);
	vec3 light_tint=mix(vec3(1.,.566,.34),vec3(.088,.167,.379),moon);
	return color*(1.-density*(.154-.131*lit))+light_tint*lit*scatter*density;
}

uniform sampler2D lamps : filter_linear_mipmap, repeat_disable;
vec3 lantern_bounce(vec3 p,float depth,float moon){
	vec2 uv=(p.xz+vec2(0.,3800.))/12288.+.5;
	vec4 h=(vec4(p.y)-vec4(-512.,-269.,-101.,45.))*vec4(.011,.009,.012,.009);
	vec4 weight=exp2(-h*h);
	vec4 spill=textureLod(lamps,uv,1.24)+textureLod(lamps,uv,2.74)*.92;
	float f=dot(spill,weight);
	return vec3(.64,.196,.046)*f*(.16+.84*moon)*(1.-smoothstep(1900.,6900.,depth));
}
