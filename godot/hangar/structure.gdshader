shader_type spatial;
uniform vec3 steel : source_color;
uniform float glowing = .0;
void fragment(){
	vec3 point=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 cam=CAMERA_POSITION_WORLD;
	if(cam.y>8. && point.y>9.5 && (length(point.xz)<18. || dot(point.xz,cam.xz)>0.)) discard;
	if(length(cam.xz)>15. && dot(point.xz,cam.xz)>.0 && length(point.xz)>13.) discard;
	ALBEDO=steel;
	METALLIC=.36;
	ROUGHNESS=.48;
	EMISSION=steel*glowing;
}
