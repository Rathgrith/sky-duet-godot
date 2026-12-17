shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,depth_draw_never;
uniform sampler2D sun : source_color,filter_linear,repeat_disable;
uniform sampler2D moon : source_color,filter_linear,repeat_disable;
uniform float dark;
uniform float clock;
uniform vec2 source;

void vertex(){
	POSITION=vec4(VERTEX.xy*2.,.000001,1.);
}

void fragment(){
	vec2 view=vec2(UV.x,1.-UV.y);
	// Project the cloud plate around the formation lens, not the title's
	// centred vanishing point. Keep the solar disc locked to the camera.
	vec2 p=(view-source)*vec2(1.004,.982)+vec2(.580,.154);
	float lift=.009*sin(clock*.13);
	p.y+=lift*smoothstep(.11,.55,length(p-vec2(.580,.154)));
	p.y-=.108*smoothstep(.68,1.07,p.y);
	vec3 day=texture(sun,p).rgb;
	vec3 night=texture(moon,p).rgb;
	float gleam=sin(p.x*203.73+17.*cos(p.y*1.1)+clock*.36);
	night+=.014*vec3(.09,1.,.84)*(.4+.6*gleam)*sin(p.x*18.+clock*.31)*(1.-smoothstep(0.,.31,p.y));
	ALBEDO=mix(day,night,dark);
}
