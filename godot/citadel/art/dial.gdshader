shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 hue;
uniform float fraction;
uniform float hit;
varying vec2 polar;

void vertex(){
	polar=VERTEX.xy;
}
void fragment(){
	float u=atan(polar.x,polar.y)/6.28318530718;
	float a=fract(u);
	float width=clamp(.14*length(fwidth(polar)),.0001,.047);
	float slot=abs(fract(10.*a)-.5);
	float edge=abs(length(polar)-1.1435);
	float body=1.-smoothstep(.049,.06,edge);
	float tooth=1.-smoothstep(.378,.453,slot);
	float fill=1.-smoothstep(fraction-width,fraction+width,a);
	float energy=tooth*mix(.021,1.,fill);
	vec3 base=mix(vec3(.019,.015,.036),vec3(.26,.142,.049),smoothstep(.054,.065,edge));
	vec3 light=hue*(1.36+1.42*hit)+vec3(.1,.14,.2)*fill;
	ALBEDO=base+light*body*energy;
}
