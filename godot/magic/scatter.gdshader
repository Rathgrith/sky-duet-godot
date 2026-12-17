shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float star;
varying vec4 tint;
varying float card;
void vertex(){
	tint=COLOR;
	card=INSTANCE_CUSTOM.y;
	vec4 point=MODELVIEW_MATRIX[3];
	tint.a*=smoothstep(1.32,3.52,-point.z);
	float a=INSTANCE_CUSTOM.x;
	vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	point.xy+=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*(VERTEX.xy*size);
	POSITION=PROJECTION_MATRIX*point;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float flare=exp(-r*r*6.);
	float alpha=flare*.58;
	vec3 color=tint.rgb*2.;
	if(card>.5 && star<.5){
		vec2 q=abs(p);
		float edge=max(q.x,q.y);
		float panel=1.-smoothstep(.81,.92,edge);
		float rim=smoothstep(.64,.79,edge);
		float mark=abs(q.x+abs(q.y-.17)-.29);
		float glyph=max(1.-smoothstep(.04,.105,mark),1.-smoothstep(.05,.13,q.x));
		float seal=max(glyph,max(rim,1.-smoothstep(.033,.096,abs(q.y-.54))));
		color=mix(vec3(1.83,1.47,.84),vec3(1.54,.014,.028),seal);
		alpha=max(alpha,panel);
	} else {
		float n=card>.5 ? 5. : 4.;
		float contour=.45+.19*cos(n*atan(p.x,p.y));
		float core=1.-smoothstep(contour-.1,contour,r);
		color+=vec3(1.9,1.6,1.1)*flare;
		alpha=max(alpha,core);
	}
	ALBEDO=color;
	ALPHA=tint.a*alpha;
}
