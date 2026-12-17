// View-ray integration of a high, three-armed cloud bank. Red and green
// remain irradiance and sky fill; B/A are shared with the flight particles.
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform sampler3D volume : filter_linear, repeat_enable;
uniform sampler3D front : filter_linear, repeat_enable;
uniform sampler3D detail : filter_linear, repeat_enable;
uniform vec3 sun;
uniform vec3 eye;
uniform vec3 ray_right;
uniform vec3 ray_up;
uniform vec3 ray_forward;
uniform float wind;
uniform float lift;
uniform vec2 deck;
uniform vec2 center;
uniform vec4 weather;
uniform float sortie;
uniform float spin;
uniform float storm_cover=-1.;
uniform int area;
uniform float night;
uniform bool ridge;
uniform vec4 arc;
uniform bool eye_active=false;
#include "res://scenery/cloud_lane.gdshaderinc"
#include "res://scenery/cloud_history.gdshaderinc"

float density(vec3 p,float dist){
	float h=(p.y-lift-720.)/5700.;
	vec2 rel=p.xz-vec2(-660.,1280.);
	float r=max(1.,length(rel));
	vec2 dir=rel/r;
	// cos(3 theta + phi) is continuous across the azimuth wrap.
	vec2 three=dir*(4.*dir.xx*dir.xx-vec2(3.,1.));
	float phi=r*.00083+wind*.006;
	float spiral=dot(three,vec2(cos(phi),sin(phi)));
	vec3 grain=textureLod(detail,vec3(p.xz*.000117,h*.51),0.).rgb;
	float bank=textureLod(volume,vec3((p.xz+deck)/26000.+.5,h),0.).r;
	float base=.291+.148*spiral+.24*(grain.r-.5);
	float body=1.-smoothstep(.046,.3,abs(h-base));
	float sheet=smoothstep(.04,.215,h)*(1.-smoothstep(.476,.899,h));
	float arms=smoothstep(.35,.93,spiral+.26*grain.g)*smoothstep(1500.,3500.,r);
	float coarse=(.29*bank+body*arms*.586+sheet*(grain.r*.52+grain.g*.16-.368));
	if(coarse>.082){
		vec3 curl=textureLod(detail,p.zxy/2630.+grain*.14,0.).rgb;
		coarse+=dot(curl-.48,vec3(.17,.27,.13));
		if(dist<9200.)coarse+=(textureLod(detail,p/727.+curl*.197,0.).g-.5)*.18;
	}
	// Preserve the cockpit weather sample inside the volume.
	return mix(bank,coarse,smoothstep(300.,1900.,dist))-.306;
}

void fragment(){
	vec3 main_ray=ray_forward+ray_right*(UV.x*2.-1.)+ray_up*(1.-UV.y*2.);
	vec2 jitter=(fract(strata*vec2(49.,37.)/64.)-.4921875)*1.21*SCREEN_PIXEL_SIZE;
	vec3 ray=normalize(main_ray+(ray_right*jitter.x-ray_up*jitter.y)*float(feedback>0.));
	vec3 origin=eye+wind*vec3(9.,.0,2.);
	float dy=(ray.y>=.0?1.:-1.)*max(.00001,abs(ray.y));
	float lo=(lift+740.-eye.y)/dy;
	float hi=(lift+6360.-eye.y)/dy;
	float start=max(6.,min(lo,hi));
	float stop=min(31900.,max(lo,hi));
	float rnd=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715)))+strata*.609375);
	float transmission=1.;
	vec3 color=vec3(0.);
	float facing=max(0.,dot(ray,sun));
	float gap=smoothstep(.948,.988,facing)*(1.-smoothstep(4200.,5710.,eye.y));
	float ds=max(81.,(stop-start)/mix(22.,39.,quality));
	float z=start+ds*rnd;
	for(int i=0;i<41;i++){
		if(z>=stop || transmission<.01 || gap>.999)break;
		vec3 p=origin+ray*z;
		float d=density(p,z);
		if(d>.0){
			float alpha=1.-exp(-.0084*min(ds,590.)*smoothstep(.0,.38,d));
			float slope=d-density(p+sun*241.,z);
			float shadow=clamp(.53+1.74*slope-.89*d,.026,1.);
			float lining=(1.-smoothstep(.016,.26,d))*(.41+.59*pow(facing,9.));
			float direct=shadow*shadow+.33*lining;
			float fill=.16+.49*shadow+.24*smoothstep(710.,3290.,p.y-lift);
			float weight=transmission*alpha*(1.-smoothstep(17700.,31400.,z));
			color+=vec3(direct,fill,sqrt(min(z,25000.)/25000.))*weight;
			transmission-=weight;
		}
		z+=ds;
	}
	float cover=1.-transmission;
	vec3 result=cover<.001?vec3(0.,.39,1.):color/max(.001,cover);
	cover*=1.-gap;
	COLOR=reprojection(vec4(result.r*cover/1.6,result.gb,cover),normalize(main_ray),false);
}
