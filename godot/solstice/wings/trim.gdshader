shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 lightway:source_color=vec3(.2,.6,1.);
uniform float charge=0.;
uniform float clock=0.;
uniform float prism=0.;
varying vec3 p;
void vertex(){
	p=VERTEX;
}
void fragment(){
	vec3 c=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	float wave=smoothstep(.13,.97,.5+.5*cos(clock*5.-p.z*.59-p.x*.36));
	float glow=UV.x;
	vec3 enamel=mix(c,lightway,glow*.72);
	vec3 iridescence=mix(lightway,vec3(.57,.29,1.),.44+.47*sin(NORMAL.x*6.5+p.z*.16+clock*.51));
	enamel=mix(enamel,iridescence,.42*prism*edge);
	float groove=abs(fract((p.z-p.x*.31)*.197)-.5);
	float band=1.-smoothstep(.012,.025+fwidth(groove)*.65,groove);
	float chevron=abs(abs(p.x)-abs(p.z)*.35-11.9);
	float edge_pad=(1.-smoothstep(.04,.19+fwidth(chevron),chevron))*prism;
	enamel*=1.-.22*band*step(.6,UV.y)*(1.-glow);
	enamel=mix(enamel,vec3(.85,.56,.25),edge_pad*.7);
	ALBEDO=enamel*(1.-glow*.45);
	ROUGHNESS=.42-UV.y*.24;
	METALLIC=UV.y;
	EMISSION=enamel*(.16+edge*.18)+prism*lightway*(.07+.13*wave)*edge_pad+vec3(.075,.125,.205)*edge*UV.y+enamel*glow*(1.14+charge*2.34*(.5+wave));
}
