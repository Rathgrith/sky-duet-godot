shader_type sky;
uniform vec4 weather;
uniform sampler3D detail : filter_linear, repeat_enable;
uniform sampler2D moon_map : filter_linear_mipmap, repeat_disable;
#include "res://scenery/caldera/aerosol.gdshaderinc"
#include "res://scenery/nocturne.gdshaderinc"

// Filaments anchored in a solar tangent frame, independent of camera
// banking and world position. Radial noise has no longitude seam.
vec3 corona(vec2 p,float r,float edge,float t){
	vec2 axis=p/max(.0001,r);
	float time=moment*.027;
	vec3 warp=textureLod(detail,vec3(axis*.158,time*.21),0.).rgb-.5;
	vec2 twisted=axis+vec2(-axis.y,axis.x)*(.33*edge+.023*warp.r);
	float large=textureLod(detail,vec3(twisted*.49,time*.29),0.).r;
	float filament=textureLod(detail,vec3(twisted*1.52+warp.xy*.043,.33+time*.16),0.).g;
	float plume=textureLod(detail,vec3(twisted*2.46+edge*.37,time*.42),0.).r;
	float rim=textureLod(detail,vec3(p*6.72,.73-time*.38),0.).g;
	// Arches of plasma rise above the inner annulus and curl back in.
	float loops=.0;
	for(int j=0;j<4;j++){
		float id=float(j);
		float theta=.42+id*1.77+.094*sin(id*1.63+time*.19);
		vec2 n=vec2(cos(theta),sin(theta));
		float dist=length(p-n*(.079+.004*rim));
		float strand=dist-(.019+.005*sin(2.11*id+time*.47)+.003*plume);
		loops+=exp(-abs(strand)*772.)+.27*exp(-abs(strand-.003)*901.);
	}
	float beam=.34+.91*large*large+.48*filament;
	float reach=.016+.025*large+.016*plume;
	float lash=.23+.98*plume+.51*rim+1.84*warp.g+2.4*smoothstep(.58,.84,filament);
	float prominence=exp(-edge*144./max(.31,lash));
	float tip=exp(-edge*257./max(.31,lash));
	vec3 glow=vec3(1.68,.183,.017)*prominence*1.53+vec3(3.31,1.07,.129)*tip;
	glow+=vec3(.68,.082,.011)*exp(-edge/reach)*beam*beam;
	glow+=vec3(.59,.103,.041)*exp(-edge*10.)*(.29+.74*filament+.46*large);
	glow+=vec3(.25,.046,.012)*exp(-edge*4.)*pow(max(0.,filament),2.);
	return glow*(.17+1.02*t*t)+vec3(1.79,.199,.017)*loops*smoothstep(.0,.009,edge)*t;
}
void sky(){
	vec3 v=normalize(EYEDIR);
	float mu=dot(v,sun);
	float t=smoothstep(.0,1.,eclipse);
	vec3 light=atmos(v);
	if(v.y>.025){
		float high=smoothstep(.025,.315,v.y);
		if(t>.12)light+=galaxy(v)*high*(.51*t*t);
		// Two thin wind-sheared veils above the rotating volume. Limit
		// the radius of the horizon footprint for a smooth grazing view.
		vec2 uv=v.xz/(.074+v.y)*.052+moment*vec2(.00043,-.00014);
		vec3 veil=textureLod(detail,vec3(uv,.214),0.).rgb;
		vec2 bend=vec2(uv.x+uv.y*.32,uv.y+.09*veil.x);
		float fiber=textureLod(detail,vec3(bend*vec2(1.31,5.47),.274),0.).g;
		float jet=smoothstep(.65,.97,veil.r*.51+fiber*.29+veil.b*.34);
		light+=mix(vec3(.236,.111,.081),vec3(.034,.019,.044),t)*jet*high;
	}
	if(mu>.64){
		vec3 x=normalize(cross(sun,vec3(.0,1.,.0)));
		vec2 p=vec2(dot(v,x),dot(v,cross(x,sun)));
		float r=length(p);
		float aa=clamp(pixel_angle*.75,.00031,.0034);
		float radius=.087;
		float edge=max(.0,r-radius);
		vec2 offset=normalize(vec2(-1.,.239))*(.197*(1.-eclipse));
		float occult=length(p-offset);
		float lunar=1.-smoothstep(.0807-aa,.0807+aa,occult);
		float disk=1.-smoothstep(radius-aa,radius+aa,r);
		vec3 ash=textureLod(detail,vec3(p*11.1,moment*.011),0.).rgb;
		float flame=textureLod(detail,vec3(p*35.+ash.xy*.31,moment*.036),0.).r;
		vec3 emit=mix(vec3(9.,2.35,.39),vec3(7.4,1.34,.059),t);
		emit*=.87+.56*flame+.34*ash.r;
		vec3 glow=corona(p,r,edge,t);
		light+=(glow+vec3(.62,.324,.067)*(1.-t)*exp(-edge*18.3))*smoothstep(.64,.84,mu)*smoothstep(-.035,.059,v.y);
		light=mix(light,emit,disk);
		// A single lunar silhouette crosses disk and corona together.
		// The foreground air dims as the last crescent disappears.
		vec3 umbra=mix(atmos(v)*.37,vec3(.0031,.0017,.0041),t);
		umbra+=vec3(.039,.006,.001)*exp(-max(.0,.081-occult)*224.);
		light=mix(light,umbra,lunar*smoothstep(.0,.147,eclipse));
	}
	COLOR=display_color(light);
}
