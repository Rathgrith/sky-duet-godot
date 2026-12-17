shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
#include "res://scenery/valley_color.gdshaderinc"
uniform float clock;
uniform float life;
uniform float hit;
uniform float alarm;
varying vec3 p;
varying float far;
varying vec3 to_eye;
void vertex(){
	far=smoothstep(275.,2200.,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
	VERTEX.yz*=1.+2.5*far;
	p=VERTEX;
	to_eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(p,1.)).xyz;
}
void fragment(){
	float x=p.x;
	float a=UV.y;
	vec3 n=normalize(cross(dFdy(p),dFdx(p)));
	float edge=pow(max(.0,1.-abs(dot(normalize(to_eye),n))),5.);
	float glint=1.-smoothstep(70.,240.,length(to_eye));
	float ribbon=sin(a*9.+cos(.032*x-clock*3.2)*.26);
	float flow=.5+.5*cos(x*.041+clock*6.+.57*cos(8.*a));
	float pulse=pow(flow,11.);
	float ripples=smoothstep(.96,.985,ribbon)*pulse;
	float crest=smoothstep(.92,.99,sin(.037*x+clock*5.2+sin(6.*a)*.44));
	vec3 tint=mix(vec3(.1,.86,.74),vec3(1.,.21,.04),.77*alarm);
	vec3 sheen=tint*(.011+.16*edge+.04*pulse+.25*ripples+.057*crest);
	// A lattice of interlocking diamonds, carried past the camera on the wind.
	vec2 net=fract(vec2((x+clock*19.)*.12+a*3.8,(x+clock*19.)*.12-a*3.8));
	float grid=smoothstep(.958,.994,max(net.x,net.y));
	sheen+=tint*glint*grid*edge*(.1+.58*pulse);
	sheen+=vec3(.96,.62,.23)*(.13*edge*edge*flow+hit*(.19+ripples*1.1+crest*.83));
	float level=smoothstep(.0,.17,a)*smoothstep(.0,.17,3.14159-a)*smoothstep(.0,27.,271.-abs(x));
	ALBEDO=valley_paint(sheen);
	ALPHA=level*(.52+far*.48)*clamp(.7+.1*life+hit,.0,1.)*smoothstep(0.,1.,life+hit);
}
