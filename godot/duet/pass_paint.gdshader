shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://vfx/billboard.gdshaderinc"

// All near-pass motifs use the source flight's linear palette. Thin
// paper, stars and the wisps have separate silhouettes in a shared draw.
void fragment(){
	if(depth<.32)discard;
	float r=length(q);
	vec3 c=COLOR.rgb*energy;
	float a=COLOR.a;
	if(style<1.5){
		float edge=1.-smoothstep(.67,.81,r);
		float core=1.-smoothstep(.28,.54,r);
		float rim=1.-smoothstep(.55,.72,r);
		c=mix(c*.16,c*2.37,rim)+vec3(3.5)*core;
		a*=edge+.19*exp(-r*r*3.7);
	}else if(style<4.5){
		vec2 box=abs(q);
		float mark=max(abs(box.y-.83)-.045,box.x-.88);
		mark=min(mark,max(abs(box.x-.78)-.044,box.y-.84));
		mark=min(mark,max(abs(box.x-.21)-.15,box.y-.63));
		mark=min(mark,max(abs(box.y-.34)-.079,box.x-.56));
		c=mix(vec3(1.7,.96,.74),vec3(1.02,.015,.031),1.-smoothstep(-.027,.027,mark));
		a*=1.-smoothstep(.913,.994,max(box.x,box.y));
	}else if(style<6.5){
		a*=1.-smoothstep(.76,.88,abs(q.x)+abs(q.y*.84));
		c*=2.3;
	}else if(style<7.5){
		float tip=smoothstep(-.72,.8,q.y);
		float d=length(vec2(q.x*.93,q.y+.16*exp(-q.x*q.x*43.)));
		a*=1.-smoothstep(.76,.886,d);
		c*=vec3(1.25,.83,.82)+vec3(.126,.41,.32)*tip;
	}else if(style>14.5){
		if(r>1.)discard;
		a*=1.-smoothstep(.78,1.,r);
		vec2 p=q*2.55+vec2(seed,moment*.28);
		float n=fnoise(p+vec2(wave(p+4.),wave(p-6.))*1.51);
		float fall=r+.65*(n-.5);
		a*=1.-smoothstep(.34,1.,fall);
		c=c*(.54+n*.88)+vec3(.09,.093,.107)*smoothstep(.26,.94,fall);
	}else if(style>12.5){
		vec2 p=q;
		p.x+=.13*(1.-q.y)*sin(q.y*2.4+moment*6.+seed);
		vec2 d=abs(p);
		float f=max(.065,fwidth(p.x)*.5);
		float frame=max(d.x-.66,d.y*2.-1.76);
		float line=abs(frame+.16);
		line=min(line,abs(d.x+abs(p.y-.27)*1.8-.36));
		line=min(line,max(d.x-.047,abs(p.y+.28)-.41));
		line=min(line,max(d.x-.30,abs(p.y+.21)-.02));
		line=min(line,max(d.x-.25,abs(p.y+.49)-.019));
		vec3 stock=mix(vec3(1.17,.81,.38),vec3(1.5,1.32,.93),smoothstep(-.96,-.64,p.y));
		c=mix(stock,vec3(.63,.013,.047),1.-smoothstep(.034,.046+f,line));
		a*=1.-smoothstep(-f,f,frame);
	}else{
		float ang=atan(q.y,q.x+.000001);
		float l=.54+.32*cos(ang*5.);
		a*=1.-smoothstep(l-.11,l+.09,r);
		c=c*2.13+vec3(2.5)*(1.-smoothstep(.1,.47,r));
	}
	if(a<.006)discard;
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.);
}
