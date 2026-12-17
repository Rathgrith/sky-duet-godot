shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float daylight;

void fragment(){
	// Limit highlights on the small threaded ends and machined shoulders.
	// Finish UVs store roughness and metalness, shared by both brackets.
	vec3 ink=pow(COLOR.rgb,vec3(2.2));
	ALBEDO=ink*mix(vec3(.11,.19,.31),vec3(.76,.86,.91),daylight);
	ROUGHNESS=clamp(UV.x+.088*(1.-daylight),.32,.99);
	METALLIC=UV.y;
	SPECULAR=.15+.21*daylight;
	EMISSION=ink*vec3(.014,.071,.152);
}
