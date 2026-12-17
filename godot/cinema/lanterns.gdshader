shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, fog_disabled;

// The shrine's original lantern batch, with a soft falloff when the camera
// crosses a seal at close range. Only the large ignition lights are dimmed.
uniform float ignition;
varying vec3 radiance;
varying float style;

void vertex(){
	vec4 eye=MODELVIEW_MATRIX[3];
	float width=INSTANCE_CUSTOM.x*length(MODEL_MATRIX[0].xyz);
	style=INSTANCE_CUSTOM.y;
	float phase=INSTANCE_CUSTOM.z;
	float blink=.89+.11*sin(TIME*3.4+phase);
	if(style==2.)blink=.12+.88*smoothstep(.73,.98,cos(TIME*3.8+phase*.16));
	if(style==3.)blink=.82+.15*sin(TIME*24.7+INSTANCE_CUSTOM.w);
	if(style==4.)blink=.83+.19*sin(TIME*6.);
	float px=width*abs(PROJECTION_MATRIX[1][1])*.5*VIEWPORT_SIZE.y/max(1.,-eye.z);
	eye.xy+=VERTEX.xy*width*clamp(2./max(.1,px),1.,2.5);
	eye.z+=min(1.,width*.035);
	POSITION=PROJECTION_MATRIX*eye;
	float gain=mix(1.,.12+.74*ignition,smoothstep(16.,48.,width));
	radiance=COLOR.rgb*8.*blink*smoothstep(.32,1.34,px)*gain;
}
void fragment(){
	vec2 p=UV-.5;
	float d=dot(p,p);
	float hot=exp(-d*74.)+.175*exp(-d*16.);
	ALBEDO=radiance*hot;
	if(style>2.5)ALBEDO+=radiance*.16*exp(-d*11.)+vec3(1.74,1.1,.57)*exp(-d*175.);
	ALPHA=1.-smoothstep(.11,.248,d);
}
