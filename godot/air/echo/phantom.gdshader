shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;
uniform float age;
uniform float strength;
uniform float mirror;
uniform float launch;
uniform float scatter;
uniform mat3 port;
uniform mat3 starboard;
uniform mat3 dial;
varying vec3 hull;
varying float dial_mark;

void vertex() {
	hull=VERTEX;
	float part=UV2.x;
	dial_mark=step(1.5,part);
	if(abs(part)>.5) {
		vec3 anchor=vec3(part*3.17,.51,-1.67);
		mat3 hinge=starboard;
		if(part<0.)hinge=port;
		if(part>1.5){
			anchor=vec3(0.,1.22,2.8);
			hinge=dial;
		}
		VERTEX=anchor+hinge*(VERTEX-anchor);
		NORMAL=hinge*NORMAL;
	}
	VERTEX*=vec3(1.+.18*scatter,1.+.9*scatter,1.+.73*scatter);
	VERTEX.y+=scatter*1.4*sin(hull.x*.83+hull.z*.42+mirror);
}
void fragment() {
	float rim=pow(1.-abs(dot(normalize(NORMAL),VIEW)),2.);
	float drift=(hull.z+.24*mirror*hull.x)*.47-age*4.1;
	float line=1.-smoothstep(.03,.115+min(.26,fwidth(drift)),abs(fract(drift)-.5));
	float sheen=.35+.65*pow(.5+.5*cos(.6*drift),3.);
	vec3 ink=mix(vec3(.038,.009,.23),vec3(.074,.013,.27),mirror*.5+.5);
	vec3 prism=mix(vec3(.062,.66,1.57),vec3(1.16,.052,.46),launch);
	vec3 film=mix(ink,prism,.24*line+.16*sheen);
	float accent=clamp(rim*.82+.09*line+dial_mark*.2,0.,1.);
	ALBEDO=mix(film,prism*1.25,accent)+vec3(1.8,2.22,2.7)*scatter;
	ALPHA=strength*(.75+.18*accent+.07*line);
}
