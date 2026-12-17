// The cabin depth buffer ends at the windscreen. The long-range world
// and overlaid gauges never take part in contact occlusion.
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,depth_test_disabled,fog_disabled,shadows_disabled;
uniform sampler2D trim_screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D trim_z : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool detail;
uniform vec4 light;
uniform float dip;
uniform mat3 eyes;
void vertex(){ POSITION=vec4(VERTEX.xy,1.,1.); }
float distance_m(float z,mat4 inv){
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.-1.;
	#endif
	return -(inv[2].z*z+inv[3].z)/(inv[2].w*z+inv[3].w);
}
void fragment(){
	float raw=textureLod(trim_z,SCREEN_UV,0.).r;
	if(raw<=0.)discard;
	vec4 scene=textureLod(trim_screen,SCREEN_UV,0.);
	if(scene.a<.97)discard;
	vec3 trim=scene.rgb;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	trim=pow(max(trim,vec3(0.)),vec3(2.2));
	#endif
	vec3 ray=eyes*vec3((SCREEN_UV-.5)*vec2(1.7777778,-1.),-1.);
	vec2 p=ray.xy*(2./max(.44,-ray.z));
	float front=smoothstep(.45,.81,-normalize(ray).z);
	float near_foot=1.-smoothstep(-.56,-.36,p.y);
	float recess=1.-smoothstep(.04,.28,dot(trim,vec3(.27,.55,.18)));
	trim+=recess*vec3(.003,.009,.014)*near_foot*front*exp(-3.*p.x*p.x);
	trim+=recess*vec3(.009,.022,.042)*light.w;
	float adapt=1.-smoothstep(.017,.155,max(max(trim.r,trim.g),trim.b));
	trim*=1.+dip*adapt*(.38+.66*light.y);
	if(detail){
		float z=distance_m(raw,INV_PROJECTION_MATRIX);
		vec2 px=vec2(.5625,1.)/max(z,.002);
		vec2 axis=vec2(.927184,.374607);
		float total=0.;
		for(int i=0;i<6;i++){
			float radius=max(z*2./VIEWPORT_SIZE.y,.008+.009*float(i));
			vec2 delta=px*radius*axis;
			vec2 dz=z-vec2(distance_m(textureLod(trim_z,SCREEN_UV+delta,0.).r,INV_PROJECTION_MATRIX),
			                 distance_m(textureLod(trim_z,SCREEN_UV-delta,0.).r,INV_PROJECTION_MATRIX));
			vec2 pair=dz*inversesqrt(vec2(radius*radius)+dz*dz);
			float separation=max(abs(dz.x),abs(dz.y));
			total+=max(0.,pair.x+pair.y-.104)*(1.-smoothstep(.084,.186,separation));
			axis=mat2(vec2(.362375,.932032),vec2(-.932032,.362375))*axis;
		}
		float shade=min(.43,.105*total);
		trim*=1.-(1.-smoothstep(.08,.45,max(max(trim.r,trim.g),trim.b)))*shade;
	}
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	trim=pow(max(trim,vec3(0.)),vec3(.454545));
	#endif
	ALBEDO=trim;
	ALPHA=1.;
}
