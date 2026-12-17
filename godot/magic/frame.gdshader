shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec3 pigment=COLOR.rgb*COLOR.rgb;
	ALBEDO=pigment;
	ROUGHNESS=.285;
	METALLIC=.56;
	EMISSION=pigment*(.12+COLOR.a*5.4);
}
