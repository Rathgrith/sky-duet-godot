shader_type sky;
uniform vec3 sun;
uniform vec4 weather;
uniform sampler3D detail : filter_linear, repeat_enable;
uniform sampler2D moon_map : filter_linear_mipmap, repeat_disable;
#include "res://scenery/nocturne.gdshaderinc"
#include "res://scenery/ferry/borealis.gdshaderinc"

void sky(){
	vec3 v=normalize(EYEDIR);
	float h=max(0.,v.y);
	float elevation=smoothstep(.0,.102,h);
	vec3 stars=galaxy(v)*elevation;
	vec3 light=polar_air(h)+stars*1.31+borealis(v,moment,0.);
	// Parhelion-like ice halo, tinted on its inner edge.
	float r=length(v-sun);
	float edge=max(.0,r-.041);
	vec3 ice=vec3(.63,.81,1.);
	light+=ice*(.031*exp(-5.6*edge)+.086*exp(-25.*edge)+.152*exp(-183.*edge));
	vec3 halo=(r-vec3(.363,.371,.384))*50.;
	light+=vec3(.005,.009,.019)*exp(-halo*halo)*elevation;
	if(r<.050){
		vec3 side=normalize(cross(sun,vec3(0.,1.,0.)));
		vec2 p=vec2(dot(v,side),-dot(v,cross(side,sun)))/.041;
		float depth=sqrt(max(0.,1.-dot(p,p)));
		float map=textureLod(moon_map,p*.5+.5,clamp(log2(256.*pixel_angle/.041),0.,8.)).r;
		vec3 moon=mix(ice,vec3(1.),.43)*(.18+2.13*map*map)*(.64+.36*depth);
		light=mix(light,moon,smoothstep(-pixel_angle*.61,pixel_angle*.61,.041-r));
	}
	COLOR=mix(vec3(.012,.037,.086),light,smoothstep(-.063,.0,v.y));
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR=pow(max(vec3(0.),COLOR),vec3(1./2.2));
	#endif
}
