shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded, blend_add, fog_disabled;
uniform float night_watch;
uniform vec4 sortie[2];
uniform vec4 plume[4];
varying vec2 disc;
varying vec3 tint;
varying float hot;

void vertex(){
	vec3 at=VERTEX;
	vec4 radiance=CUSTOM0;
	float gain=.012+night_watch*.71;
	hot=step(1.5,radiance.w);
	if(hot>.5){
		vec4 jet=plume[clamp(int(radiance.w)-2,0,3)];
		at=jet.xyz;
		gain=jet.w;
	}else if(radiance.w>.5){
		for(int i=0;i<2;i++){
			vec4 a=sortie[i];
			vec2 v=(a.xz-at.xz+vec2(0.,10.))*vec2(.053,.047);
			gain+=(.23+1.16*night_watch)*a.w*exp2(-dot(v,v));
		}
	}
	vec4 p=MODELVIEW_MATRIX*vec4(at,1.);
	float dist=length(p.xyz);
	float scale=1.+min(2.55,dist*.00205)*(1.-hot);
	gain*=1.-smoothstep(650.,2450.,dist);
	p.xy+=UV*UV2.x*scale*step(.001,gain);
	disc=UV;
	tint=mix(radiance.rgb,vec3(2.44,.92,.13),step(.5,radiance.w)*(1.-hot)*smoothstep(.08+night_watch*.66,.21+night_watch*1.07,gain))*gain;
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	float d=dot(disc,disc);
	float spot=exp2(-d*122.);
	float bloom=exp2(-d*6.4)*.133+exp2(-d*24.)*.32;
	float streak=exp2(-abs(disc.y)*39.-d*5.)*.2;
	ALBEDO=tint*(spot*1.64+bloom+streak)+tint.rrr*hot*spot*.67;
	ALPHA=1.;
}
