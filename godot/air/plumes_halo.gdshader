shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
uniform vec3 radiance;

void vertex(){
	float scale=length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*scale,0.),
		vec4(INV_VIEW_MATRIX[1].xyz*scale,0.),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(2.*UV-1.);
	// Original flareMap alpha stops, evaluated at the current distance.
	float stop=1.-.06*clamp(r/.07,0.,1.)
		-.31*clamp((r-.07)/.10,0.,1.)-.36*clamp((r-.17)/.14,0.,1.)
		-.189*clamp((r-.31)/.29,0.,1.)-.081*clamp((r-.6)/.4,0.,1.);
	ALBEDO=radiance;
	ALPHA=max(0.,stop);
}
