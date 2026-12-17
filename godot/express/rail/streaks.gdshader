shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
#include "res://scenery/valley_color.gdshaderinc"
uniform float clock;
uniform float hit;
uniform float life;
uniform float alarm;
varying float spark;
varying float shard;
void vertex(){
	float l=COLOR.r;
	shard=COLOR.g;
	if(shard>.5){
		float t=1.-hit;
		float broad=1.+2.*smoothstep(160.,1750.,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
		vec3 center=vec3(201.-187.*life,23.*broad,0.);
		vec3 d=VERTEX;
		vec3 axis=normalize(cross(d,vec3(0.,1.,0.)));
		spark=step(.2,l);
		float v=max(.0,1.-pow(1.-t,2.));
		VERTEX=center+broad*(d*(3.+v*(14.+40.*l)-UV.x*(4.+11.*l))+axis*UV.y*(.6+.54*l)+vec3(-37.*t,-25.*t*t,0.));
	}else{
		float x=mod(VERTEX.x-clock*(129.+l*53.),515.);
		float u=fract(x/23.3);
		spark=step(.69,l);
		VERTEX.x=x-272.-UV.x*mix(l*24.+9.,5.,spark);
		VERTEX.y+=UV.y*(.7-.48*l)+spark*6.7*u*(1.-u);
		VERTEX.z+=sign(VERTEX.z)*((.8+2.*l)*u*spark+UV.y*.3);
	}
}
void fragment(){
	vec3 tint=mix(vec3(.1,1.4,1.15),vec3(2.8,.86,.2),max(spark,alarm));
	ALBEDO=valley_paint(tint+hit);
	ALPHA=pow(1.-abs(UV.y),2.)*(1.-UV.x)*(shard>.5?hit:1.);
}
