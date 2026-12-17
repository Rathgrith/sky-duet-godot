shader_type spatial;
render_mode cull_disabled, depth_draw_never, depth_test_disabled, unshaded, fog_disabled;

uniform sampler2D layer : filter_linear, repeat_disable;
uniform sampler2D distance_buffer : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun;
uniform vec2 pan_blur = vec2(0.);
uniform float dusk;
uniform int area;
uniform bool ridge;
uniform float night;
uniform vec4 weather;
uniform float storm_cover = -1.;
uniform bool eye_active=false;
uniform vec3 arc;
uniform float flash;
uniform float seconds;
uniform vec3 aperture;
uniform float falloff;
uniform vec2 horizon;
uniform vec3 far_tint;
#include "res://scenery/lunar_scatter.gdshaderinc"

// Each pair of opposing iris blades contributes a ray. Widen the tips
// slightly so the silhouette does not sparkle while the camera turns.
vec3 diffraction(vec2 p,float r){
	vec2 v=mat2(vec2(.9914,.1305),vec2(-.1305,.9914))*p;
	vec4 gap=vec4(v.yx,vec2(v.x-v.y,v.x+v.y)*.707107)/(.00128+.006*r);
	vec4 lobes=exp2(-r*vec4(14.,23.,31.,19.))/(1.+gap*gap);
	return mix(vec3(1.93,1.69,1.38),vec3(.74,.49,.25),smoothstep(.03,.25,r))
		*dot(lobes,vec4(1.,.81,.69,.72));
}

vec3 reflection(vec2 p,vec2 s,float k,float scale){
	vec2 q=(p-s*k)*scale;
	float side=clamp(.51+dot(q,s)*1.34,.06,1.);
	vec3 ring=dot(q,q)+vec3(-.12,0.,.12);
	return side*(.14+.86*smoothstep(vec3(.12),vec3(.65),ring))
		*(1.-smoothstep(vec3(.55),vec3(1.21),ring));
}

void vertex(){
	POSITION = vec4(VERTEX.xy,1.,1.);
}

uniform sampler3D lake_noise : repeat_enable, filter_linear;
#include "res://scenery/near_mist.gdshaderinc"
// Wisps at the base of the caldera drift past each other. Samples use
// world-space positions, so banking can't roll the haze over the island.
float lake_fog(vec3 ro,vec3 rd,float depth){
  if(depth<2250.||rd.y>.34)return .0;
  float opacity=0.;
  for(int i=0;i<8;i++){
    float dist=2100.+float(i)*1160.;
    if(dist>=depth)break;
    vec3 p=ro+rd*dist;
    vec3 w=vec3(p.x*.00017+seconds*.0015,p.z*.00014,p.y*.00071);
    vec3 veil=texture(lake_noise,w).rgb;
    vec3 fibres=texture(lake_noise,w*vec3(3.6,2.8,2.1)+veil.yzx*.12).rgb;
    float mist=veil.r*.43+veil.g*.31+fibres.r*.21+fibres.g*.12;
    float band=1.-smoothstep(.0,1.,abs((p.y-1310.)/670.));
    float fogMask=smoothstep(.37,.75,mist)*band;
    opacity+=fogMask*smoothstep(0.,1230.,depth-dist)*smoothstep(1800.,4800.,dist);
  }
  return 1.-exp(-.127*opacity);
}

#include "res://scenery/backscatter.gdshaderinc"
void fragment(){
	// Reduce spatial blur as subpixel coverage accumulates.
	vec2 d = .70/vec2(textureSize(layer,0));
	vec4 here = texture(layer,SCREEN_UV);
	vec2 a=vec2(.94,.46)*d*1.429;
	vec2 b=vec2(-.46,.94)*d*1.429;
	float spread=.64-.345*smoothstep(.42,.91,reuse);
	vec4 field=(1.-spread)*here+(.25*spread)*(texture(layer,SCREEN_UV+a)+texture(layer,SCREEN_UV-a)
		+texture(layer,SCREEN_UV+b)+texture(layer,SCREEN_UV-b));
	// Integrate cloud radiance and coverage over the same exposure as the terrain.
	if (dot(pan_blur,pan_blur) > .0000001) {
		vec4 shifted = vec4(0.);
		for(int i=1; i<=6; i++){
			vec2 step_uv=pan_blur*(float(i)/12.);
			shifted+=textureLod(layer,SCREEN_UV-step_uv,0.)+textureLod(layer,SCREEN_UV+step_uv,0.);
		}
		field=(field+shifted)/13.;
	}
	if(eye_active)field.g*=2.;
	field.b = max(here.b,field.b);
	float integral=field.r*1.6;
	field.r=min(1.,integral/max(.001,field.a));
	float front = 25000.*field.b*field.b;
	float z = textureLod(distance_buffer, SCREEN_UV, 0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV,z)*2.-1.;
	#else
	vec3 ndc = vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 point = INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float behind = length(point.xyz)/max(.000001,point.w);
	vec3 rd = mat3(INV_VIEW_MATRIX)*normalize(point.xyz);
	float cosine=clamp(dot(rd,sun),-1.,1.);
	float mu = max(0.,cosine);
	float forward_glow=pow(mu,14.);
	float front_cover=storm_cover>=0.?storm_cover:smoothstep(.19,.91,weather.z);
	float phase=.34+.13*mu*mu+.25*pow(mu,5.)+.092/(1.062-mu);
	float glow=phase+.19;
	vec3 direct=weather.x*vec3(1.23,.99,.783)+weather.y*vec3(1.37,.427,.213)
		+weather.z*vec3(.4,.6,.94)+weather.w*vec3(1.58,.907,.365);
	vec3 ambient=weather.x*vec3(.193,.371,.822)+weather.y*vec3(.356,.231,.562)
		+weather.z*vec3(.117,.212,.394)+weather.w*vec3(.493,.362,.581);
	vec3 haze=weather.x*vec3(.043,.141,.318)+weather.y*vec3(.114,.047,.142)
		+weather.z*vec3(.035,.067,.15)+weather.w*vec3(.207,.126,.116);
	haze+=(.47+mu*.36)*(weather.x*vec3(.219,.304,.452)+weather.y*vec3(.421,.166,.201)
		+weather.z*vec3(.093,.127,.231)+weather.w*vec3(.62,.422,.269));
	haze+=vec3(.125,.059,.027)*forward_glow;
	float fair=weather.x*(1.-front_cover)*(1.-night);
	float extinction=max(0.,front-980.)*.000026+max(0.,front-8400.)*.000041;
	float air=1.-exp(-mix(.000043*front,extinction+.171*smoothstep(3900.,11900.,front),fair));
	vec3 tint=weather.x*vec3(1.,.763,.56)+weather.y*vec3(.96,.406,.289)+weather.w*vec3(1.39,.871,.406);
	// Cool sky return is strongest in the unlit pockets of fair-weather
	// cumulus. Keep forward scattering out of the shadow term.
	float shade_weight=fair*(1.-smoothstep(.03,.41,field.r))*(1.-forward_glow);
	vec3 sky_fill=ambient*mix(vec3(1.),vec3(.74,1.,1.08),shade_weight);
	vec3 shading=field.g*sky_fill+direct*(field.r*glow+(.009+.062*forward_glow)*(1.-shade_weight));
	shading+=direct*field.g*(.043+.137*forward_glow);
	shading+=direct*fair*(.018+.074*forward_glow)*smoothstep(.125,.71,field.g);
	shading+=vec3(.002,.046,.091)*fair*field.g;
	shading+=direct*fair*.13*smoothstep(.14,.79,field.r)*(.6+.4*forward_glow);
	if(ridge){
		// Decode the sun, penumbra and skylight integrals using the valley
		// weather mix. Bias the shoulder, rather than the whole forward lobe.
		vec3 indirect=mix(direct,tint,.48)*(.64+.75*forward_glow);
		shading=ambient*vec3(1.06,1.24,1.53)*field.g+direct*(field.r*glow)+indirect*field.g*.14;
		haze*=vec3(.964,1.,1.26);
		shading+=vec3(.47,.35,.21)*pow(mu,24.)*(.27+field.g);
		haze+=vec3(.99,.60,.268)*pow(mu,32.)*exp(-abs(.065-rd.y)*4.3);
	}else if(area==6){
		vec3 rose=vec3(1.42,.742,.536);
		shading=vec3(.319,.236,.496)*field.g+rose*(field.r*(.62+glow*.78)+.053*forward_glow);
		shading+=field.g*vec3(.742,.375,.224)*pow(mu,5.);
		float low_light=exp(-abs(rd.y+.041)*6.)*pow(mu,7.);
		shading+=vec3(.42,.166,.078)*low_light*(.7+.6*field.g);
		// The low deck sits in the lit inversion between the foothills
		// and the far ridge. Use cloud altitude, not a fixed screen band.
		float height_at_cloud=CAMERA_POSITION_WORLD.y+rd.y*front;
		float deep=smoothstep(7600.,14800.,front);
		float valley=1.-smoothstep(1780.,3830.,height_at_cloud+620.*(field.g-.32));
		float light_pool=valley*deep*(.62+.38*pow(mu,4.));
		shading+=vec3(.309,.194,.148)*light_pool*(.54+field.g);
		haze=vec3(.211,.126,.237)+rose*(.37*forward_glow+.12*low_light);
		haze+=vec3(.302,.202,.143)*light_pool;
	}
	if(front_cover>.001){
		vec3 storm=vec3(.098,.218,.51)*field.g;
		storm+=vec3(.129,.298,.58)*field.r*(phase*.64+.19);
		if(flash>.001){
			// The illuminated water scatters a bluer spectrum than skylight.
			float amount=smoothstep(.2,1.1,field.g);
			storm+=vec3(.02,.17,.54)*field.g*amount;
		}
		float height=CAMERA_POSITION_WORLD.y+rd.y*front;
		float horizon_light=1.-smoothstep(0.,1900.,abs(height-3760.));
		storm+=vec3(.26,.082,.062)*pow(mu,8.)*field.r*horizon_light;
		shading=mix(shading,storm,front_cover);
		haze=mix(haze,vec3(.019,.043,.095)+vec3(.049,.058,.092)*forward_glow,front_cover);
		air=mix(air,1.-exp(-extinction),front_cover);
	}
	if(night>.5){
		vec3 moon=weather.x*vec3(.083,.16,.305)+weather.y*vec3(.265,.068,.21)
			+weather.z*vec3(.027,.081,.16)+weather.w*vec3(.197,.143,.255);
		haze=weather.x*vec3(.018,.039,.085)+weather.y*vec3(.083,.023,.078)
			+weather.z*vec3(.008,.018,.063)+weather.w*vec3(.045,.033,.092);
		haze+=vec3(.015,.023,.041)*forward_glow;
		if(eye_active){
			// Retain the lightning-enhanced storm integral during the squall.
			shading=moon*(field.g*.49+field.r*(.31+glow*.55)+pow(mu,88.)*field.r*2.25);
			if(area==3){
				shading=vec3(.042,.103,.27)*(field.g*.49+field.r*(.31+glow*.55))
					+vec3(.12,.31,.78)*pow(mu,88.)*field.r;
				shading=shading*.56+vec3(.036,.115,.355)*max(0.,field.g-.18);
				haze=vec3(.012,.038,.129)*.52;
			}
		}else{
			vec3 bounce=weather.x*vec3(.003,.008,.021)+weather.y*vec3(.009,.004,.022)
				+weather.z*vec3(.003,.005,.018)+weather.w*vec3(.008,.006,.019);
			// The two cloud integrals are premultiplied, including when
			// motion blur filters a thin silver lining against an empty ray.
			vec2 illumination=vec2(integral,4.*field.g)/max(.001,field.a);
			float lunar_phase=.32+.11*cosine*cosine+.21*pow(mu,5.)+.094/(1.073-cosine);
			vec3 overcast=vec3(.016,.031,.069)+vec3(.049,.058,.092)*forward_glow;
			haze=mix(haze,overcast*.54,front_cover);
			moon=mix(moon,vec3(.124,.26,.421)*.58,front_cover);
			bounce=mix(bounce,vec3(.005,.009,.023)*.77,front_cover);
			lunar_phase*=1.-.36*front_cover;
			shading=moon*((lunar_phase+.19)*illumination.x)+bounce*illumination.y;
			air=1.-exp(-extinction);
		}
	}
	ALBEDO = sunlit_rings(mix(shading,haze,air),rd,cosine,front,field);
	if(night>.5 && !eye_active)ALBEDO=moon_response(ALBEDO);
	if(area==5 && night<.5){
		float thin=1.-smoothstep(.03,.99,field.a);
		vec3 fair_light=vec3(.054,.116,.169)+vec3(.18,.14,.092)*thin*(1.+forward_glow);
		ALBEDO+=fair_light*(1.-smoothstep(2600.,3900.,CAMERA_POSITION_WORLD.y))*(1.-air);
	}
	// Inside dense shadow, replace the distant forward lobe with local
	// sky bounce. The penumbra recovers as the near cloud thins.
	float immersed=smoothstep(.29,.67,near_air.z)*(1.-smoothstep(45.,385.,front))*(1.-front_cover);
	if(immersed>.001){
		vec3 indirect=weather.x*vec3(.023,.045,.098)+weather.y*vec3(.056,.027,.085)
			+weather.z*vec3(.012,.027,.068)+weather.w*vec3(.061,.046,.07);
		float shelter=mix(.68,1.16,clamp((CAMERA_POSITION_WORLD.y-1200.)/2400.,0.,1.));
		vec3 overcast=indirect*mix(vec3(.74,1.,1.08),vec3(1.),front_cover)
			*(.52+1.89*near_air.y)*shelter;
		if(night>.5)overcast=vec3(.003,.008,.021)*(.52+1.89*near_air.y)*shelter;
		ALBEDO=mix(ALBEDO,overcast,immersed*(1.-.61*weather.y)*(1.-smoothstep(.012,.44,near_air.x)));
	}
	// Preserve silhouettes as the camera crosses the layer, including in a dive.
	if(area==4 && night<.5){
		float distance_fade=smoothstep(5400.,20500.,front);
		float underside=1.-smoothstep(.09,.43,field.r);
		vec3 cloud_shadow=vec3(.64,.82,1.27)*(.98-.22*distance_fade);
		ALBEDO*=mix(vec3(1.),cloud_shadow,underside*(1.-distance_fade*.82));
		ALBEDO+=vec3(.79,.43,.27)*distance_fade*.48;
	}
	if(area==5 && night<.5){
		float range_to_lake=(CAMERA_POSITION_WORLD.y-800.)*10000.;
		if(rd.y>=0. && range_to_lake>3700.)behind=min(behind,range_to_lake);
	}
	float transition = 159.+front*.154;
	float sunlight_residue=1.-field.a;
	float coverage=1.-sunlight_residue*smoothstep(.009,.034,sunlight_residue);
	float alpha = coverage*smoothstep(front-transition,front+transition,behind)*smoothstep(38.,185.,behind);
	if(ridge){
		// Original distant ranges are translucent over the background sky.
		// Recover that order from opaque depth. A sparse bank's mean depth
		// tends toward the sky plane, so wisps never erase a distant peak.
		float distant=smoothstep(10500.,13400.,behind)*(1.-smoothstep(32900.,34300.,behind));
		float trans=1.-field.a;
		float sky_depth=mix(front,48000.,trans*trans);
		float veil=1.-smoothstep(3800.,clamp(behind,3900.,15900.),sky_depth);
		float scatter=.42+.54*(1.-smoothstep(1000.,4800.,sky_depth));
		alpha*=mix(1.,veil*scatter,distant);
		// The high valley is drawn over the sky in a 15.9 km bowl.
		// Keep vapour near the viewer when actually flying into cloud.
		vec3 hit=CAMERA_POSITION_WORLD+rd*behind;
		float bowl=1.-smoothstep(8800.,15900.,length(hit.xz+vec2(0.,2850.)));
		float shelter=(1.-smoothstep(12400.,15300.,behind))*bowl;
		alpha*=1.-shelter*smoothstep(410.,2340.,front);
	}else if(area==6 && rd.y<0.){
		float height=CAMERA_POSITION_WORLD.y+rd.y*front;
		alpha*=1.-.75*(1.-smoothstep(1700.,2520.,height))*smoothstep(3400.,6900.,front);
	}
	vec2 v=SCREEN_UV-.5;
	float loss=dot(v,v)*falloff;
	vec3 flare=night>.5?vec3(.0):direct*glow*max(0.,integral-field.a)*smoothstep(120.,6300.,behind);
	if(ridge){
		flare=tint*glow*max(0.,integral-field.a)*smoothstep(4700.,13400.,behind);
		float depth=float(z>0.)*smoothstep(13500.,19200.,behind)*(1.-smoothstep(31000.,34000.,behind));
		float low=1.-smoothstep(1150.,3800.,CAMERA_POSITION_WORLD.y+rd.y*behind);
		flare+=vec3(1.26,.61,.31)*.40*depth*low*pow(mu,10.)*(.24+.76*field.a);
	}
	if(flash>.001){
		float light=flash*pow(max(0.,dot(rd,normalize(arc-CAMERA_POSITION_WORLD))),17.);
		flare+=vec3(.104,.345,.91)*light*(1.-alpha)*smoothstep(800.,3300.,behind);
	}
	if(aperture.z>.0 && front_cover<.999){
		vec2 aspect=vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,-1.);
		vec2 p=v*aspect;
		vec2 s=(aperture.xy-.5)*aspect;
		vec2 offset=p-s;
		float radius=length(offset);
		// Sample the actual sky layer at the projected disc. A passing
		// airframe or high ridge occludes the source on the opaque pass.
		vec4 disc=textureLod(layer,aperture.xy,0.);
		vec2 pixel=vec2(.0038/aspect.x,.0038);
		float z_ray=textureLod(distance_buffer,aperture.xy,0.).r;
		vec4 near_z=vec4(textureLod(distance_buffer,aperture.xy+pixel,0.).r,
			textureLod(distance_buffer,aperture.xy-pixel,0.).r,
			textureLod(distance_buffer,aperture.xy+vec2(-pixel.x,pixel.y),0.).r,
			textureLod(distance_buffer,aperture.xy+vec2(pixel.x,-pixel.y),0.).r);
		float clear=1.-.4*smoothstep(.000001,.000012,z_ray)
			-dot(vec4(.15),smoothstep(vec4(.000001),vec4(.000012),near_z));
		float transmission=(1.-disc.a)*clear;
		// A nearly opaque bank can retain a tiny integration residual.
		// The original resolve masks the solar core in those last samples.
		transmission*=smoothstep(.009,.034,transmission);
		if(area==5 && night<.5)transmission=sqrt(max(.0,transmission));
		// The web post pass samples a bright, pre-tonemapped solar disc.
		// A small clear fraction can still light the inside of a thin cloud.
		if(area==0 && night<.5){
			float partial=smoothstep(.002,.065,transmission);
			transmission=mix(transmission,sqrt(max(.0,transmission)),.76*partial);
		}
		// Thin clouds can leave a bright rim around the disc. Preserve
		// that glint but keep the depth samples separate, so the terrain
		// and a passing airframe interrupt the rays completely.
		float direct_view=smoothstep(.036,.38,transmission)*clear;
		float beam=aperture.z*(1.-front_cover)*(1.-front_cover)*(.61-.19*weather.z);
		vec3 shine=vec3(.37,.152,.075)*exp(-radius*3.62)*smoothstep(.0,.45,transmission);
		if(direct_view>.0){
			if(radius<.42){
				vec3 spokes=diffraction(offset,radius)*direct_view*(1.-smoothstep(.27,.42,radius));
				// Compensate for highlight rolloff on the sky. Keep a finite
				// source size as auto-resolution changes the buffer scale.
				shine+=spokes*(area==4?7.8:3.8);
			}
			vec3 ghosts=vec3(.24,.155,.073)*reflection(p,s,.61,49.);
			ghosts+=vec3(.052,.119,.137)*reflection(p,s,-.56,18.);
			ghosts+=vec3(.059,.041,.071)*reflection(p,s,-1.17,6.36);
			shine+=ghosts*direct_view*smoothstep(.003,.051,dot(s,s));
		}
		if(area==5 && night<.5)beam*=1.42;
		if(area==4 && night<.5){
			beam*=1.29;
			shine+=vec3(.27,.13,.009)*exp(-radius*2.37)*direct_view;
		}
		flare+=shine*beam;
	}
	// Reuse the sky resolve pass. The lens affects opaque scenery as well
	// as transparent cloud, with no additional scene colour grab.
	vec3 light=ALBEDO*alpha;
	if(rd.y<0. && behind>(night>.5 ? 6200. : .58*horizon.y)){
		// At the far plane the water mesh gives way to the sky. Reconstruct
		// the water distance on the empty side and feather both sides into
		// the same haze before the cloud layer covers them.
		float height=max(.0,CAMERA_POSITION_WORLD.y-horizon.x);
		float range=z>0. ? behind : height/max(.000001,-rd.y);
		float clip=range*(-normalize(point.xyz).z)/horizon.y;
		float wash=smoothstep(.58,.99,clip)*(1.-smoothstep(1.,2.15,clip));
		vec3 distant=far_tint*1.08+vec3(.016,.016,.012)*fair;
		if(night>.5){
			// Source surface() uses the same wavelength-dependent haze as
			// the clear horizon. Do not tint a nearer peak, aircraft or ship.
			float edge=clamp(height/1700.,.009,1.);
			float water_range=height/max(.000001,-rd.y);
			float ocean=smoothstep(.96,1.,range/max(1.,water_range));
			float sea=1.-exp(-.000062*range);
			wash=smoothstep(6200.,15900.,range)*sea*ocean*smoothstep(.005*edge,.09*edge,-rd.y);
			distant=moon_response(sea_haze(weather.y));
		}
		wash*=1.-alpha;
		light+=wash*distant;
		alpha+=wash;
	}
	if(area==5 && behind>2250. && rd.y<.34){
		float vapour=lake_fog(CAMERA_POSITION_WORLD,rd,behind)*(1.-alpha);
		vec3 fog=night>.5?vec3(.053,.123,.195):vec3(.55,.60,.68)+vec3(.55,.34,.17)*pow(mu,5.);
		light+=fog*vapour;
		alpha+=vapour;
	}
	vec4 vapour=near_mist(CAMERA_POSITION_WORLD,rd,-point.z/max(.000001,point.w),dot(v,v));
	light=mix(light,vapour.rgb,vapour.a);
	alpha+=vapour.a*(1.-alpha);
	float opacity=max(.0001,alpha+(1.-alpha)*loss);
	if(aperture.z>0.)opacity=max(opacity,min(.29,.096*length(flare)));
	ALBEDO=(light+flare)*(1.-loss)/opacity;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility accepts display-referred colour. The cloud field is
	// packed light and depth data, so encode only the final composition.
	if(night<.5){
		vec3 raw=max(ALBEDO,vec3(0.));
		ALBEDO=mix(raw*12.92,1.055*pow(raw,vec3(1./2.4))-.055,step(vec3(.0031308),raw));
	}
	#endif
	ALPHA=opacity;
}
