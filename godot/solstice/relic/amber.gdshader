shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://solstice/relic/metal.gdshaderinc"
uniform float clock;
varying vec3 normal_world;
varying vec3 eye;
varying vec4 state;
varying float y;
void vertex(){
	state=INSTANCE_CUSTOM;
	y=VERTEX.y;
	normal_world=normalize(MODEL_MATRIX[0].xyz*NORMAL.x+MODEL_MATRIX[1].xyz*NORMAL.y+MODEL_MATRIX[2].xyz*NORMAL.z);
	eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	int m=int(UV.x+.5);
	vec3 view=normalize(eye);
	vec3 n=normalize(normal_world)*sign(dot(normal_world,view));
	float pulse=.5+.5*sin(clock*4.1+state.x+y*2.);
	vec3 amber=mix(vec3(1.,.462,.041),vec3(1.,.079,.008),state.y*.59);
	vec3 paint=m==4?vec3(.073,.029,.006):amber;
	vec3 color=cast_metal(paint,view,n,1.19);
	float dark=step(.12,n.x)*.22;
	color*=m==1?.43:1.;
	if(m==3 || m==7)color+=amber*(.24+.86*pulse);
	if(m==5)color+=vec3(2.8,2.16,.77);
	color+=amber*(.27+.34*abs(y))*(1.-dark)+state.z*vec3(1.,.71,.23);
	float edge=pow(1.-abs(dot(view,n)),2.2);
	ALBEDO=paint_space(color+edge*vec3(2.1,.93,.036));
}
