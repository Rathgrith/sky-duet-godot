shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec2 arc;
uniform float moment;
uniform float distance_out;
uniform float opacity;
uniform float extent;
uniform bool trail;
varying vec2 uvw;
void vertex(){
	float a=mix(arc.x,arc.y,UV.x);
	float h=UV.y*2.-1.;
	float r=distance_out;
	vec3 dir=vec3(sin(a),0.,cos(a));
	float bend=sin(a*39.+moment*5.)*.061+sin(a*91.-moment*4.)*.033;
	if(trail){
		r-=min(extent*9.,r*.83)*UV.y;
		h=(bend+.251*sin(a*36.+UV.y*.8+moment*2.))*UV.y;
	}
	VERTEX=dir*r+vec3(0.,(h+bend)*extent,0.);
	uvw=vec2(a,h);
}
void fragment(){
	float fade=smoothstep(12.,105.,-VERTEX.z);
	if(fade<.002)discard;
	float x=uvw.x;
	float t=moment;
	float y=trail?UV.y:abs(uvw.y);
	float flow=x*292.+sin(x*73.-t)*2.21+sin(x*53.+t*5.)*.85;
	float curl=sin(x*86.+y*3.-t*3.41);
	float strand=sin(flow+curl*1.15-y*5.+t*3.)*.54+.31*cos(2.37*flow+y*3.-t*3.2)+.15*sin(flow*3.7+t*1.81);
	float body=exp(-y*4.3);
	float tongue=1.-smoothstep(.09,.66+.34*strand,y);
	float veins=exp(-abs(y-.17-.14*strand)*28.);
	float core=exp(-y*11.);
	vec3 flame=mix(vec3(1.42,.033,.006),vec3(1.89,.49,.028),.5+.5*strand);
	vec3 light=flame*(.54+.61*body+.43*veins)+vec3(1.64,1.51,.88)*core;
	float edge=smoothstep(.0,.035,min(UV.x,1.-UV.x));
	float power=trail?(.65+.4*strand)*(1.-y)*.83:tongue+.47*body+.42*veins;
	ALBEDO=light;
	ALPHA=opacity*fade*edge*clamp(power,.0,1.);
}
