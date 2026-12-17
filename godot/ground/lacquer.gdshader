shader_type spatial;
render_mode cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"

// Each surface contains the original linear pigment encoded with a square
// root, a lamp intensity in vertex alpha, and motion channels in the UVs.
// The fixed and moving parts therefore share one draw for each target.
varying vec3 pigment;
varying float lamp;
varying vec3 pattern;
varying float pulse;
void vertex(){
	vec3 site=MODEL_MATRIX[3].xyz;
	float offset=dot(site.xz,vec2(.012,.006));
	float t=TIME+offset;
	pulse=sin(t*2.87);
	pigment=COLOR.rgb*COLOR.rgb;
	lamp=COLOR.a;
	pattern=VERTEX;
	if(abs(UV.x)>.001){
		float theta=UV.x*t;
		if(abs(UV.x-.14)<.01)theta=.43*sin(.74*t);
		float s=sin(theta), c=cos(theta);
		mat2 turn=mat2(vec2(c,-s),vec2(s,c));
		float pivot = VERTEX.y < 14.0 ? 0.4454 : 0.0;
		VERTEX.z-=pivot;
		VERTEX.xz=turn*VERTEX.xz;
		VERTEX.z+=pivot;
		NORMAL.xz=turn*NORMAL.xz;
		if(VERTEX.y>42.)VERTEX.y+=1.72*sin(1.76*t);
		else if(VERTEX.y>20.)VERTEX.y+=.66*sin(t*1.55);
		else VERTEX.y+=.088*sin(3.21*t);
	}
	if(abs(UV.y)>.01){
		float open=smoothstep(.38,.96,sin(t*.39));
		VERTEX.x+=UV.y*(9.44*open);
	}
}
void fragment(){
	float grazing=1.-abs(dot(NORMAL,VIEW));
	vec3 finish=pigment;
	float shine=smoothstep(.06,.27,finish.r-1.24*finish.b);
	if(lamp<.1 && pattern.y>1.32 && pattern.y<1.69 && length(pattern.xz)>49.){
		vec2 tile=pattern.xz/vec2(13.2,6.6);
		tile.x+=.50*mod(floor(tile.y),2.);
		vec2 seam=.5-abs(fract(tile)-.5);
		finish*=.71+.29*smoothstep(.002,.033,min(seam.x,seam.y));
	}
	ALBEDO=finish;
	METALLIC=.21+.37*shine;
	ROUGHNESS=.61-.23*shine;
	EMISSION=finish*(.035+(.09+.11*shine)*grazing*grazing);
	if(lamp>.21){
		EMISSION=finish*lamp*(.96+.27*pulse+.82*grazing);
		METALLIC=.17;
		ROUGHNESS=.29;
	}
	if(lamp>.94){
		float hot=.5+.5*cos(pattern.y*.294-TIME*2.2);
		float flare=pow(max(.0,grazing),2.);
		EMISSION=vec3(1.21,.004,.046)*(.87+hot+1.3*abs(NORMAL.y))+vec3(.84,.296,.12)*(flare+.13*hot);
		ROUGHNESS=.119;
		METALLIC=.64;
	}
	ALBEDO=valley_paint(ALBEDO);
	EMISSION=valley_paint(EMISSION);
}
