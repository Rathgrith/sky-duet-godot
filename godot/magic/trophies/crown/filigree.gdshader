shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float clock;
uniform float shine;
varying vec2 foil;
void vertex(){foil=VERTEX.xy;}
void fragment(){
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	float rim=pow(1.-abs(dot(normalize(NORMAL),VIEW)),2.);
	float gleam=pow(.5+.5*cos(5.18*foil.y-2.7*abs(foil.x)-clock*7.6),5.);
	float fire=UV.x;
	ALBEDO=pigment*(1.-fire*.6);
	ROUGHNESS=.432-UV.y*.24;
	METALLIC=.19+UV.y;
	EMISSION=pigment*(.23+.48*rim+gleam*.23+fire*(.82+1.59*shine));
	EMISSION+=vec3(1.,.58,.21)*gleam*(.14+.25*shine)*rim;
}
