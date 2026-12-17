shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, fog_disabled;
uniform bool lamps;
uniform sampler2D disc : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint;
uniform float aperture;
uniform float spin;
varying vec3 radiance;
varying float style;
void vertex(){
	radiance=tint;
	style=.0;
	if(lamps){
		vec4 eye=MODELVIEW_MATRIX[3];
		float size=INSTANCE_CUSTOM.x*length(MODEL_MATRIX[0].xyz);
		style=INSTANCE_CUSTOM.y;
		float phase=INSTANCE_CUSTOM.z;
		float blink=.89+.11*sin(TIME*3.4+phase);
		if(style==2.)blink=.12+.88*smoothstep(.73,.98,cos(TIME*3.8+phase*.16));
		if(style==3.)blink=.82+.15*sin(TIME*24.7+INSTANCE_CUSTOM.w);
		if(style==4.)blink=.83+.19*sin(TIME*6.);
		float pixel_size=size*abs(PROJECTION_MATRIX[1][1])*.5*VIEWPORT_SIZE.y/max(1.,-eye.z);
		float scale=clamp(2./max(.1,pixel_size),1.,2.5);
		eye.xy+=VERTEX.xy*size*scale;
		eye.z+=min(1.,size*.035);
		POSITION=PROJECTION_MATRIX*eye;
		radiance=COLOR.rgb*8.*blink*smoothstep(.32,1.34,pixel_size);
	}else{
		float a=TIME*spin;
		mat2 roll=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy=roll*VERTEX.xy;
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
}
void fragment(){
	vec2 p=UV-.5;
	float d=dot(p,p);
	if(lamps){
		float hot=exp(-d*74.)+.175*exp(-d*16.);
		if(style>2.5){
			hot+=.16*exp(-d*11.);
			ALBEDO=radiance*hot+vec3(1.74,1.1,.57)*exp(-d*175.);
		}else{
			ALBEDO=radiance*hot;
		}
		ALPHA=1.;
	}else{
		float radius=length(p)*2.;
		float cover=texture(disc,UV).r;
		float mask=aperture>.0?smoothstep(aperture,aperture+.003,radius):1.;
		ALBEDO=radiance*cover;
		ALPHA=mask;
	}
}
