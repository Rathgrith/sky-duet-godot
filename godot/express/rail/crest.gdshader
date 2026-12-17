shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform float clock;
uniform float life;
uniform float hit;
uniform float alarm;
varying vec3 p;
varying vec4 ink;
varying float alive;
void vertex(){
	ink=COLOR;
	alive=step(UV.x-.25,life);
	vec3 v=VERTEX;
	float dist=distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz+vec3(v.x,0.,0.));
	float far=smoothstep(185.,2350.,dist);
	vec3 center=vec3(201.-(UV.x-1.)*187.,0.,0.);
	vec3 d=v-center;
	d.y+=sin(clock*2.8+UV.x*1.3)*.65;
	d.y+=pow(abs(d.z)/14.,1.6)*sin(clock*4.5-d.x*.051)*2.11;
	d*=1.+far*3.5;
	d.y+=far*31.;
	v=center+d;
	VERTEX=v;
	p=v;
}
void fragment(){
	vec3 n=normalize(cross(dFdy(p),dFdx(p)));
	vec3 sun=vec3(.41,.57,-.735);
	vec3 col=ink.rgb*ink.rgb*(.24+.44*abs(dot(n,sun))+.28*abs(n.y));
	col+=ink.a*ink.rgb*(.62+.25*sin(clock*6.-p.x*.267));
	col+=vec3(1.65,.39,.1)*(.74*alarm+hit*1.2);
	if(alive<.5)discard;
	ALBEDO=valley_paint(col);
}
