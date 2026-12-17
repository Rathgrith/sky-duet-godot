shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform float night;
varying vec3 shade;
void vertex(){
	vec3 paint=CUSTOM0.xyz;
	shade=paint.r>2.?paint:paint*mix(vec3(1.),vec3(.202,.21,.356),night);
}
void fragment(){
	float weight=1.-smoothstep(2040.,3730.,-VERTEX.z);
	if(weight<.01)discard;
	ALBEDO=mix(vec3(.121,.086,.137)*(1.-.8*night),shade,weight);
	ALBEDO=valley_paint(ALBEDO);
}
