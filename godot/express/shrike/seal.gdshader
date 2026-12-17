shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform float age;
uniform float progress;
uniform float coverage;
uniform bool armed;
uniform bool foot;

float narrow(float delta, float width, float aa){
	return 1.-smoothstep(width,width+aa,abs(delta));
}
void fragment(){
	vec2 p=2.*UV-1.;
	float r=length(p);
	float a=atan(p.y,p.x+1.e-6);
	float aa=clamp(fwidth(r),.002,.027);
	vec3 ruby=mix(vec3(2.,.13,.02),vec3(2.1,.016,.084),progress);
	vec3 gold=vec3(2.5,1.43,.38);
	float orbit=narrow(r-.81,foot?.022:.008,aa);
	float roll=age*1.8;
	float k=cos(6.*a-roll);
	float edge=orbit*(.26+.74*smoothstep(-.74,-.62,k));
	float hair=narrow(r-.764,.002,aa)*smoothstep(-.41,-.32,cos(6.*a+roll));
	float flame=exp(-26.*abs(r-.81));
	float clock=narrow(r-.866,.012,aa)*smoothstep(.89,.94,cos(60.*a));
	float shine=clock*smoothstep(progress-.004,progress+.004,fract(.75-a/6.283185));
	float dash=abs(fract(6.*a/6.283185+age*.11+.5)-.5);
	float cuts=narrow(r+.5*dash-.94,.022,aa)*(1.-smoothstep(.81,.87,r))*smoothstep(.69,.75,r);
	float arrow=abs(fract(3.*a/6.283185+.25)-.5);
	float s=fract(age*1.88);
	float fall=narrow(r-.665+.16*s-1.48*arrow,.022,aa)*(1.-smoothstep(.045,.052,arrow))*(1.-s);
	float rally=armed?1.:.39;
	float inner=foot?.0:narrow(r-.806*progress,.004,aa)*.33;
	float level=clamp(edge+hair*.57+shine+rally*(.35*flame+cuts+fall)+inner,.0,1.);
	ALBEDO=mix(ruby,gold,clamp(shine+cuts*.7+fall+edge*.47,.0,1.));
	ALPHA=coverage*level;
}
