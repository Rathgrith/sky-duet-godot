shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 cue;
uniform vec3 tone;
void vertex(){
	float a=UV.x*2.-1.;
	float phi=cue.w*a*(.39+cue.z)*.95;
	float pleat=cos(14.*3.141593*UV.x);
	float len=mix(.21,1.22,UV.y)*(1.-.12*a*a);
	VERTEX=vec3(cue.w*cos(phi)*len,sin(phi)*len,
		len*(.052*pleat+.084*sin(phi*4.+cue.x*5.)));
}
float stroke(float p,float w) {
	float a=max(.0008,fwidth(p)*.57);
	return 1.-smoothstep(w-a,w+a,abs(p));
}
void fragment(){
	float t=cue.x;
	float u=UV.x*14.;
	float r=UV.y;
	float seam=abs(fract(u+.5)-.5);
	float h=.5+.5*cos(3.141593*u);
	float rib=stroke(seam,.048);
	float rim=stroke(1.-r,.023)+stroke(.846-r,.008)+stroke(.097-r,.017);
	float crown=stroke(abs(.77-r)+seam*.198-.087,.012);
	float lace=stroke(abs(.46-r)+seam*.49-.21,.01);
	float wash=1.-smoothstep(.0,.202,abs(fract(.59*r-1.23*t-.14*UV.x)-.5));
	float glint=1.-smoothstep(.04,.44,abs(fract(.71*u-2.7*t)-.5));
	vec3 gold=vec3(2.2,1.22,.31);
	vec3 cold=mix(tone,vec3(.16,.83,1.27),.6*h);
	vec3 ice=cold*(.11+.42*r*r+.18*h+wash*.33);
	ALBEDO=ice+gold*(rim*.86+rib*.47+crown*.82)+cold*(rib*.38+lace*.47+glint*crown*.7);
	ALPHA=cue.y*clamp(.23+.17*h+.51*rim+.44*rib+.54*crown+.22*lace,.0,1.);
}
