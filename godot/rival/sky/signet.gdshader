shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;

uniform float clock;
uniform float closing;
uniform float alpha;
uniform bool stellar;
uniform bool safe;
varying vec2 p;
void vertex(){ p=VERTEX.xy; }
float edge(float delta,float width,float aa){
	return 1.-smoothstep(width,width+aa,abs(delta));
}
void fragment(){
	float r=length(p);
	float a=atan(p.y,p.x+1.e-6);
	float aa=clamp(fwidth(r),.004,.03);
	float outer=edge(r-.82,.011,aa);
	float approaching=edge(r-.82*closing,.009,aa);
	float ticks=edge(r-.877,.026,aa)*smoothstep(.82,.88,cos(48.*a));
	float flare=exp(-abs(r-.82)*18.);
	float spin=clock*1.8;
	float feathers=cos(12.*a+spin);
	float brass=.0;
	if(stellar){
		float k=abs(cos(4.*a+spin));
		float compass=edge(r-.54-.22*k*k,.012,aa);
		float compass2=edge(r-.52+.1*k*k,.007,aa);
		brass=max(compass,compass2);
	}else{
		float cut=.55+.185*feathers;
		brass=edge(r-cut,.012,aa)*smoothstep(.52,.78,r);
		float lateral=abs(cos(a*4.+spin*.2));
		brass=max(brass,smoothstep(.966,.991,lateral)*edge(r-.84,.12,aa));
	}
	float line=max(max(outer,ticks),max(brass,approaching));
	vec3 start=stellar?vec3(1.88,.74,.16):vec3(2.16,.16,.036);
	vec3 col=safe?vec3(.08,1.42,.94):mix(start,vec3(2.4,.025,.045),smoothstep(.62,1.,closing));
	float inner=(1.-smoothstep(.54,.82,r))*.052*closing;
	ALBEDO=col+vec3(1.,.74,.51)*line*line;
	ALPHA=alpha*clamp(.81*line+.44*flare+inner,.0,1.);
}
