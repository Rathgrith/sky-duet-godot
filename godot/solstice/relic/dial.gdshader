shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://solstice/relic/metal.gdshaderinc"
uniform float ember;
uniform float heat;
uniform float lamp;
uniform float index;
uniform float phase;
uniform float time_s;
uniform float blast;
varying vec3 point;
varying vec3 normal_world;
varying vec3 eye;
varying vec3 panel;
varying float sector;

void vertex(){
	panel=VERTEX;
	float group=UV.y;
	float elapsed=phase+index*1.491;
	float a=group<.5?.0:group<1.5?elapsed*.072:group<2.5?-elapsed*.21:elapsed*.119;
	mat2 turn=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
	vec3 v=VERTEX;
	v.xy=turn*v.xy;
	vec3 n=NORMAL;
	n.xy=turn*n.xy;
	if(group>1.5 && group<2.5)v.xy*=1.-.042*blast;
	normal_world=normalize(MODEL_MATRIX[0].xyz*n.x+MODEL_MATRIX[1].xyz*n.y+MODEL_MATRIX[2].xyz*n.z);
	eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(v,1.)).xyz;
	point=v;
	sector=group;
	VERTEX=v;
}

void fragment(){
	int mat=int(UV.x+.5);
	vec3 view=normalize(eye);
	vec3 n=normalize(normal_world)*sign(dot(view,normal_world));
	float span=length(eye);
	float angular=fract(atan(point.x,point.y)/6.2831853+1.);
	float distance_to_glow=abs(length(point.xy)-418.);
	float grain=hash(floor(vec2(dot(panel,vec3(.46,.26,.7)),panel.y)*.41));
	vec3 black=vec3(.024,.031,.055);
	vec3 face=vec3(.056,.088,.142);
	if(mat==1)face=vec3(.497,.187,.049);
	if(mat==2)face=vec3(.945,.55,.142);
	if(mat==3)face=vec3(.924,.791,.603);
	if(mat==4)face=vec3(.074,.11,.177);
	if(mat>=5)face=black;
	float sheen=mat==4?2.:mat==2?1.4:.52;
	vec3 color=cast_metal(face,view,n,sheen)*(.92+.13*grain);
	float pulse=.82+.18*sin(time_s*2.8-index*1.93);
	vec3 quiet=vec3(.95,.362,.075);
	vec3 hot=vec3(2.26,.058,.008);
	float progress=1.-smoothstep(heat-.004,heat+.004,angular);
	// Engraved concentric register and alternating notches. They average
	// out in the distance before the width falls below a screen pixel.
	float radius=length(panel.xy);
	float local=atan(panel.y,panel.x);
	float fine=1.-smoothstep(940.,2760.,span);
	float burr=.5+.5*sin(radius*1.16+sin(local*8.));
	float glyph=smoothstep(.41,.48,abs(fract(18.*local+radius*.027)-.5));
	if(mat==1||mat==2)color*=1.-fine*(.22*burr+.24*glyph);
	vec3 shine=mix(quiet,hot,ember);
	if(mat==4)color+=shine*(.034+ember*.38);
	if(mat==5)color+=shine*(.34+.71*ember)*pulse;
	if(mat==6){
		float level=sector<.5?progress:.0;
		if(distance_to_glow>60.)level=.67;
		color+=quiet*.14+hot*ember*(.32+level*1.61)*pulse+vec3(1.34,.31,.041)*level*ember*heat;
	}
	if(mat==7)color+=shine*(.31+ember*.93);
	if(mat==9){
		color=mix(vec3(.09,.057,.039),vec3(.118,.005,.008),ember);
		color+=vec3(3.15,.066,.003)*progress*ember;
		color+=vec3(1.71,1.28,.47)*exp(-abs(angular-heat)*62.)*ember;
	}
	float edge=exp(-abs(radius-418.)*.027);
	float painted=pow(.5+.5*cos(angular*6.2831853*12.),5.);
	color+=hot*ember*(.039+.114*heat)*edge*(.33+painted);
	if(mat<=4)color*=mix(vec3(1.),vec3(1.12,.52,.46),ember*.91);
	color+=vec3(.88,.064,.017)*blast*(.48+edge);
	// Etching is subpixel at long distance. Carry a broad red reflection
	// around every segment while a bird is travelling to this portal.
	float far_light=smoothstep(2100.,10500.,span);
	color+=hot*ember*far_light*(.18+.24*heat);
	color=mix(color,vec3(.24,.094,.05),smoothstep(6100.,23000.,span)*(.73-.32*ember));
	ALBEDO=paint_space(color*lamp);
}
