shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;
uniform sampler2D sun : source_color, filter_linear;
uniform sampler2D moon : source_color, filter_linear;
uniform sampler2D waterfall : source_color, filter_linear;
uniform sampler2D lanterns : source_color, filter_linear;
uniform float dark;
uniform float gorge;
uniform float clock;

void vertex(){
	POSITION=vec4(VERTEX.xy*2.,.000001,1.);
}
vec3 clouds(vec2 uv){
	vec3 air=texture(sun,uv).rgb;
	if (dark>.0001) {
		vec3 night=texture(moon,uv).rgb;
		float fly=sin(uv.x*203.73+17.*cos(uv.y*1.1)+clock*.36);
		float aurora=(.4+.6*fly)*sin(uv.x*18.+clock*.31);
		night+=.014*vec3(.09,1.,.84)*aurora*(1.-smoothstep(.0,.31,uv.y));
		air=mix(air,night,dark);
	}
	return air;
}
vec3 valley(vec2 uv){
	vec2 water=vec2(uv.x-.4,uv.y-.69);
	float col=1.-smoothstep(.006,.031,min(abs(water.x+.01+.073*water.y),abs(water.x-.26-.09*water.y)));
	float falls=smoothstep(-.011,.022,water.y)*col;
	vec2 w=uv;
	w.x+=.00064*falls*sin(59.*uv.y-clock*6.8);
	float stream=sin(w.x*712.+cos(w.y*62.-clock*14.))*sin(w.y*49.-clock*7.7);
	vec3 terrain=mix(texture(waterfall,w).rgb,texture(lanterns,w).rgb,dark);
	terrain*=1.+.129*falls*stream;
	return terrain;
}
void fragment(){
	vec2 p=(vec2(UV.x,1.-UV.y)-.5)*.954+.5;
	p+=vec2(.019*sin(.121*clock-1.04),.013*cos(.213*clock));
	vec3 col=clouds(p);
	if(gorge>.0001) col=mix(col,valley(p),gorge);
	ALBEDO=col;
}
