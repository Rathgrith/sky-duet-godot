shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 span;
uniform float half_width;
uniform float strength;
varying vec2 band;
varying float depth;

void vertex() {
	vec3 a=MODELVIEW_MATRIX[3].xyz;
	vec3 b=a+(VIEW_MATRIX*vec4(span,0.)).xyz;
	float hide=step(-.01,min(a.z,b.z));
	if (a.z>-.01 && b.z<-.01) a=mix(a,b,(-.01-a.z)/(b.z-a.z));
	if (b.z>-.01 && a.z<-.01) b=mix(b,a,(-.01-b.z)/(a.z-b.z));
	vec2 tangent=b.xy*abs(a.z)-a.xy*abs(b.z);
	vec2 axis=vec2(-tangent.y,tangent.x)/max(.00001,length(tangent));
	band=VERTEX.xy;
	vec3 p=mix(a,b,band.x*.5+.5);
	depth=-p.z*(1.-hide);
	p.xy+=axis*band.y*half_width;
	POSITION=PROJECTION_MATRIX*vec4(p,1.);
}

void fragment() {
	float d=abs(band.y);
	float hot=1.-smoothstep(.0,.12,d);
	float halo=1.-smoothstep(.01,.97,d);
	float ends=1.-smoothstep(.69,1.,abs(band.x));
	float near_eye=smoothstep(116.,490.,depth);
	vec3 glow=vec3(.38,.08,1.32)*halo+vec3(1.56,.82,.08)*exp(-d*d*31.)+vec3(1.95,1.8,1.35)*hot;
	ALBEDO=glow;
	ALPHA=ends*near_eye*strength*halo;
}
