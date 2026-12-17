shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded, fog_disabled;
uniform float age;
uniform float gain;
uniform float moon;
varying vec2 seal;

// Keep the seven-treasure pattern in surface space through the pan.
void vertex(){
	seal=VERTEX.xy;
	VERTEX.z=.14-.32*dot(seal,seal);
}
float narrow(float a,float w){
	return 1.-smoothstep(w,w+max(.0012,fwidth(a)),abs(a));
}
void fragment(){
	float r=length(seal);
	float theta=atan(seal.y,seal.x);
	float h=age-r*.66;
	float visibility=smoothstep(-.03,.08,h)*(1.-smoothstep(.67,.999,r))*smoothstep(.10,.25,r);
	vec2 tile=seal*vec2(9.,6.);
	float a=length(fract(tile+.5)-.5)-.47;
	float b=length(fract(tile)-.5)-.47;
	float thread=narrow(a,.013)+narrow(b,.013);
	float shine=exp(-39.*abs(h-.056));
	float river=exp(-14.*abs(h-.081));
	float lace=narrow(r-.684-.033*cos(12.*theta+age),.0026);
	float shell=narrow(r-.649,.003)+narrow(r-.708,.002);
	vec3 ruby=mix(vec3(1.17,.009,.078),vec3(.59,.005,.113),moon);
	vec3 gold=vec3(2.82,.953,.208);
	if(visibility<.005)discard;
	ALBEDO=mix(ruby,gold,min(1.,shine+.49*thread+.71*shell))+river*vec3(.44,.08,.03);
	ALPHA=clamp(visibility*gain*(.18+.20*thread+.47*shine+.31*lace+.31*shell),0.,1.);
}
