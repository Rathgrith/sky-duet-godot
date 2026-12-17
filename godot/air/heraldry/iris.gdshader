shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float clock;
uniform float power;
varying vec2 q;
void vertex(){ q=VERTEX.xy; }
void fragment(){
	float r=length(q);
	float a=atan(q.y,q.x+.00001);
	float pupil=length(q*vec2(2.41,1.12));
	float edge=max(fwidth(pupil),.014);
	float slit=1.-smoothstep(.89,.89+edge,pupil);
	float inner=1.-smoothstep(.017,.017+edge,abs(pupil-.94));
	float whirl=.55+.18*cos(37.*a+clock*.71)+.18*cos(61.*a+10.*r-clock);
	float gold=1.-smoothstep(.003,.05,abs(r-.823));
	float ring=pow(.5+.5*sin(39.*r+2.9*clock),5.);
	vec3 green=mix(vec3(.009,.107,.051),vec3(.021,1.51,.42),whirl);
	vec3 iris=green*(.64+.78*ring)*(1.-smoothstep(.81,1.09,r));
	iris=mix(iris,vec3(.003,.008,.02),slit);
	iris+=vec3(.8,.41,.004)*gold*.64+vec3(.16,1.,.46)*inner;
	float reflection=1.-smoothstep(.048,.131,length(q-vec2(-.42,.39*sign(VIEW.y+.03))));
	ALBEDO=iris*power+vec3(.84,1.12,.79)*reflection+.022;
}
