shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://vfx/billboard.gdshaderinc"

// The falling jet has two different soot profiles. Dense oil smoke follows
// the moving engine. A separate, hotter ash cloud hangs over the split.
void fragment(){
	if(depth<.32)discard;
	float rr=dot(q,q),r=sqrt(rr);
	float a=COLOR.a;
	vec3 c=COLOR.rgb;
	if(style>14.5){
		if(rr>=1.)discard;
		vec2 p=q*2.55+vec2(seed,moment*.28);
		float n=fnoise(p+vec2(wave(p+4.),wave(p-6.))*1.51);
		float fall=r+.65*(n-.5);
		a*=(1.-smoothstep(.78,1.,r))*(1.-smoothstep(.34,1.,fall));
		c=c*(.54+n*.88)+vec3(.09,.093,.107)*smoothstep(.26,.94,fall);
	}else if(style<11.5){
		if(rr>=1.)discard;
		vec2 p=q*3.76+vec2(seed,moment*.16);
		float n=fnoise(p+vec2(fnoise(p),fnoise(p+13.))*1.48);
		float t=1.-smoothstep(.33,1.1,r*.83+.47*n);
		a*=min(1.,t*1.72)*(1.-smoothstep(.67,1.,rr));
		c*=.53+n*.81+q.y*.26;
		c+=vec3(.109,.128,.19)*smoothstep(.27,.86,n+.13*q.y)*(.67+.33*q.y);
	}else{
		vec2 s=q;
		s.x+=.22*s.y;
		float facet=max(max(abs(s.x)-.8,abs(s.y)-.79),max(.63*s.x+.32*s.y-.54,-.72*s.x+.56*s.y-.54));
		float w=max(.02,fwidth(facet));
		a*=1.-smoothstep(-w,w,facet);
		c=c*(.46+.3*sign(q.y+.13*q.x))+vec3(1.52,.26,.023)*smoothstep(-.17-w,-.12,facet)*pow(a,3.);
	}
	if(a<.006)discard;
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.)*contact(SCREEN_UV,INV_PROJECTION_MATRIX,textureLod(opaque_depth,SCREEN_UV,0.).r);
}
