// Short-lived light transport. Read this frame's unlit cloud integral, but
// never write a flash into the reprojected density and sunlight history.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform sampler2D layer: repeat_disable, filter_linear;
uniform sampler2D distance_buffer: hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene: hint_screen_texture, repeat_disable, filter_linear;
uniform int source_count;
uniform vec4 spheres[3];
uniform vec3 radiance[3];
uniform float moonlight;

uniform sampler3D volume: filter_linear, repeat_enable;
uniform sampler3D detail: filter_linear, repeat_enable;
uniform sampler3D front: filter_linear, repeat_enable;
uniform vec2 center;
uniform vec2 deck;
uniform vec4 weather;
uniform float wind;
uniform float lift;
uniform float sortie;
uniform float storm_cover = -1.;
uniform float spin;
uniform bool eye_active;
uniform bool ridge;
uniform int area;
#include "res://scenery/cloud_lane.gdshaderinc"
#include "res://scenery/cloud_field.gdshaderinc"

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

float atten(float q){
	float edge=max(0.,1.-q);
	return edge*edge/(1.+6.*q);
}

// Integrate only the part of the view ray that crosses the light volume.
// Keep the camera's measured opacity as a hard upper bound at cloud edges.
float bounce(vec3 eye,vec3 rd,float lo,float hi,float along,float q,float inv_r2,float alpha,float depth,float band){
	float cover=storm_cover>=0.?float(eye_active):smoothstep(.29,.92,weather.z);
	float theta=eye_active?spin:.0046*wind;
	vec2 turn=vec2(cos(theta),sin(theta));
	float cutoff=.226-.018*weather.z+.011*weather.w;
	vec3 origin=eye+vec3(wind*9.,-lift,wind*2.);
	float step_size=(hi-lo)/6.;
	float remaining=1.-alpha*smoothstep(depth-band,depth+band,lo);
	float budget=alpha+remaining-1.;
	float light=0.;
	for(int k=0;k<6;k++){
		float t=lo+(float(k)+.5)*step_size;
		vec3 p=origin+rd*t;
		if(p.y<740. || p.y>6390.)continue;
		vec4 field=field_at(p,turn,cover);
		if(field.r<.074)continue;
		vec3 local_field=p;
		if((area==6 && lift<.1) || area==7)local_field.xz+=deck;
		if(eye_active)local_field.xz-=center+wind*vec2(9.,2.);
		vec3 uvw=local_field/1440.+vec3(-.03,wind*.001,0.);
		vec4 lobes=textureLod(detail,uvw,0.);
		float curl=dot(textureLod(detail,local_field.zxy/363.+(lobes.arg-.5)*.096+wind*.001,0.)-.49,vec4(.044,.127,.050,.062));
		float erosion=(billow(lobes)+curl*(1.-smoothstep(3200.,9900.,t)))*(1.-.75*smoothstep(2800.,16600.,t));
		float density=field.r-cutoff;
		density+=min(erosion,.045+.80*max(.0,density+.045));
		if(sortie>.5)density-=.71*cover*(1.-smoothstep(1430.,3300.,t));
		if(ridge)density-=.86*(1.-smoothstep(2340.,3410.,p.y))*(1.-smoothstep(2750.,7120.,t));
		float mass=min(budget,remaining*(1.-exp(-.019*step_size*smoothstep(0.,.405,density))));
		float edge=1.-smoothstep(.08,.44,density);
		light+=mass*atten(q+(t-along)*(t-along)*inv_r2)*(.39+.43*edge+.26*field.b);
		remaining-=mass;
		budget-=mass;
		if(budget<.005)break;
	}
	return light;
}

void fragment(){
	float z=textureLod(distance_buffer,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
	vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 point=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float behind=length(point.xyz)/max(.000001,point.w);
	vec3 rd=mat3(INV_VIEW_MATRIX)*normalize(point.xyz);
	vec4 field=textureLod(layer,SCREEN_UV,0.);
	float depth=25000.*field.b*field.b;
	float band=159.+depth*.154;
	float alpha=field.a*smoothstep(depth-band,depth+band,behind)*smoothstep(38.,185.,behind);
	vec3 spill=vec3(0.);
	for(int i=0;i<3;i++){
		if(i>=source_count)break;
		vec3 v=spheres[i].xyz-CAMERA_POSITION_WORLD;
		float inv_r2=spheres[i].w;
		float along=dot(v,rd);
		vec3 perp=v-rd*along;
		float q=dot(perp,perp)*inv_r2;
		if(q>=1.)continue;
		float r=inversesqrt(inv_r2);
		float reach=r*sqrt(1.-q);
		float lo=max(0.,along-reach), hi=min(behind,along+reach);
		if(hi<=lo)continue;
		float lobe=max(0.,1.-2.25*q);
		float scatter=lobe*lobe/(1.+33.*q);
		float delta=behind-along;
		float veil=alpha*smoothstep(depth-band,depth+band,along);
		scatter*=smoothstep(.14,.92,along/r)*smoothstep(-.23,.19,delta/r);
		spill+=radiance[i]*scatter*(1.-veil)*mix(.294,.155,moonlight);
		if(z>0. && abs(delta)<reach){
			vec3 color=textureLod(scene,SCREEN_UV,0.).rgb;
			vec3 response=mix(vec3(.061)+.68*min(vec3(.82),color),vec3(.13)+.69*min(vec3(.8),color),smoothstep(38.,185.,behind));
			spill+=radiance[i]*atten(q+delta*delta*inv_r2)*response*(1.-alpha);
		}
		if(alpha>.006 && depth+band>lo && depth-band<hi)
			spill+=radiance[i]*bounce(CAMERA_POSITION_WORLD,rd,lo,hi,along,q,inv_r2,alpha,depth,band);
	}
	ALBEDO=spill;
	ALPHA=1.;
}
