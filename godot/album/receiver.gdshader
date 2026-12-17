shader_type spatial;
render_mode cull_disabled, depth_draw_never, depth_test_disabled, unshaded, fog_disabled;
uniform sampler2D distance_buffer:hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D silhouette:source_color,filter_nearest,repeat_disable;
uniform sampler2D ripples:filter_linear,repeat_enable;
uniform vec4 aircraft;
uniform float level;
uniform bool night;

void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

// The transparent viewport may retain bright RGB outside the airframe.
// Filter premultiplied samples to keep the waterline free of white fringes.
vec4 silver(vec2 uv){
	vec4 sample_jet=texture(silhouette,uv);
	return vec4(sample_jet.rgb*sample_jet.a,sample_jet.a);
}
void fragment(){
	float depth=textureLod(distance_buffer,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(SCREEN_UV,depth)*2.-1.;
	#else
	vec3 ndc=vec3(SCREEN_UV*2.-1.,depth);
	#endif
	vec4 view=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 ray=mat3(INV_VIEW_MATRIX)*view.xyz/max(.000001,view.w);
	vec3 direction=normalize(ray);
	vec3 p=CAMERA_POSITION_WORLD+ray;
	if(direction.y>=0. || abs(p.y-level)>.045+length(ray)*.00044)discard;
	vec2 q=p.xz-aircraft.xz;
	vec2 a=texture(ripples,q*vec2(.067,.134)).rg-.5;
	vec2 b=texture(ripples,q*.48).ba-.5;
	vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
	uv+=(a+.55*b)*vec2(.009,.029);
	vec4 ink=silver(uv);
	ink=.56*ink+.22*(silver(uv+vec2(.0003,.0028))+silver(uv-vec2(.0003,.0028)));
	ink.rgb/=max(.0001,ink.a);
	float grazing=1.-smoothstep(.06,.71,abs(direction.y));
	float room=1.-smoothstep(167.,475.,length(aircraft.xyz-CAMERA_POSITION_WORLD));
	ALBEDO=ink.rgb*vec3(.77,.87,.98)*(.87+.29*a.x)*(night?1.04:.65);
	ALPHA=smoothstep(.08,.94,ink.a)*room*(.19+.51*grazing);
}
