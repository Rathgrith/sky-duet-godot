shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
varying vec4 lamp;
void vertex(){
	lamp=INSTANCE_CUSTOM;
	vec4 p=MODELVIEW_MATRIX[3];
	lamp.a*=smoothstep(7.,28.,-p.z);
	p.xy+=VERTEX.xy*length(MODEL_MATRIX[0].xyz);
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	float d=length(UV-.5)*2.;
	// Same radial stops as the shared flare sheet in the web renderer.
	float opacity=1.-.06*clamp(d/.07,0.,1.)-.31*clamp((d-.07)/.10,0.,1.)
		-.36*clamp((d-.17)/.14,0.,1.)-.189*clamp((d-.31)/.29,0.,1.)
		-.081*clamp((d-.60)/.4,0.,1.);
	ALBEDO=lamp.rgb;
	ALPHA=lamp.a*max(0.,opacity);
}
