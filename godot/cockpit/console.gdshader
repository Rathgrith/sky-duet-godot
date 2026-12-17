// RGB is the two painted switch banks from cabin-console.js. Alpha is
// only the engraved scale and dial legends hit by the filtered lamps.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 bulbs;
void fragment(){
	vec4 ink=texture(paint,UV);
	ALBEDO=ink.rgb;
	ROUGHNESS=.58;
	METALLIC=.2;
	EMISSION=bulbs*pow(ink.a,2.2);
}
