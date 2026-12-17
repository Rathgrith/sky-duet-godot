shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float beat;
uniform vec2 loss;
uniform bool transport;
uniform float escort_alpha=1.;
varying float tail;
varying vec4 glare;
void vertex(){
	vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	float far_gain=smoothstep(100.,730.,-p.z);
	float intensity=1.;
	float span=UV2.x;
	tail=UV2.y;
	if(transport){
		float pixel=2.*max(.0,-p.z)/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
		span=2.*min(max(span,pixel*(tail>.5?3.:2.7)),VIEWPORT_SIZE.y*.29*pixel);
		intensity=UV2.y>0.?(.59+.41*sin(beat*.5)):(.35+.65*pow(.5+.5*cos(beat),9.));
	}else {
		span*=1.+.78*far_gain;
		intensity=(.61+.23*far_gain)*(1.-(VERTEX.x<0.?loss.x:loss.y));
		if(UV2.y>.5) intensity=.47*(1.-far_gain);
	}
	p.xy+=(UV-.5)*span;
	p.z+=.38;
	glare=vec4(COLOR.rgb,intensity);
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float fog=pow(max(0.,1.-r),3.);
	float fan=pow(max(0.,1.-length(p*vec2(.88,9.))),2.);
	float spark=1.-smoothstep(.01,.19,r);
	ALBEDO=glare.rgb*2.3+vec3(1.,.91,.72)*spark;
	ALPHA=glare.a*(.72*fog+.37*fan+spark);
	if(transport){
		vec3 tint=OUTPUT_IS_SRGB?glare.rgb:glare.rgb*glare.rgb;
		float rr=dot(p,p);
		float power=glare.a*escort_alpha;
		if(tail>.5){
			float core=exp(-rr*28.);
			float stars=exp(-abs(p.x*p.y)*152.)*pow(max(0.,1.-r),1.87);
			ALBEDO=tint*1.89+vec3(3.)*core;
			ALPHA=power*(stars+exp(-rr*13.));
		}else{
			ALBEDO=tint*1.86;
			ALPHA=power*(max(0.,exp(-rr*5.8)-.003)+exp(-rr*29.)*.78);
		}
	}
}
