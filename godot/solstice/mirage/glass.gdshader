shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 glass:source_color=vec3(.25,.94,1.);
uniform float intensity=1.;
uniform float phase=0.;
varying vec2 index;
varying vec3 norm;
void vertex(){
	index=UV;
	norm=(MODEL_MATRIX*vec4(NORMAL,0.)).xyz;
}
void fragment(){
	float edge=pow(1.-abs(dot(VIEW,NORMAL)),3.);
	float refract_level=clamp(dot(norm,vec3(.42,.86,-.3))*.4+.53,0.,1.);
	vec3 steel=mix(vec3(.011,.024,.063),vec3(.27,.4,.54),refract_level);
	vec3 gold=mix(vec3(.18,.043,.008),vec3(1.36,.72,.23),refract_level);
	vec3 light=glass*(.82+intensity*(1.47+.45*sin(phase+index.y*3.)));
	vec3 coat=mix(steel,glass*.81,edge*.86);
	if(index.x>1.5)coat=gold;
	if(index.x>2.5)coat=vec3(1.17,1.08,.79);
	if(index.x>3.5)coat=light*(.31+refract_level*.34);
	if(index.x>4.5)coat=light;
	if(index.x>6.5)coat=steel*.28;
	ALBEDO=coat;
}
