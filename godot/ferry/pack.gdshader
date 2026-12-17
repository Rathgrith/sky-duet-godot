shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 point;
void vertex(){point=VERTEX;}
void fragment(){
	vec3 n=normalize(cross(dFdy(VERTEX),dFdx(VERTEX)));
	float facing=abs(dot(n,VIEW));
	float light=abs(dot(n,normalize(vec3(-.24,.8,.53))));
	float sky=smoothstep(-30.,330.,point.y);
	float vein=sin(point.y*.143+sin(point.x*.011+point.z*.005)*3.+point.x*.019);
	float flash=pow(1.-facing,2.)*.8+pow(max(.0,vein),26.)*.18;
	vec3 base=mix(vec3(.005,.061,.137),vec3(.165,.86,.96),sky*.69+light*.28);
	vec3 edge=vec3(.32,.95,1.12)*flash;
	ALBEDO=base;
	EMISSION=base*(.48+sky*.45)+edge+UV.x*vec3(1.73,.14,2.23);
	ROUGHNESS=.21;
	METALLIC=.23;
}
