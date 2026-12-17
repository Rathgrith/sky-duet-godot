shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;
uniform float beat;
uniform float strength;
uniform float warmth;
uniform float travel;
varying vec2 q;
void vertex(){
	q=VERTEX.xy;
}
float stroke(float d,float r,float aa) {
	return 1.-smoothstep(r,r+aa,d);
}
void fragment(){
	float r=length(q);
	if(r>1.)discard;
	float aa=max(fwidth(r),.004);
	float a=atan(q.y,q.x+.000001);
	float sight=.58+.32*(1.-beat);
	float ring=stroke(abs(r-sight),.008,aa);
	float rail=stroke(abs(r-.58),.016,aa);
	float arc=smoothstep(.12,.36,cos(6.*a+travel*2.15));
	float grain=smoothstep(.55,.81,cos(28.*a-travel*1.45));
	float inner=stroke(abs(r-.49),.009,aa)*grain;
	float light=max(max(inner,ring*.75),rail*(.31+.69*arc));
	float fog=.25*exp(-abs(r-.58)*18.)+.047*(1.-smoothstep(.48,.59,r));
	vec3 cold=vec3(.055,.84,1.73);
	vec3 heat=vec3(1.91,.058,.44);
	vec3 c=mix(cold,heat,warmth);
	ALBEDO=mix(c*.44,c+vec3(.34,.35,.19)*light,light);
	ALPHA=strength*clamp(fog+light,0.,1.);
}
