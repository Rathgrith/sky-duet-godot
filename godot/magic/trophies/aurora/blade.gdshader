shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 cue;
uniform vec3 tone;
uniform int intact;
void fragment(){
	int cell=int(clamp(floor(UV.x*12.),0.,11.));
	if ((intact & (1 << cell))==0){ discard; }
	float x=2.*UV.x-1.;
	float y=abs(2.*UV.y-1.);
	float ridge=1.-smoothstep(.008,.155,y);
	float flank=1.-smoothstep(.0,.09,abs(y-.51));
	float line=1.-smoothstep(.0,.035,abs(y-.79));
	float fillet=1.-smoothstep(.0,.025,abs(y-(.21+.46*abs(x))));
	float flute=.5+.5*cos(47.*x+11.*y+5.*cue.x);
	float flash=1.-smoothstep(.01,.25,abs(fract(abs(x)*.97-.81*cue.x)-.5));
	float alpha=(1.-smoothstep(.27,1.,y))*(1.-smoothstep(.91,1.,abs(x)));
	vec3 north=mix(tone,vec3(.22,1.44,1.89),.27+flute*.23);
	vec3 amber=vec3(2.36,1.04,.27);
	vec3 light=north*(.35+.33*flute+.47*flash+.8*flank)+vec3(2.46,2.54,2.43)*ridge;
	ALBEDO=light+amber*(.75*fillet+line);
	ALPHA=cue.y*(.24+.76*smoothstep(.035,.22,abs(x)))*clamp(alpha*(.37+.51*ridge+.13*flute)+.36*flank+.66*fillet+.83*line,.0,1.);
}
