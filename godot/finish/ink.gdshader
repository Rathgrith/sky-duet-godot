shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

// Only the near silhouette and surfaces it overlaps receive light. A small
// projected quad keeps the depth pass local to the pilot in the flight view.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float moon;
uniform float strength;
uniform float sunlight=1.;
uniform vec3 seal_ray;
uniform vec3 seal_light;
uniform sampler2D surface: hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 companion;
varying vec3 center;
varying vec3 peer;

void vertex(){
	center=MODELVIEW_MATRIX[3].xyz;
	peer=(VIEW_MATRIX*companion).xyz;
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*1.62,0.),1.);
}

float eye_depth(float z,mat4 inv){
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.-1.;
#endif
	return 1./max(.000001,inv[2].w*z+inv[3].w);
}

void fragment(){
	mat4 proj=INV_PROJECTION_MATRIX;
	float z=eye_depth(textureLod(depth_tex,SCREEN_UV,0.).r,proj);
	vec2 ray=(SCREEN_UV*2.-1.)*vec2(proj[0].x,-abs(proj[1].y));
	vec3 p=vec3(ray,-1.)*z-center;
	vec3 other=p+center-peer;
	if(companion.w>.5 && dot(other,other)<dot(p,p))discard;
	float fade=(1.-smoothstep(1.22,1.85,dot(p,p)))*(1.-smoothstep(11.,30.,-center.z))*strength;
	if(fade<.001)discard;
	vec2 px=1./vec2(textureSize(depth_tex,0));
	float pitch=z*2.*abs(proj[1].y)*px.y;
	float footprint=max(1.,.00145/px.y);
	float reach=clamp(.022/pitch,2.3,14.);
	float shade=0.;
	float ink=0.;
	vec2 facing=vec2(0.);
	vec2 axis=vec2(1.,0.);
	for(int i=0;i<4;i++){
		vec2 offset=axis*px;
		vec2 step_uv=offset*footprint;
		vec2 gap=vec2(eye_depth(textureLod(depth_tex,SCREEN_UV+step_uv,0.).r,proj),
			eye_depth(textureLod(depth_tex,SCREEN_UV-step_uv,0.).r,proj))-z;
		vec2 jump=smoothstep(vec2(.027+2.*pitch),vec2(.112+3.*pitch),gap);
		ink+=jump.x+jump.y;
		facing+=axis*(jump.x-jump.y);
		// Compare opposite slopes to reject flat but tilted fabric.
		for(int k=0;k<2;k++){
			vec2 d=offset*reach*(k==0?.52:1.58);
			vec2 diff=z-vec2(eye_depth(textureLod(depth_tex,SCREEN_UV+d,0.).r,proj),
				eye_depth(textureLod(depth_tex,SCREEN_UV-d,0.).r,proj));
			diff=clamp(diff,-.065,.65);
			float bend=smoothstep(.004,.059,diff.x+diff.y);
			shade+=bend*dot(smoothstep(vec2(.008),vec2(.054),diff),1.-smoothstep(vec2(.17),vec2(.49),diff));
		}
		axis=mat2(vec2(.707107,.707107),vec2(-.707107,.707107))*axis;
	}
	vec2 edge=facing/max(1.,ink);
	edge.y=-edge.y;
	vec2 key=(mat3(VIEW_MATRIX)*vec3(.381,.247,-.892)).xy;
	vec2 down=(mat3(VIEW_MATRIX)*vec3(0.,-1.,0.)).xy;
	float glint=smoothstep(.06,.55,dot(key,edge));
	float trim=smoothstep(.2,4.1,ink);
	vec3 dusk=mix(vec3(.51,.41,.33),vec3(.31,.19,.09),moon);
	vec3 occlusion=dusk*min(1.,shade*.147)+vec3(.30,.27,.20)*trim*(1.-.88*glint);
	vec3 base=textureLod(surface,SCREEN_UV,0.).rgb;
	if(OUTPUT_IS_SRGB)base=mix(base/12.92,pow((base+.055)/1.055,vec3(2.4)),step(vec3(.04045),base));
	vec3 reflected=base*(1.-fade*occlusion);
	float deep=1.-smoothstep(.04,.32,max(reflected.r,max(reflected.g,reflected.b)));
	vec3 rim=mix(vec3(1.48,1.05,.61),vec3(.25,.54,1.),moon)*glint*(.102+.35*sunlight);
	vec3 sky=vec3(.083,.154,.28)*deep*moon*(.19+.81*smoothstep(-.1,.66,dot(edge,down)));
	vec3 dir=mat3(VIEW_MATRIX)*seal_ray;
	float wrap=max(0.,-dir.z)*.42;
	float side=clamp(dot(edge,dir.xy)+wrap,0.,1.);
	vec3 lit=(rim+sky+seal_light*(side*side+.36*side))*trim;
	// An alpha mix cannot multiply individual channels. Use the largest
	// attenuation for the blend, then restore the other two channels.
	float amount=max(occlusion.r,.06*trim);
	ALPHA=amount*fade;
	ALBEDO=(lit+base*(vec3(amount)-occlusion))/max(.0001,amount);
	if(OUTPUT_IS_SRGB){
		// The compatibility path blends in display space, so resolve
		// the linear change first and encode just the affected pixels.
		vec3 out_rgb=max(vec3(0.),reflected+lit*fade);
		ALBEDO=mix(out_rgb*12.92,1.055*pow(out_rgb,vec3(1./2.4))-.055,step(vec3(.0031308),out_rgb));
		ALPHA=1.;
	}
}
