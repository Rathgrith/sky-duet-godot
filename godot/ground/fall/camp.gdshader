shader_type spatial;
render_mode cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"

// The same encoding as camp_dais.res. Lit vertices have the original HDR
// strength in alpha. Their tint is independent of the physical shell.
varying vec3 paint;
varying vec3 glow;

void vertex() {
	vec3 linear = COLOR.rgb * COLOR.rgb;
	float lamp = step(.21, COLOR.a);
	float intensity = max(1., (COLOR.a * 255. - 127.) / 23.);
	paint = linear * (1. - lamp) * INSTANCE_CUSTOM.a;
	// The native film curve mixes bright channels. Preserve the colour
	// separation of the original renderer's per-channel emissive transfer.
	vec3 light = linear * INSTANCE_CUSTOM.rgb;
	float luma = dot(light, vec3(.2126, .7152, .0722));
	glow = max(vec3(0.), mix(vec3(luma), light, 1.22)) * lamp * intensity;
}

void fragment() {
	ALBEDO = paint;
	EMISSION = glow;
	METALLIC = .47;
	ROUGHNESS = .44;
	ALBEDO=valley_paint(ALBEDO);
	EMISSION=valley_paint(EMISSION);
}
