shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// UV.x is the baked light channel, UV.y the metal fraction. Stationary
// markings stay attached to each vane when the hinge folds or rolls.
uniform float charge;
uniform float deployed;
uniform int family;
varying vec3 obj;
void vertex(){ obj=VERTEX; }
float line(float d,float w,float a){
	return 1.-smoothstep(w,w+a,abs(d));
}
void fragment(){
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	float lit=UV.x;
	vec3 n=normalize(NORMAL);
	float rim=pow(1.-abs(dot(n,VIEW)),3.);
	float horizon=reflect(-VIEW,n).y;
	vec3 sky=mix(vec3(.15,.29,.48),vec3(.95,.69,.31),smoothstep(-.12,.07,horizon));
	float spec=exp(-abs(horizon-.04)*15.)+.31*rim;
	float side=family==2?obj.y:obj.z;
	vec2 st=vec2(obj.x+side*.24,side-obj.x*.17);
	st*=vec2(1.44,1.16);
	float aa=max(.004,max(fwidth(st.x),fwidth(st.y))*.53);
	float near=1.-smoothstep(.04,.26,aa);
	vec2 g=abs(fract(st+.5)-.5);
	float joint=max(line(g.x,.007,aa),line(g.y,.008,aa));
	float edge=line(g.x-.024,.006,aa);
	float pin=line(g.x-.063,.008,aa)*line(fract(st.y*5.)-.5,.061,aa*4.);
	float pattern=near*(1.-lit);
	float facet=sin(dot(floor(st),vec2(11.1,2.4)));
	vec3 paint=pigment*(.92+facet*.079-joint*pattern*.73);
	paint+=vec3(.27,.29,.34)*pattern*(.32*edge+.64*pin);
	ALBEDO=paint*(1.-.45*lit);
	METALLIC=UV.y*.83+.13;
	ROUGHNESS=.433-UV.y*.209+joint*pattern*.135;
	EMISSION=paint*(.114+rim*.09)+sky*(.03+.148*spec)*(.19+UV.y);
	EMISSION+=pigment*lit*(.032+charge*1.17+deployed*.54);
}
