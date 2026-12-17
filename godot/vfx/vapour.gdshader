shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://vfx/billboard.gdshaderinc"

void fragment(){
	if(depth<.32)discard;
	float rr=dot(q,q);
	vec3 c=COLOR.rgb;
	float a=COLOR.a;
	if(style>21.5){
		// Red lozenges carried by the escort link.
		a*=1.-smoothstep(.76,.88,abs(q.x)+abs(q.y*.84));
		c*=2.3;
	}else if(style>19.5){
		// The partner leaves small charms or five-point stars in the wake.
		if(style<20.5){
			float phi=atan(q.y,q.x+.0001);
			float d=length(q)-.62-.23*cos(5.*phi);
			a*=1.-smoothstep(-.09,.07,d);
			c=mix(vec3(1.7,1.22,.13),vec3(2.2,2.05,.9),1.-smoothstep(-.31,-.09,d));
		}else{
			vec2 edge=abs(q);
			float d=max(edge.x,edge.y);
			a*=1.-smoothstep(.82,1.,d);
			float marks=step(edge.x,.24)*step(edge.y,.54)*smoothstep(.22,.37,cos(15.*q.y));
			c=mix(vec3(1.25,1.16,1.06),vec3(.93,.025,.06),max(smoothstep(.62,.8,d),marks));
		}
	}else if(style<11.5){
		if(rr>1.)discard;
		vec2 p=q*3.76+vec2(seed,moment*.16);
		float n=fnoise(p+vec2(fnoise(p),fnoise(p+13.))*1.48);
		float t=1.-smoothstep(.33,1.1,sqrt(rr)*.83+.47*n);
		a*=min(1.,t*1.72)*(1.-smoothstep(.67,1.,rr));
		float rim=smoothstep(.27,.86,n+.13*q.y);
		c*=.53+n*.81+q.y*.26;
		// The core cools from amber into blue-grey soot.
		c+=vec3(.109,.128,.19)*rim*(.67+.33*q.y);
		c+=vec3(1.24,.221,.017)*max(.0,energy-1.)*rim;
	}else{
		vec2 s=q;
		s.x+=.22*s.y;
		float facet=max(max(abs(s.x)-.8,abs(s.y)-.79),.63*s.x+.32*s.y-.54);
		facet=max(facet,-.72*s.x+.56*s.y-.54);
		float w=max(.02,fwidth(facet));
		a*=1.-smoothstep(-w,w,facet);
		float lip=smoothstep(-.17-w,-.12,facet);
		c=c*(.46+.3*sign(q.y+.13*q.x))+vec3(1.52,.26,.023)*lip*pow(a,3.);
	}
	if(a<.004)discard;
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.)*contact(SCREEN_UV,INV_PROJECTION_MATRIX,textureLod(opaque_depth,SCREEN_UV,0.).r);
}
