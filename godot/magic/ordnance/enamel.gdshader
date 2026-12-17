shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float charge = 1.0;
uniform float deployed = 0.0;
uniform float studio = 0.0;

void fragment() {
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	float facing=max(dot(normalize(NORMAL),VIEW),0.0);
	float rim=pow(1.0-facing,3.0);
	float gloss=UV.y;
	vec3 edge=mix(vec3(0.48,0.64,0.94),vec3(0.94,0.84,0.66),smoothstep(-0.2,0.4,NORMAL.y));
	vec3 fill=vec3(.11+.07*studio)+edge*rim*(.22+studio*.19);
	ALBEDO=pigment*(1.0-UV.x*.45);
	METALLIC=gloss;
	ROUGHNESS=.46-gloss*.24;
	EMISSION=pigment*fill+edge*(.016+studio*.033)*gloss+pigment*UV.x*(.05+1.78*charge+1.7*deployed);
}
