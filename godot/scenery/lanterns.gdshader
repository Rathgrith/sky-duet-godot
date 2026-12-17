// The light falls off in camera space around each actual lantern. Geometry
// in front still hides it as the pilot passes beneath the bridge.
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, fog_disabled;
uniform float clock;
uniform float night;
uniform float storm;
varying vec3 tint;
varying float power;
varying float vapor;
void vertex(){
	vec3 world = MODEL_MATRIX[3].xyz;
	float radius=INSTANCE_CUSTOM.x;
	float hue=INSTANCE_CUSTOM.y;
	float cycle=INSTANCE_CUSTOM.z;
	float seed=INSTANCE_CUSTOM.w;
	tint=mix(vec3(1.,.36,.057),vec3(.24,.68,1.),hue);
	vapor=step(2.,cycle);
	float factor = 1.;
	if(cycle>1.5){
		float t=fract(seed+clock*.176);
		factor=.33*sin(3.14159*t);
		world+=vec3((seed-.5)*t*167.,t*88.,t*83.);
		radius*=.71+t*.54;
		tint=vec3(.582,.677,.853);
	}else if(cycle>.5){
		factor=.14+1.64*pow(max(0.,cos(clock*1.7+seed*6.283)),9.);
	}
	vec4 centre=VIEW_MATRIX*vec4(world,1.);
	float range=length(centre.xyz);
	float strength=mix(.62,1.4,night);
	centre.z+=min(radius*.131,range*.032);
	float size=max(range*.0105,radius);
	centre.xy+=VERTEX.xy*size;
	power=strength*factor*(1.-smoothstep(4700.,16250.,range));
	if(vapor>.5)power*=.53;
	POSITION=PROJECTION_MATRIX*centre;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	float lobe=2.5*exp(-89.*d)+.57*exp(-13.*d)+.105*exp(-3.9*d);
	float haze=exp(-4.4*d)*(1.-smoothstep(.48,.9,d));
	ALBEDO=tint*mix(lobe,haze,vapor);
	ALPHA=power;
}
