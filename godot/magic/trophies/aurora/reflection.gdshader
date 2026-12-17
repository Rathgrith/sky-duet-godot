shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 cue;
uniform vec3 tone;
varying vec3 here;
varying vec3 normal_v;
varying vec3 gaze;
void vertex(){
	here=VERTEX;
	normal_v=mat3(MODELVIEW_MATRIX)*NORMAL;
	gaze=-(MODELVIEW_MATRIX*vec4(here,1.)).xyz;
}
void fragment(){
	float t=cue.x;
	float front=clamp(abs(dot(normalize(normal_v),normalize(gaze))),0.,1.);
	float rim=pow(1.-front,2.15);
	float sky=.5+.5*dot(normalize(normal_v),normalize(vec3(.33,.8,.49)));
	float slant=here.y+.25*here.x*cue.w-.35*here.z;
	float streak=.5+.5*sin(91.*slant-26.*t);
	float sheet=.5+.5*cos(slant*14.+6.*t);
	float scan=1.-smoothstep(.015,.14,abs(fract(.46*slant-1.4*t)-.5));
	float edge=1.-smoothstep(.0,.062,abs(fract(.77*slant-.42*t)-.5));
	vec3 hues=mix(tone,vec3(.25,.89,1.52),.5*sheet);
	vec3 glass=vec3(.008,.035,.105)+hues*(.25*sky+.087*streak+.1*sheet);
	vec3 fire=vec3(1.9,1.42,.69);
	ALBEDO=glass+rim*(hues*1.8+.28)+scan*(.43+cue.z)*hues+fire*edge*.18;
	ALPHA=cue.y*clamp(.39+.36*rim+.23*scan+.11*sheet,.0,.91);
}
