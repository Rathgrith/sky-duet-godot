shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform sampler2D chart : filter_linear, repeat_disable;
uniform float night;
uniform float clock;
uniform vec3 origin;
varying vec3 p;

void vertex(){
	p=VERTEX+vec3(.0,-387.,-3900.);
	p.y+=(textureLod(rock,(p.xz+vec2(clock*9.,0.))/4500.,0.).r-.45)*530.;
	VERTEX=p;
}
void fragment(){
	vec2 uv=p.xz+clock*vec2(13.,4.);
	float swell=texture(rock,uv/3640.).r;
	float curl=texture(rock,uv/1250.+swell*.36).r;
	float mist=texture(rock,uv/531.+curl*.29).r;
	float density=smoothstep(.46,.725,swell*.55+curl*.31+mist*.14);
	vec3 tint=mix(vec3(.126,.14,.25),vec3(.601,.342,.36),density);
	float a=density*.31*(1.-smoothstep(5500.,10370.,length(p.xz+vec2(0.,3900.))));
	vec4 relief=textureLod(chart,(origin.xz+p.xz)/(64.*705.)+.5,0.);
	float floor_y=(dot(relief.rg,vec2(65280.,255.))-16384.)*.125-origin.y;
	a*=smoothstep(3.,105.,p.y-max(-575.,floor_y));
	tint*=mix(vec3(.28,.44,.67),vec3(1.16,.99,.81),relief.b);
	if(night>.5)tint*=vec3(.131,.109,.294);
	ALBEDO=tint;
	ALPHA=a;
	ALBEDO=valley_paint(ALBEDO);
}
