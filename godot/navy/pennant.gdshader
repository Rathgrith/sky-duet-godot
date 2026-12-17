shader_type spatial;
render_mode cull_disabled;
uniform float clock;
varying float shade;
void vertex(){
	float u=UV.x;
	float p=7.1*u-clock*4.3+.55*UV.y;
	VERTEX.x+=u*(1.15*sin(p)+.37*sin(2.3*p));
	VERTEX.y+=u*(.42*cos(p)+.18*sin(1.7*p));
	shade=.81+.22*sin(p);
}
void fragment(){
	ALBEDO=vec3(.533276,.028426,.020289)*shade;
	METALLIC=.11;
	ROUGHNESS=.67;
}
