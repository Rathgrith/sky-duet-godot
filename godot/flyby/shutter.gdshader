shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D opaque_color : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 shutter;
uniform float depth_jet;
uniform vec3 pod;
void vertex(){ POSITION=vec4(VERTEX.xy,1.,1.); }
float relative(vec2 uv,mat4 inverse_projection,float z){
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.-1.;
	#endif
	vec4 p=inverse_projection*vec4(uv*2.-1.,z,1.);
	return min(12.,-p.z/(max(.000001,p.w)*depth_jet));
}
void fragment(){
	vec2 uv=SCREEN_UV;
	float z=relative(uv,INV_PROJECTION_MATRIX,textureLod(scene_depth,uv,0.).r);
	float amount=smoothstep(.23,.72,abs(1.-z));
	vec2 gap=uv-pod.xy;
	gap.x*=VIEWPORT_SIZE.x/VIEWPORT_SIZE.y;
	amount*=smoothstep(.36,1.,length(gap)/pod.z);
	if(amount<.008) discard;
	float noise=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5;
	vec2 delta=shutter*amount/16.;
	vec3 color=textureLod(opaque_color,uv,0.).rgb;
	float total=1.;
	for(int i=-8;i<=8;i++){
		if(i==0)continue;
		vec2 pt=uv+(float(i)+noise)*delta;
		float dz=relative(pt,INV_PROJECTION_MATRIX,textureLod(scene_depth,pt,0.).r);
		float weight=1.-smoothstep(.08,.36,abs(dz-z));
		total+=weight;
		color+=textureLod(opaque_color,pt,0.).rgb*weight;
	}
	ALBEDO=color/total;
	ALPHA=1.;
}
