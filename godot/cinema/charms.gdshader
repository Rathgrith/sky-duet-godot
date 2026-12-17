shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "res://vfx/billboard.gdshaderinc"

uniform float greeting_clock;

void fragment(){
	if(depth<.32)discard;
	vec3 c=COLOR.rgb;
	float a=COLOR.a;
	if(style<20.5){
		float r=length(q);
		float shape=.54+.32*cos(atan(q.y,q.x+.00001)*5.);
		a*=1.-smoothstep(shape-.11,shape+.09,r);
		c=c*2.13+vec3(2.5)*(1.-smoothstep(.1,.47,r));
	}else{
		// Narrow floating ward with a diamond cartouche, vermilion line
		// ornament and a gold cap. Offset the free end as the paper turns.
		vec2 p=q;
		p.x+=.13*(1.-q.y)*sin(q.y*2.4+greeting_clock*6.+seed);
		vec2 d=abs(p);
		float f=max(.065,fwidth(p.x)*.5);
		float frame=max(d.x-.66,d.y*2.-1.76);
		float line=abs(frame+.16);
		line=min(line,abs(d.x+abs(p.y-.27)*1.8-.36));
		line=min(line,max(d.x-.047,abs(p.y+.28)-.41));
		line=min(line,max(d.x-.30,abs(p.y+.21)-.02));
		line=min(line,max(d.x-.25,abs(p.y+.49)-.019));
		vec3 stock=mix(vec3(1.17,.81,.38),vec3(1.5,1.32,.93),smoothstep(-.96,-.64,p.y));
		c=mix(stock,vec3(.78,.001,.016),1.-smoothstep(.045,.066+f,line));
		a*=1.-smoothstep(-f,f,frame);
	}
	if(a<.004)discard;
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.)*contact(SCREEN_UV,INV_PROJECTION_MATRIX,textureLod(opaque_depth,SCREEN_UV,0.).r);
}
