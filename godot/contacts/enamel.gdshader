shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D inlay : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float moon;
uniform float escort_alpha=1.;
uniform bool lacquered;
uniform vec3 air_light=vec3(1.,1.,0.);
uniform vec3 mist;
uniform mat3 port;
uniform mat3 starboard;
uniform mat3 dial;
varying vec3 plate;
varying float wing;

void vertex(){
	plate=VERTEX;
	float part=UV2.x;
	wing=float(abs(abs(part)-1.)<.1);
	// Three moving pieces in the same surface as the rigid hull. The original
	// local position remains attached to the inlay throughout the sweep.
	if(abs(part)>.5){
		vec3 anchor=vec3(part*3.17,.51,-1.67);
		mat3 hinge=starboard;
		if(part<0.) hinge=port;
		if(part>1.5){
			anchor=vec3(0.,1.22,2.8);
			hinge=dial;
		}
		VERTEX=anchor+hinge*(VERTEX-anchor);
		NORMAL=hinge*NORMAL;
	}
}
// Fade through a close pass without sending the opaque airframe into
// the transparent queue. Use two scales of hull-local hashed coverage.
float noise_cell(vec3 cell){
	vec3 p=fract(cell*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float coverage_threshold(vec3 p){
	float footprint=max(length(dFdx(p)),length(dFdy(p)));
	float scale=log2(20./max(.00001,footprint));
	vec3 fine=p*exp2(floor(scale));
	float f=fract(scale);
	float x=mix(noise_cell(floor(fine)),noise_cell(floor(fine*2.)),f);
	float a=max(.00001,min(f,1.-f));
	float side=min(x,1.-x);
	if(side>=a)return (x-.5*a)/(1.-a);
	float tail=side*side/(2.*a*(1.-a));
	return x<.5?tail:1.-tail;
}
void fragment(){
	if(escort_alpha<1. && escort_alpha<coverage_threshold(plate))discard;
	vec3 body=OUTPUT_IS_SRGB?COLOR.rgb:COLOR.rgb*COLOR.rgb;
	float hot=COLOR.a*5.;
	vec2 uv=vec2(abs(plate.x)/25.,(plate.z+12.)/30.);
	vec3 ink=texture(inlay,uv).rgb;
	float glaze=wing*(1.-step(.5,UV.y))*smoothstep(1.9,4.,abs(plate.x));
	vec3 paint=mix(body,ink,glaze*mix(.96,.36,smoothstep(7.3,8.65,plate.z)));
	float transmission=1.-air_light.z;
	ALBEDO=hot>0.?vec3(0.):paint*air_light.x*transmission;
	ROUGHNESS=UV.x;
	METALLIC=UV.y;
	// The lacquer reflects the broad sky as well as the narrow key.
	float glancing=pow(1.-abs(clamp(dot(NORMAL,VIEW),-1.,1.)),3.);
	vec3 fill=mix(vec3(.13,.16,.24),vec3(.16,.08,.19),moon);
	vec3 bounce=(fill*paint+vec3(.006,.01,.035)*(.45+glancing))*(1.-.22*UV.y);
	EMISSION=body*hot;
	if(lacquered){
		EMISSION=mix(hot>0.?EMISSION*1.23:bounce*air_light.y,mist,air_light.z);
		SPECULAR=.5*min(1.45,air_light.x)*transmission;
	}
}
