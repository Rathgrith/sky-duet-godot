shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D clouds : filter_linear, repeat_disable;
uniform vec2 progress;
varying vec2 stroke;
varying flat vec2 measure;
varying float power;
varying float width;

void vertex(){
	// Instance origin is the entry point, custom XYZ is the entire
	// three-dimensional segment. The X scale stores the arrival time.
	vec3 p=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	vec3 q=p+mat3(VIEW_MATRIX)*INSTANCE_CUSTOM.xyz;
	width=INSTANCE_CUSTOM.w;
	float delay=MODEL_MATRIX[0].x-1.;
	power=progress.x*smoothstep(delay,delay+.12,progress.y)*(.42+.58*width);
	if(min(-p.z,-q.z)<12. || power<.0001){
		POSITION=vec4(2.,2.,2.,1.);
	}else{
		vec2 axis=q.xy/-q.z-p.xy/-p.z;
		float span=length(axis);
		axis/=max(.0000001,span);
		vec3 v=mix(p,q,VERTEX.y*.5+.5);
		float scale=VIEWPORT_SIZE.y*.5*abs(PROJECTION_MATRIX[1][1]);
		float unit=-v.z/scale;
		float r=min(4.,.51+min(2.,3.8/unit)*width);
		float end=span*scale*.5/r;
		v.xy+=unit*r*(vec2(-axis.y,axis.x)*6.*VERTEX.x+axis*VERTEX.y);
		stroke=VERTEX.xy;
		measure=vec2(end,length(v));
		POSITION=PROJECTION_MATRIX*vec4(v,1.);
	}
}

void fragment(){
	float s=length(vec2(6.*stroke.x,max(0.,abs(stroke.y)*(measure.x+1.)-measure.x)));
	vec4 bank=textureLod(clouds,SCREEN_UV,0.);
	float depth=25000.*bank.b*bank.b;
	float through=1.-bank.a*smoothstep(-220.,870.,measure.y-depth);
	float channel=exp(-s*s*2.1/max(.08,width));
	float haze=exp(-s*.62)*.31;
	ALBEDO=(vec3(.87,1.64,2.84)*channel+vec3(.32,.78,2.04)*haze)*1.09*power*through*(1.-smoothstep(4.5,6.,s));
	ALPHA=1.;
}
