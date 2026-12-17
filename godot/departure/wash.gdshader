shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float clock;
uniform float roll;
uniform vec3 tint : source_color;
varying float fade;
varying vec3 paint;
void vertex(){
	float i=float(INSTANCE_ID);
	float side = mod(i,2.)*2.-1.;
	float seed = fract(sin(i*7.91)*874.25);
	float phase = fract(i*.618);
	float d=fract(i*.3167)*141.;
	float life=clock-3.446-sqrt(d/16.53);
	float u=clamp(life/1.7,0.,1.);
	vec3 p=vec3(side*(3.77+1.65*(seed-.5)+life*(3.4+phase*2.64)),.18+life*(.22+phase*.92),-d+life*9.);
	vec2 size=vec2(1.,.46)*(1.3+4.52*u+1.9*phase);
	fade=.47*smoothstep(0.,.05,u)*(1.-u);
	paint=vec3(.82,.91,1.);
	if(i<70.){
		float v=fract(seed+clock*.13);
		float lift=smoothstep(3.2,4.55,clock)*(1.-smoothstep(4.53,5.95,clock));
		p=vec3(side*(7.+4.*phase+v*8.),.35+v*(.69+.31*lift),d*.46-49.);
		size=vec2(1.3,.42)*(1.73+3.2*v)*(.6+phase);
		fade=.146*sin(3.14159*v)*(1.+lift);
	}
	if(i>=230.){
		float z=d*1.326-147.;
		float after=clamp((roll+z+9.)/26.,0.,1.);
		float h=.17+5.2*seed+sin(i+clock*1.7)+after*(.8+phase)*3.7;
		p=vec3(side*(5.+10.*phase+3.*sin(clock+11.*seed)+after*5.),h,z+2.46*clock+after*4.);
		paint=mix(tint,vec3(1.,.44,.55),.69);
		size=vec2(.185,.108+.08*sin(i+clock*3.4))*(.65+phase);
		fade=.94*smoothstep(.03,.12,h);
	}
	vec3 eye=(MODELVIEW_MATRIX*vec4(p,1.)).xyz;
	eye.xy+=VERTEX.xy*size;
	POSITION=PROJECTION_MATRIX*vec4(eye,1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	ALBEDO=paint;
	ALPHA=fade*pow(max(0.,1.-dot(p,p)),2.);
}
