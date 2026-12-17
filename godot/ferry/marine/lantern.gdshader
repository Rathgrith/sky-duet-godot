shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 beacon;
uniform vec3 course;
uniform float charge;
uniform float sweep;
uniform float phase;
uniform float clock;
uniform float live;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec2 v;
// Interpolate physical distance from the cone axis, then normalize by
// the local radius. Interpolating normalized UV directly skews a taper.
varying vec2 cross_section;
varying float channel;
varying float distance_to_eye;
varying float glint;

void vertex(){
	// Camera-facing sheets keep a soft cone from the sea or high above it.
	vec3 p=MODEL_MATRIX[3].xyz+vec3(0.,108.5,0.);
	vec3 eye=CAMERA_POSITION_WORLD-p;
	float range=length(eye);
	distance_to_eye=range;
	channel=VERTEX.z;
	v=VERTEX.xy;
	cross_section=vec2(v.x,1.);
	vec3 dir=normalize(vec3(cos(sweep),.075+.085*charge,sin(sweep)));
	glint=pow(max(.0,dot(dir,normalize(eye))),24.);
	if(channel<.5){
		vec3 direction=dir;
		float reach=730.+1290.*charge;
		float spread=5.+v.y*reach*.057;
		if(channel<-.5){
			direction=-dir;
			direction.y=.035;
			reach*=.52;
			spread*=.54;
		}
		vec3 tangent=normalize(cross(direction,normalize(eye))+vec3(.00001));
		cross_section*=spread;
		p+=direction*reach*v.y+tangent*v.x*spread;
	}else if(channel<1.5){
		vec3 tangent=normalize(cross(course,normalize(eye))+vec3(.00001));
		float spread=3.3+v.y*13.+range*.0012;
		cross_section*=spread;
		p+=course*v.y+tangent*v.x*spread;
	}else if(channel<2.5){
		float width=(33.+.024*range)*(.92+.36*charge);
		p+=INV_VIEW_MATRIX[0].xyz*v.x*width+INV_VIEW_MATRIX[1].xyz*v.y*width;
	}else{
		float reach=(128.+622.*charge);
		vec3 tangent=normalize(vec3(eye.z,0.,-eye.x)+vec3(.00001));
		float spread=13.+v.y*29.+range*.002;
		cross_section*=spread;
		p+=vec3(0.,reach*v.y,0.)+tangent*v.x*spread;
	}
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
}
void fragment(){
	float x=abs(cross_section.x/cross_section.y);
	float flow=.72+.28*cos(clock*2.67+phase);
	float fade=1.-smoothstep(11200.,22700.,distance_to_eye);
	float brightness;
	vec3 paint=beacon;
	if(channel<.5){
		float noise=texture(noise_tex,vec2(v.y*.081+phase+clock*.005,x*.008)).r;
		float edge=(1.-smoothstep(.04,.98,x+noise*.06));
		brightness=edge*pow(max(.0,1.-v.y),1.75)*(.14+.25*charge)*(.49+.62*noise);
		brightness*=.93-.67*glint;
		brightness*=channel<-.5?.52:1.;
		brightness*=.47+.53*smoothstep(57.,270.,distance_to_eye);
	}else if(channel<1.5){
		float d=abs(fract(v.y*4.-clock*.69)-.5);
		float soft=exp(-6.*x)+.18*exp(-2.*x);
		brightness=live*step(1.,length(course))*soft*(.1+.25*exp(-d*12.))*(1.-smoothstep(.75,1.,v.y));
	}else if(channel<2.5){
		float r=length(v);
		float halo=exp(-4.8*r)*.55+2.5*exp(-r*19.);
		float flare=exp(-64.*abs(v.y)-3.6*x);
		float gleam=exp(-20.*r);
		brightness=(halo+flare*.64)*(1.-smoothstep(.5,1.,r))*(.42+.68*charge+glint)*(.7+.3*flow);
		paint+=vec3(.23,.34,.37)*gleam;
	}else{
		brightness=(1.-smoothstep(.03,.97,x))*(1.-smoothstep(.15,1.,v.y))*(.012+.105*charge)*flow;
	}
	if(OUTPUT_IS_SRGB){
		paint=pow(max(vec3(.0),paint),vec3(.7));
		brightness=pow(max(.0,brightness),.70);
	}
	ALBEDO=paint;
	ALPHA=brightness*fade;
}
