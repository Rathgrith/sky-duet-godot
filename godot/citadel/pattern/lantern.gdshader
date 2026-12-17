shader_type spatial;
render_mode cull_disabled;

// CUSTOM0 stores the source's linear RGB, including per-facet values > 1.
varying vec3 paint;
uniform float radiance = -1.;

void vertex() {
	paint = CUSTOM0.xyz;
}

void fragment() {
	if (radiance < 0.) {
		ALBEDO = paint;
		METALLIC = .47;
		ROUGHNESS = .44;
	} else {
		ALBEDO = vec3(0.);
		SPECULAR = 0.;
		EMISSION = paint * radiance;
	}
}
