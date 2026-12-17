shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
uniform float dark=0.;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
varying vec2 p;
void vertex(){ p=VERTEX.xz; }
float rule(float x,float width){
	float d=clamp(fwidth(x)*.57,.002,.067);
	return 1.-smoothstep(width-d,width+d,abs(x));
}
void fragment(){
	float r=length(p);
	float a=atan(p.y,p.x);
	vec3 steel=vec3(.088,.129,.183);
	vec3 line=vec3(.729,.867,.934);
	float grit=texture(field,p*.62).r;
	float cloud=texture(field,p*.052).r;
	float wear=.81+.16*cloud+.15*grit;
	float tiles=max(rule(fract(p.x*.25+.5)-.5,.0011),rule(fract(p.y*.25+.5)-.5,.0011));
	vec3 col=mix(steel,vec3(.021,.038,.064),smoothstep(11.,17.,r));
	col*=wear*(1.-.49*tiles);
	float rail=rule(r-11.5,.25);
	col=mix(col,vec3(.009,.016,.026),rail*.83);
	float ticks=step(.08,sin(132.*a))*rule(r-11.51,.054);
	float markings=rule(r-10.96,.017)+rule(r-10.71,.014)+rule(r-11.84,.027)+ticks*.67;
	float service=rule(abs(p.x)-14.,.041)+rule(abs(p.y)-14.,.041);
	float pair=rule(abs(p.x)-1.85,.027)*step(5.,abs(p.y))*step(abs(p.y),10.55);
	float dash=rule(p.x,.041)*step(.5,fract(.4*p.y))*step(abs(p.y),10.43);
	col=mix(col,line,clamp(.46*markings+.48*service+.36*pair+.46*dash,0.,1.));
	float guide=step(.64,cos(a*24.))*rule(r-11.41,.038);
	float lights=exp(-abs(r-11.41)*9.)*step(.64,cos(a*24.));
	float shadow=exp(-pow(length(p*vec2(.186,.139)),2.));
	col*=1.-.58*shadow;
	col*=1.-.44*dark;
	col+=vec3(.22,.75,1.4)*(guide+lights*.43);
	col+=vec3(.945,.539,.139)*rule(r-12.63,.044)*step(0.,cos(a*118.+r*7.9));
	ALBEDO=col;
	ALPHA=clamp(.756+.103*shadow+.11*grit+.24*markings+.41*guide,.76,.994);
}
