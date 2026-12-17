shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler3D cloud_field : filter_linear, repeat_enable;
uniform sampler3D noise_map : filter_linear, repeat_enable;
uniform vec3 offset;
uniform vec3 mist_light;
uniform vec2 vortex;
uniform float moment;
uniform float moonlight;
uniform float motion;
uniform bool cyclone;
uniform bool ridge;
varying vec2 disk;
varying vec3 coord;
varying vec3 lighting;
varying vec4 gas;

vec3 air(vec3 world){
	vec3 p=world+offset;
	vec2 loc=cyclone?mat2(vortex,vec2(-vortex.y,vortex.x))*p.xz:p.xz+moment*vec2(9.,2.);
	vec3 bank=textureLod(cloud_field,vec3(loc/26000.+.5,(p.y-720.)/5700.),0.).rgb;
	float slab=step(720.,p.y)*(1.-step(6420.,p.y));
	if(ridge)slab*=smoothstep(2340.,3410.,world.y);
	return mix(vec3(0.,1.,1.),bank,slab);
}
void vertex(){
	// The first basis vector carries travel per fixed sampling interval.
	// Project before widening, keeping the smoke coherent through a turn.
	vec3 world=MODEL_MATRIX[3].xyz;
	vec3 p=(VIEW_MATRIX*vec4(world,1.)).xyz;
	vec3 v=mat3(VIEW_MATRIX)*vec3(MODEL_MATRIX[0].yz,MODEL_MATRIX[1].z);
	float radius=MODEL_MATRIX[1].y;
	float distance_to_eye=length(p);
	vec2 tangent=v.xy+v.z*p.xy/max(.1,max(distance_to_eye*.37,-p.z));
	float length_px=length(tangent);
	vec2 axis=length_px>.001?tangent/length_px:vec2(1.,0.);
	float pixel=2.*abs(p.z)/(VIEWPORT_SIZE.y*PROJECTION_MATRIX[1][1]);
	float width=max(radius,pixel*2.38);
	float span=length(vec2(width,1.47*length_px));
	vec2 screen=mat2(axis,vec2(-axis.y,axis.x))*(VERTEX.xy*vec2(span,width));
	vec3 bank=air(world);
	float mist=bank.r+.91*air(mix(CAMERA_POSITION_WORLD,world,.52)).r;
	float transmission=exp2(-distance_to_eye*(.00017+.011*mist));
	float overlap=min(1.,1.51*length_px/span+.045);
	float coverage=clamp(radius/width*1.32,.39,1.);
	gas=vec4(INSTANCE_CUSTOM.xy,INSTANCE_CUSTOM.z*transmission*overlap*coverage,radius);
	disk=VERTEX.xy;
	coord=(world+mat3(INV_VIEW_MATRIX)*vec3(screen,0.))*.011+INSTANCE_CUSTOM.w;
	lighting=vec3(bank.gb,coverage);
	p.xy+=screen;
	POSITION=PROJECTION_MATRIX*vec4(p,1.);
}
void fragment(){
	float rr=dot(disk,disk);
	if(rr>=1.||gas.z<.002)discard;
	float age=gas.x,damage=gas.y;
	float bulge=sqrt(1.-rr);
	vec3 eye=INV_VIEW_MATRIX[2].xyz;
	vec3 p=coord+eye*(gas.w*.011*bulge);
	vec3 billow=texture(noise_map,p+vec3(.037,-.132,.064)*age*motion).rgb;
	vec3 grain=texture(noise_map,p*3.35+billow*.19-vec3(0.,age*.11*motion,0.)).rgb;
	float n=(billow.r-.5)*.91+(billow.g-.53)*.76+(grain.r-.5)*.51;
	float detail=lighting.z*(.51+.49*smoothstep(.04,.58,age));
	float column=exp(-3.48*rr)*(1.-smoothstep(.69,1.,rr));
	float density=max(.0,1.+n*detail*1.93);
	float alpha=1.-exp(-gas.z*column*density);
	float light=clamp(.52+n*.76+grain.g*.21+.28*dot(eye,vec3(.381,.247,-.892)),.04,1.);
	float edge=smoothstep(.23,.91,1.-bulge+n*.4);
	vec3 ash=mix(vec3(.035,.039,.049),vec3(.014,.014,.021),damage);
	vec3 rim=mist_light*(.038+.23*edge+.075*age)*(.29+.41*lighting.x+.3*lighting.y);
	vec3 color=ash+rim*light+moonlight*vec3(.055,.09,.155)*(.36+edge+.55*light);
	float heat=(1.-smoothstep(.03,.14+.16*damage,age))*damage;
	ALBEDO=color+vec3(1.74,.28,.043)*heat*(.31+grain.b)*column;
	ALPHA=alpha;
}
