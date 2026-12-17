shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_add, fog_disabled;
uniform vec3 tint : source_color;
uniform float strength = 0.;
varying vec2 q;
varying float fade;

void vertex() {
	vec4 c = MODELVIEW_MATRIX[3];
	float size = length(MODELVIEW_MATRIX[0].xyz) * (87. + strength * 28.);
	fade = smoothstep(.15, 1.4, -c.z / size);
	q = VERTEX.xy * 2.;
	c.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	float d = dot(q, q);
	float star = exp(-abs(q.x * q.y) * 165.) * max(0., 1. - d);
	float glow = .59 * exp(-8.3 * d) + .2 * exp(-53. * d) + star * .46 * strength;
	ALBEDO = tint * 1.29 + vec3(1.38) * exp(-72. * d);
	ALPHA = glow * (.17 + .46 * strength) * fade;
}
