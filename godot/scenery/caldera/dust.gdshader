shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D layer : filter_linear, repeat_disable;
uniform sampler2D distance_buffer : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D lake_noise : repeat_enable, filter_linear;
uniform float seconds;
uniform vec2 pan_blur;
#include "res://scenery/caldera/aerosol.gdshaderinc"

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

// Airborne ochre only gathers below the cloud base. Intersect the
// altitude slab first so a ray that misses the sand costs no noise taps.
float sand(vec3 o,vec3 v,float dist){
	float dy=(v.y>=.0?1.:-1.)*max(.00001,abs(v.y));
	float lo=(69.-o.y)/dy;
	float hi=(1720.-o.y)/dy;
	float start=max(70.,min(lo,hi));
	float stop=min(min(18600.,dist),max(lo,hi));
	if(start>=stop)return 0.;
	float step_size=(stop-start)/7.;
	float optical=0.;
	for(int i=0;i<7;i++){
		float s=start+(float(i)+.47)*step_size;
		vec3 p=o+v*s;
		vec3 q=vec3(p.x,p.z,p.y)*vec3(.000061,.000089,.000271);
		q+=vec3(seconds*.00097,-seconds*.00091,.073);
		vec3 n=textureLod(lake_noise,q,0.).rgb;
		float n2=textureLod(lake_noise,q*vec3(1.9,4.3,3.1)+n.yzx*.16,0.).g;
		float plume=smoothstep(.391,.846,n.r*.58+n.g*.22+n2*.246);
		float band=1.-smoothstep(270.,1580.,p.y-n.r*125.);
		optical+=band*plume*plume;
	}
	return 1.-exp(-optical*step_size*.000146);
}
// Local columns of sand rise in the lee of the larger mesas.
// Reject them analytically before sampling the moving dust density.
float thermal(vec3 eye,vec3 d,float depth,vec3 base,float seed){
	vec3 axis=base+vec3(0.,540.,0.)-eye;
	float z=clamp(dot(axis,d),.0,depth);
	if(length(axis-z*d)>930.)return 0.;
	float clock=seconds*.193+seed;
	float haze=0.;
	for(int i=0;i<9;i++){
		float s=z+(float(i)-4.)*97.;
		if(s<0.||s>=depth)continue;
		vec3 p=eye+d*s-base;
		float h=p.y/1140.;
		if(h<.0||h>1.)continue;
		vec2 offset=p.xz+vec2(290.*h*h+41.*sin(clock+h*5.),55.*cos(clock*.6+h*5.));
		float radius=65.+278.*h*h+116.*exp(-h*16.);
		float q=length(offset)/radius;
		if(q>1.4)continue;
		float a=clock*.61+h*2.46;
		vec2 swirl=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*offset;
		float n=textureLod(lake_noise,vec3(swirl*.00094,h*.294-clock*.027),0.).r;
		float body=1.-smoothstep(.19,1.18,q-.39*(n-.47));
		haze+=body*smoothstep(.23,.69,n)*(1.-smoothstep(.31,.97,h));
	}
	return 1.-exp(-haze*.42);
}
void fragment(){
	vec2 px=.56/vec2(textureSize(layer,0));
	vec4 field=texture(layer,SCREEN_UV);
	field=field*.52+.12*(texture(layer,SCREEN_UV+px)+texture(layer,SCREEN_UV-px)
		+texture(layer,SCREEN_UV+vec2(px.x,-px.y))+texture(layer,SCREEN_UV+vec2(-px.x,px.y)));
	if(dot(pan_blur,pan_blur)>.000001)
		field=field*.56+.22*(texture(layer,SCREEN_UV+pan_blur*.29)+texture(layer,SCREEN_UV-pan_blur*.29));
	float z=textureLod(distance_buffer,SCREEN_UV,.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
	vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 p=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float dist=length(p.xyz)/max(.000001,p.w);
	vec3 ray=mat3(INV_VIEW_MATRIX)*normalize(p.xyz);
	float t=smoothstep(.0,1.,eclipse);
	float night=t*t;
	float mu=max(0.,dot(ray,sun));
	float front=25000.*field.b*field.b;
	float shade=clamp(1.6*field.r/max(.01,field.a),.0,1.45);
	vec3 gold=mix(vec3(1.64,.681,.236),vec3(.78,.175,.045),night);
	vec3 dusk=mix(vec3(.138,.112,.226),vec3(.019,.031,.083),night);
	vec3 cloud=gold*shade*(.433+1.21*pow(mu,8.))+dusk*(.52+1.13*field.g);
	cloud+=gold*.56*pow(mu,22.)*pow(1.-field.a,2.);
	cloud=mix(cloud,atmos(ray),smoothstep(7500.,32100.,front)*.66);
	float cover=field.a*smoothstep(-30.,max(60.,.12*front),dist-front);
	float grains=sand(CAMERA_POSITION_WORLD,ray,dist);
	float dust=thermal(CAMERA_POSITION_WORLD,ray,dist,vec3(-1930.,183.,2570.),2.3);
	dust+=thermal(CAMERA_POSITION_WORLD,ray,dist,vec3(3160.,189.,-1095.),6.);
	dust+=thermal(CAMERA_POSITION_WORLD,ray,dist,vec3(-530.,193.,-6270.),4.6);
	grains+=min(1.,dust)*(1.-grains);
	vec3 scatter=mix(vec3(.86,.313,.084),vec3(.287,.063,.062),night);
	scatter*=.73+pow(mu,11.)*.75;
	ALPHA=grains+cover*(1.-grains);
	ALBEDO=display_color((grains*scatter+cloud*cover*(1.-grains))/max(.0001,ALPHA));
}
