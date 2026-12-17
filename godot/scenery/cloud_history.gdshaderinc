// src/shaders/sky.glsl. Pixel centres follow the old view, sampling
// each offset only once. RGBA contain two radiance components, square
// root mean range, and optical coverage (no opaque depth or UI).
uniform sampler2D last_field : filter_linear, repeat_disable, hint_default_black;
uniform mat3 previous_axes;
uniform float feedback = 0.;
uniform float quality = 0.;
uniform float strata = 0.;
uniform vec3 shift;
uniform vec2 rotation_step;
vec4 reprojection(vec4 sample_now,vec3 centre,bool lunar){
	if(feedback<=.0)return sample_now;
	float distance_now=25000.*sample_now.b*sample_now.b;
	vec3 ray=centre*distance_now;
	vec3 travel=ray+shift;
	if(eye_active){
		vec2 p=eye.xz+ray.xz-center;
		vec2 advected=vec2(dot(rotation_step,vec2(p.x,-p.y)),dot(rotation_step,p.yx));
		travel.xz+=advected-p;
	}
	vec3 clip=previous_axes*travel;
	if(clip.z<=.0)return sample_now;
	vec2 at=clip.xy/clip.z;
	if(any(greaterThanEqual(abs(at),vec2(.498))))return sample_now;
	vec4 history=textureLod(last_field,at+.5,0.);
	float was=25000.*history.b*history.b;
	float expected=length(travel);
	float mismatch=abs(was-expected)/max(expected,630.);
	float reject=smoothstep(.04,.33,mismatch);
	float blend=feedback*(1.-reject*(.50-.38*smoothstep(.8,.91,feedback)));
	// A large disagreement at a moving silhouette must not leave a dark
	// echo, or drag the range of an empty ray over a foreground cloud.
	float gap=abs(history.a-sample_now.a);
	float crossing=1.-smoothstep(.006,.16,min(history.a,sample_now.a));
	blend*=1.-smoothstep(.3,.9,gap)*(.48+.42*crossing);
	if(eye_active)blend*=1.-.81*clamp(arc.w,0.,1.);
	vec4 value=mix(sample_now,history,blend);
	if(!lunar){
		// Daylight fill is unassociated, unlike the integral stored in R.
		float flux=mix(sample_now.g*sample_now.a,history.g*history.a,blend);
		value.g=value.a>.003 ? flux/value.a : sample_now.g;
	}
	float adjusted=max(.0,was+distance_now-expected);
	float range_mix=blend*(1.-reject)*min(1.,history.a/max(.015,value.a));
	value.b=mix(sample_now.b,sqrt(min(adjusted,25000.)/25000.),range_mix);
	return value;
}
