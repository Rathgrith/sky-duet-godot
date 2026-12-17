shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float night;
uniform float clock;

void fragment(){
	float stream = UV.y-clock*.39;
	float n = texture(noise_map,vec2(UV.x*2.11,stream*.76)).a;
	float grain=texture(noise_map,vec2(UV.x*4.22,stream*.95)).b;
	float channel = texture(noise_map,vec2(UV.x*.47,clock*.019)).a;
	float crest = smoothstep(.50,.87,UV.y);
	vec3 white=mix(vec3(.72,.83,1.1),vec3(.18,.39,.82),night);
	ALBEDO=white*(.37+.85*n+.41*grain+.22*crest);
	ALPHA=smoothstep(.0,.16,.5-abs(UV.x-.5)+.16*(channel-.59))*(.49+.36*n+.23*grain)*(1.-smoothstep(.92,1.,UV.y));
}
