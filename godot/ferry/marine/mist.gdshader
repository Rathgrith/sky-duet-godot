shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_premul_alpha;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float water;
varying vec4 state;
varying vec2 local;
varying float height;
varying float range;

void vertex(){
	state=INSTANCE_CUSTOM;
	local=VERTEX.xy;
	vec4 eye=MODELVIEW_MATRIX[3];
	range=length(eye.xyz);
	vec2 span=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	if(state.z>=3.5){span+=vec2(range*.011);}
	height=MODEL_MATRIX[3].y-water+dot(VIEW_MATRIX[1].xy,local*span);
	eye.xy+=local*span;
	POSITION=PROJECTION_MATRIX*eye;
}

void fragment(){
	float radius=length(local);
	if(radius>=1.)discard;
	float age=state.x,seed=state.y,mode=state.z;
	float alpha=state.w*(1.-smoothstep(7400.,18500.,range));
	vec3 rgb;
	float coverage=1.;
	if(mode>3.5){
		float iris=exp(-6.*radius)+1.44*exp(-26.*radius);
		float star=exp(-abs(local.y)*51.-abs(local.x)*6.);
		alpha*=iris+star*.45;
		rgb=mode>4.5?vec3(1.,.29,.056):vec3(.24,1.14,1.75);
		coverage=.0;
	}else{
		vec2 uv=.035*local+vec2(seed*.061,-clock*.023);
		vec4 a=texture(noise_tex,uv*.52);
		vec4 b=texture(noise_tex,2.18*uv+.021*a.rg);
		vec4 c=texture(noise_tex,5.1*uv+.012*b.ba);
		float cloud=.45*a.r+.34*b.g+.21*c.b;
		float w=1.-smoothstep(.12,.99,radius+.83*(cloud-.5));
		alpha*=w*(1.-smoothstep(.57,1.,radius))*smoothstep(.0,3.4,height);
		if(mode<1.5){
			rgb=mix(vec3(.009,.014,.024),vec3(.063,.085,.132),cloud);
			rgb+=vec3(.83,.14,.019)*pow(1.-age,3.)*w*w;
		}else if(mode<2.5){
			rgb=vec3(1.9,.109,.005)+vec3(2.27,1.76,.27)*smoothstep(.24,.83,w*cloud*1.54);
			coverage=.5;
		}else{
			rgb=vec3(.19,.39,.61)*(.31+cloud);
		}
	}
	if(OUTPUT_IS_SRGB)rgb=sqrt(max(vec3(.0),rgb));
	ALBEDO=rgb*alpha;
	ALPHA=alpha*coverage;
}
