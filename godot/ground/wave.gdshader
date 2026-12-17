shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float phase;
uniform float inside_band;
varying vec3 local_point;
varying float depth;
void vertex() {
	local_point=VERTEX;
	depth=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
}
void fragment() {
	float r=length(local_point.xz);
	float h=abs(local_point.y)/112.;
	float az=atan(local_point.z,local_point.x);
	float lip=1.-smoothstep(0.,7.,1660.-r);
	float side=1.-step(.999,h);
	float edge=side*(1.-smoothstep(.0,.08,1.-h))+lip*(1.-side);
	float d=r-1660.*(phase*1.17-.055);
	float w=clamp(fwidth(r)*.71,2.,43.);
	float moving=1.-smoothstep(1.,6.+w,abs(d));
	float stroke=1.-smoothstep(1.,5.+w,abs(mod(d+115.,230.)-115.));
	float cuts=.27+.73*smoothstep(-.18,.12,cos(az*28.+phase*4.));
	float braid=pow(.5+.5*cos(az*96.+local_point.y*.058-phase*6.),6.);
	float falloff=smoothstep(25.,158.,depth)*(1.-smoothstep(1850.,3200.,depth));
	float energy=(.013+cuts*stroke*.147+moving*.37+.13*exp(-abs(d)*.042))*(1.-side);
	energy+=edge*(.38+.34*cuts)+side*(.016+.038*braid);
	ALBEDO=mix(vec3(1.8,.064,.25),vec3(2.25,.18,.063),inside_band*.48)+vec3(.7,.22,.28)*(edge+moving);
	ALPHA=min(.83,energy*falloff*smoothstep(.0,.105,phase)*(.62+.35*phase+.22*inside_band));
}
