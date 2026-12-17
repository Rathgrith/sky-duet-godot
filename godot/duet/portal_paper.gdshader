shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://vfx/billboard.gdshaderinc"

void fragment(){
	if(depth < .32) discard;
	vec3 c = COLOR.rgb * energy;
	float a = COLOR.a;
	if (style > 12.5) {
		// Vermilion diamond and gold cap. The same phase on the two
		// corners would make the paper slide instead of fluttering.
		vec2 p = q;
		p.x += .13*(1.-q.y)*sin(q.y*2.4+moment*6.+seed);
		vec2 d = abs(p);
		float f = max(.065,fwidth(p.x)*.5);
		float frame = max(d.x-.66,d.y*2.-1.76);
		float line = abs(frame+.16);
		line = min(line,abs(d.x+abs(p.y-.27)*1.8-.36));
		line = min(line,max(d.x-.047,abs(p.y+.28)-.41));
		line = min(line,max(d.x-.30,abs(p.y+.21)-.02));
		line = min(line,max(d.x-.25,abs(p.y+.49)-.019));
		vec3 stock = mix(vec3(1.32,.95,.44),vec3(1.71,1.52,1.21),smoothstep(-.96,-.64,p.y));
		c = mix(stock,vec3(.91,.001,.039),1.-smoothstep(.048,.061+f,line));
		a *= 1.-smoothstep(-f,f,frame);
	} else if (style > 7.5) {
		float r = length(q);
		float l = .54+.32*cos(atan(q.y,q.x)*5.);
		a *= 1.-smoothstep(l-.11,l+.09,r);
		c = c*2.13+vec3(2.5)*(1.-smoothstep(.1,.47,r));
	} else if (style > 6.5) {
		float tip = smoothstep(-.72,.8,q.y);
		float d = length(vec2(q.x*.93,q.y+.16*exp(-q.x*q.x*43.)));
		a *= 1.-smoothstep(.76,.886,d);
		c *= vec3(1.25,.83,.82)+vec3(.126,.41,.32)*tip;
	} else {
		a *= 1.-smoothstep(.76,.88,abs(q.x)+abs(q.y*.84));
		c *= 2.3;
	}
	if(a<.006) discard;
	ALBEDO = c;
	ALPHA = clamp(a,0.,1.);
}
