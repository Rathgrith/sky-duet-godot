shader_type spatial;
render_mode cull_disabled;

// One vertex group pivots with the wheel. The telescoping group follows
// the suspension travel while the brace stays attached to the aircraft.
uniform vec2 hub;
uniform float travel;
uniform vec2 spin;
void vertex() {
	if (UV.x > .5) {
		mat2 roll = mat2(vec2(cos(spin.x),sin(spin.x)),vec2(-sin(spin.x),cos(spin.x)));
		mat2 turn = mat2(vec2(cos(spin.y),-sin(spin.y)),vec2(sin(spin.y),cos(spin.y)));
		VERTEX.xy -= hub;
		VERTEX.yz = roll * VERTEX.yz;
		VERTEX.xz = turn * VERTEX.xz;
		VERTEX.xy += hub;
		NORMAL.yz = roll * NORMAL.yz;
		NORMAL.xz = turn * NORMAL.xz;
	}
	VERTEX.y -= travel * UV.y;
}
void fragment(){
	vec3 col=COLOR.rgb*COLOR.rgb;
	ALBEDO = col;
	ROUGHNESS = UV.x > .5 ? .69 : .47;
	METALLIC = UV.x > .5 ? .09 : .35;
	EMISSION = col*(.05+COLOR.a*5.4);
}
