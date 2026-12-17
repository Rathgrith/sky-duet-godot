shader_type spatial;
uniform vec3 sky_bounce = vec3(0.);
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform bool flagship=false;

void vertex(){
	// Only the original five mast-cloth vertices. A subdivided pennant
	// takes their place, while the jewels and mast light stay rigid.
	if(flagship && VERTEX.y>61.45 && VERTEX.y<64.05 && VERTEX.x>29.98 &&
		VERTEX.z>=3.99 && COLOR.r>.65 && COLOR.g<.24 && COLOR.a<.01){
		VERTEX.x=30.;
		VERTEX.z=4.;
	}
}
void fragment(){
	// Original flat objects used MeshBasicMaterial, packed with their
	// linear peak in A. Do not light a lamp a second time.
	vec3 pigment=COLOR.rgb*COLOR.rgb;
	float light=step(.001,COLOR.a);
	ALBEDO=pigment*(1.-light);
	EMISSION=pigment*COLOR.a*(255./125.)+sky_bounce*ALBEDO;
	ROUGHNESS=.62;
	METALLIC=.34*(1.-light);
	SPECULAR=.5*(1.-light);
}
