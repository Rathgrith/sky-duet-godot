shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://hangar/sky_return.gdshaderinc"
#include "res://hangar/insignia.gdshaderinc"
#include "res://air/plumes_spill.gdshaderinc"
#include "res://hangar/flight_enamel.gdshaderinc"
uniform sampler2D tangent_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_gain=0.;
uniform bool coated;
// Sky Duet's two original illustrations, packed into one sheet per pairing.
// The upper rectangle projects down, the lower strip projects onto the fins.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D access : filter_linear_mipmap, repeat_disable;
uniform vec3 pivot;
uniform vec3 finish_tint;
uniform vec2 finish_surface;
uniform vec2 panel;
uniform bool hinge;
uniform sampler2D stain_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int wound_count=0;
uniform vec4 wound_pos[5];
uniform vec4 wound_info[5];
varying vec3 lacquer;
varying vec4 skin;

void vertex(){
	vec3 p = VERTEX+pivot;
	float edge = max(0.,abs(p.x)-1.2);
	skin.xy = vec2(p.x+.64*p.y,p.z-edge*panel.x)/5.25+vec2(.369,.145);
	skin.zw = p.xz/24.+.5;
	if(hinge){
		// Register moving outer panels only once, in the open-wing pose.
		float x=abs(p.x)-2.2;
		float z=p.z-1.69;
		p.x=sign(p.x)*(x*cos(.39)+z*sin(.39)+2.2);
		p.z=z*cos(.39)-x*sin(.39)+1.69;
	}
	lacquer=p;
}

void fragment(){
	vec3 p=lacquer;
	vec3 area=cross(dFdx(p),dFdy(p));
	vec3 n=abs(area)/max(.00000001,length(area));
	vec2 plan=vec2(p.x/18.+.5,(p.z/22.+.5)*(1520./2048.));
	vec2 side=vec2(p.z/22.+.5,(1520.+(4.5-p.y)*88.)/2048.);
	vec4 top=coated?texture(sheet,plan):vec4(0.);
	vec4 flank=coated?texture(sheet,side):vec4(0.);
	float tail=smoothstep(1.45,3.3,p.z)*smoothstep(.31,.66,p.y)*smoothstep(.22,.62,n.x);
	float vertical=smoothstep(.27,.84,n.x)*(1.-smoothstep(.19,.51,n.y));
	vec4 coat=mix(top,flank,mix(vertical,1.,tail));
	if(rival_paint>=0){
		coat=vec4(insignia(p,tail),.977);
	}
	// Retain the original aircraft's vents, surface breaks and highlights.
	vec3 base=texture(paint,UV).rgb*finish_tint;
	vec3 broad=texture(paint,UV,1.92).rgb*finish_tint;
	float closeup=1.-smoothstep(28.,86.,length(VERTEX));
	float crease=clamp(dot(base-broad,vec3(.27,.56,.17)),-.08,.08);
	float ridge=(texture(relief,vec2(skin.x,1.-skin.y)).r-.5)*panel.y;
	float shade=texture(access,skin.zw).r;
	float lum=dot(base,vec3(.25,.62,.13));
	float enamel=clamp(.65+.56*sqrt(lum)+crease*.84,.3,1.17);
	float foil=smoothstep(.28,.68,coat.r)*smoothstep(.15,.42,coat.g)*(1.-smoothstep(.16,.32,coat.b));
	float amount=coat.a*mix(smoothstep(.001,.023,lum),1.,tail);
	vec3 color=mix(base,coat.rgb*enamel,amount);
	float metal_finish=mix(finish_surface.x,.137+.39*foil,amount);
	float rough_finish=mix(finish_surface.y,.43-.132*foil+.2*shade,.86*amount);
	// Airwear shares the rest-pose coordinates of the paint. It never
	// crosses the thickness of the wing into the canopy or vertical fin.
	float dent=0.;
	vec3 hot_edge=vec3(0.);
	for(int i=0;i<5;i++){
		if(i>=wound_count)break;
		vec4 cut=wound_pos[i], look=wound_info[i];
		vec3 delta=(p-cut.xyz)*cut.w;
		vec2 d=vec2(dot(delta.xz,look.wz),dot(delta.xz,vec2(-look.z,look.w)));
		d.x*=cut.x<0.?-1.:1.;
		vec4 stain=texture(stain_map,(d+vec2(1.4,1.29))/vec2(2.8,4.));
		float grade=look.x*(1.-smoothstep(.19,.57,abs(delta.y)));
		float soot=stain.r*grade, chip=stain.g*grade;
		float cavity=max(0.,.5-stain.b)*2.;
		vec3 charcoal=mix(vec3(.053,.033,.026),vec3(.006,.007,.011),cavity);
		color=mix(mix(color,charcoal,soot),vec3(.52,.47,.421),chip);
		rough_finish=mix(mix(rough_finish,.89,soot),.307,chip);
		metal_finish=mix(mix(metal_finish,.08,soot),.81,chip);
		hot_edge+=grade*look.y*stain.a*vec3(2.84,.319,.022);
		dent+=grade*(stain.b-.5)*.93;
	}
	color*=(1.-.53*shade)*(1.+closeup*(crease*1.93+ridge*1.12));
	ALBEDO=max(color,vec3(0.));
	METALLIC=metal_finish;
	ROUGHNESS=clamp(rough_finish+closeup*(.47*crease-.69*ridge),.24,.96);
	EMISSION=ALBEDO*.042;
	float relief_height=.27*(crease+ridge)+dent;
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 slope=dFdx(relief_height)*dx/max(.000001,length(dx))+dFdy(relief_height)*dy/max(.000001,length(dy));
	vec3 base_normal=NORMAL;
	vec3 change=max(abs(dFdx(NORMAL)),abs(dFdy(NORMAL)));
	float variance=max(max(change.x,change.y),change.z);
	if(normal_gain>.001){
		vec2 nr=(texture(tangent_map,UV).rg*2.-1.)*normal_gain;
		// The source GLBs have no tangent attributes. Derive the same
		// cotangent frame directly from their mirrored skin coordinates.
		vec2 ux=dFdx(UV);
		vec2 uy=dFdy(UV);
		vec3 du=cross(dy,NORMAL);
		vec3 dv=cross(NORMAL,dx);
		vec3 tx=du*ux.x+dv*uy.x;
		vec3 ty=du*ux.y+dv*uy.y;
		float inv=inversesqrt(max(.0000000000000001,max(dot(tx,tx),dot(ty,ty))));
		base_normal=normalize(inv*(tx*nr.x+ty*nr.y)+base_normal*sqrt(max(.001,1.-dot(nr,nr))));
	}
	NORMAL=normalize(base_normal-slope*closeup);

	// A perturbed normal can point through the thin edge of a panel,
	// invalidating the reflection. Use the surface plane at grazing angles.
	vec3 face=cross(dx,dy);
	if(dot(NORMAL,VIEW)<.018){
		face*=inversesqrt(max(.000000000000001,dot(face,face)));
		if(dot(face,VIEW)<0.)face=-face;
		NORMAL=normalize(mix(NORMAL,face,1.-smoothstep(-.1,.018,dot(NORMAL,VIEW))));
	}

	vec3 spill=jet_spill(lacquer,VERTEX,NORMAL,VIEW,ALBEDO,ROUGHNESS,VIEW_MATRIX);
	if(air_light.w>.5){
		ROUGHNESS=min(1.,ROUGHNESS+variance);
		vec3 world_normal=mat3(INV_VIEW_MATRIX)*NORMAL;
		vec3 eye=mat3(INV_VIEW_MATRIX)*VIEW;
		float proximity=1.-smoothstep(54.,164.,length(VERTEX));
		EMISSION=enamel_lighting(ALBEDO,world_normal,eye,ROUGHNESS,METALLIC,proximity,normalize(MODEL_MATRIX[1].xyz));
		// Suppress the renderer's shared probe and sun on the exterior.
		// Hangars still use the regular spatial material and local lights.
		ALBEDO=vec3(0.);
		METALLIC=0.;
		ROUGHNESS=1.;
		SPECULAR=0.;
		RADIANCE=vec4(0.,0.,0.,1.);
	}
	EMISSION+=hot_edge+spill;
}
