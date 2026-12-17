// Low-resolution optical integration. R/G store shafts and skylight,
// B stores square-root distance, A stores total extinction.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform sampler3D volume : filter_linear, repeat_enable;
uniform sampler3D detail : filter_linear, repeat_enable;
uniform sampler3D front : filter_linear, repeat_enable;
uniform vec2 center;
uniform vec2 deck;
uniform float sortie;
uniform vec4 weather;
uniform vec3 eye;
uniform vec3 ray_right;
uniform vec3 ray_up;
uniform vec3 ray_forward;
uniform vec3 sun;
uniform float wind;
uniform float lift;
uniform int area;
uniform bool ridge;
uniform float night;
uniform float storm_cover = -1.;
uniform bool eye_active=false;
uniform float spin=0.;
uniform vec4 arc;
#include "res://scenery/cloud_lane.gdshaderinc"

#include "res://scenery/cloud_history.gdshaderinc"

#include "res://scenery/cloud_field.gdshaderinc"

void fragment(){
	vec3 middle=ray_forward+ray_right*(UV.x*2.-1.)+ray_up*(1.-UV.y*2.);
	vec2 jitter=(fract(strata*vec2(49.,37.)/64.)-.4921875)*1.42*SCREEN_PIXEL_SIZE;
	vec3 rd=normalize(middle+float(feedback>0.)*(ray_right*jitter.x-ray_up*jitter.y));
	vec3 origin = eye + vec3(wind*9.,-lift,wind*2.);
	float dy = (rd.y >= 0. ? 1. : -1.)*max(.0001,abs(rd.y));
	float start = (740.-origin.y)/dy, stop = (6390.-origin.y)/dy;
	float t = max(mix(55.,.1,quality), min(start,stop));
	bool sunset=area==4 && night<.5;
	bool far_deck=sunset || ridge || area==5 || area==7;
	float end = min(far_deck?35000.:mix(24300.,35000.,quality),max(stop,start));
	float tile=fract(dot(floor(FRAGCOORD.xy*.125),vec2(.754877666,.569840296)));
	float rnd=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715)))+tile+strata*(39./64.));
	vec3 light = vec3(0.);
	float flash=arc.w>.001 ? arc.w*pow(max(0.,dot(rd,normalize(arc.xyz-eye))),17.) : 0.;
	float trans = 1.;
	float cover=storm_cover>=0.?storm_cover:smoothstep(.29,.92,weather.z);
	// The storm's density tile changes at the cut. Its colour can
	// continue to fade through the handoff without moving the walls.
	float theta=eye_active?spin:.0046*wind;
	vec2 turn=vec2(cos(theta),sin(theta));
	if(storm_cover>=0.)cover=eye_active?1.:0.;
	float cutoff=.226-.018*weather.z+.011*weather.w;
	float cosine=clamp(dot(rd,sun),-1.,1.);
	float mu=max(0.,cosine);
	float forward_glow=pow(mu,14.);
	// The night radiance is carried by two independent integrals. Keep the
	// existing depth and opacity slots for lightning, glints and occlusion.
	bool lunar=night>.5 && !eye_active;
	float moon_phase=.51+.11*cosine*cosine+.21*pow(mu,5.)+.094/(1.073-cosine);
	float rim_weight=(forward_glow+.18)/moon_phase;
	float scattered=.046*(.64+.75*forward_glow);
	float open_air=0.;
	float fair=(ridge ? .56 : weather.x)*(1.-cover)*(1.-night);
	float steps=80./mix(48.,80.,quality);
	int cap=sunset ? 98 : int(70.+91.*quality);
	for(int i=0;i<161;i++){
		if(i>=cap)break;
		if(t>=end || trans < .016)break;
		float step_length = min(97.+.077*t,362.+.031*t);
		step_length=mix(step_length,min(47.+.058*t,215.+t*.021)*steps,quality);
		if(sunset)step_length=min(65.+.083*t,314.+.032*t);
		vec3 p = origin + rd*(min(end,t + mix(.34+.32*rnd,.07+.86*rnd,quality)*step_length));
		vec4 field = field_at(p,turn,cover);
		if(field.r>mix(.129,cutoff-.061-.041*smoothstep(3600.,10500.,t),quality)){
			step_length = eye_active ? 43.+.013*t : 46.+.022*t;
			if(!eye_active)step_length=mix(step_length,(36.+.008*t)*steps,quality);
			if(sunset)step_length = 43.+.017*t+max(0.,t-4100.)*.036;
			float dist = min(end,t+mix(.22+.56*rnd,rnd,quality)*step_length);
			p = origin + rd*dist;
			field = field_at(p,turn,cover);
			vec3 local_field = p + ((area==6 && lift<.1 || area==7)?vec3(deck.x,0.,deck.y):vec3(0.));
			if(eye_active)local_field.xz-=center+wind*vec2(9.,2.);
			vec3 uvw = local_field/1440.+vec3(-.03,wind*.001,0.);
			vec4 lobes = textureLod(detail,uvw,0.);
			float closeup = 1.-smoothstep(3200.,9900.,dist);
			float curl = .0;
			if(closeup>.01){
				vec3 uv2=local_field.zxy/363.+(lobes.arg-.5)*.096+wind*.001;
				curl = dot(textureLod(detail,uv2,0.)-.49,vec4(.044,.127,.050,.062))*closeup;
			}
			float erosion = (billow(lobes)+curl)*(1.-.75*smoothstep(2800.,16600.,dist));
			float density = field.r-cutoff;
			density+=min(erosion,.045+.80*max(.0,density+.045));
			if(sortie>.5){
				// Leave a window through the eyewall around the fortress approach.
				density-=.71*cover*(1.-smoothstep(1430.,3300.,dist));
			}
			// The low, gold cloud deck has an open boundary above the sea.
			if(lift< -720.)density-=(1.-cover)*smoothstep(720.,1500.,-lift)*(1.-smoothstep(460.,1580.,p.y+lift));
			if(ridge){
				density-=.86*(1.-smoothstep(2340.,3410.,p.y))*(1.-smoothstep(2750.,7120.,dist));
			} else if(area==6 && lift<.1){
				// Keep the approaching island silhouettes clear between
				// coarse depth samples, tapering to the distant cloud bank.
				density-=.86*(1.-smoothstep(2340.,3410.,p.y))*(1.-smoothstep(3140.,8130.,dist));
				density-=.22*(1.-smoothstep(2030.,2730.,p.y))*(1.-smoothstep(7200.,11520.,dist));
			} else if(area==6) {
				float peaks=(1.-smoothstep(2050.,4850.,abs(p.x+7700.)))*smoothstep(800.,6950.,-p.z);
				density-=(.81*(1.-smoothstep(6800.,12900.,dist))+.41*peaks)
					*(1.-smoothstep(3860.,5100.,eye.y));
			}
			// The passage course follows the same cloud volume as the CPU
			// light probe. Do not excavate an artificial camera bubble here.
			if(area==7){
				density-=.14*(1.-smoothstep(2300.,3560.,eye.y))*(1.-smoothstep(23500.,26000.,length(eye.xz-vec2(0.,-4600.))));
			} else if(area==5){
				if(area==5)density-=.525*(1.-smoothstep(2450.,3340.,eye.y));
				density-=night*.65*smoothstep(.813,.975,dot(rd,sun));
			}
			if(density>0.){
				float opacity = 1.-exp(-.019 * step_length * smoothstep(0.,.405,density));
				float edge = 1.-smoothstep(.08,.44,density);
				float exposure = field.g+erosion*.22-.034;
				float rim = 0.,relief=0.;
				if(closeup>.01 && opacity>.012){
					float lit = billow(textureLod(detail,uvw+sun*(81./1440.),0.));
					float behind = field_at(p+sun*81.,turn,cover).r;
					float delta=max(.0,behind+lit-cutoff)-max(.0,behind-cutoff);
					rim = clamp((erosion-lit)*1.52,-.4,.4)*closeup;
					float slope=1.28*(field.r-behind+erosion-lit);
					relief=clamp(slope+curl*3.37+erosion*.47,-.61,.84)*closeup*smoothstep(210.,935.,dist);
					float sheltered=clamp((behind+lit-cutoff)*3.4,0.,1.);
					exposure+=rim*.51-.64*delta*closeup-.125*sheltered*closeup;
				}
				exposure=clamp(exposure,0.,1.);
				float sun2=exposure*exposure;
				float silver=sun2*exposure*(.085+.73*edge);
				float direct=sun2*sun2*(.81+.43*exposure)+exposure*.083;
				float fill;
				if(lunar){
					// sky.glsl: moonlit edges, sheltered bounce and partial shadow.
					// Split the .48 sky/shaft contribution off the directional
					// light. Project both blue fill terms onto a .021 blue unit.
					direct*=1.-closeup*(1.-forward_glow*.77)*(.47-.36*edge-.24*rim);
					float shelter=mix(.68,1.16,clamp((p.y-1200.)/2400.,0.,1.));
					float bounce=(.52+field.b*1.89+field.a*.27)*shelter*(1.+rim*1.19);
					float shoulder=field.a*(1.-sun2)*(.55+.72*edge+.61*rim)*scattered;
					float skylight=min(field.b+field.g,1.)*(.3+field.b)*(.96-weather.z*.53);
					direct+=silver*rim_weight+.52*shoulder/moon_phase;
					fill=(bounce+(.015/.021)*skylight+(.48*.23/.021)*shoulder)*.25;
				}else{
					direct*=1.-(ridge?1.:weather.x)*(1.-field.a)*.38;
					direct*=1.-closeup*(1.-forward_glow*.77)*(.47-.36*edge-.24*rim);
					float contrast=1.+.78*relief*(.56+.44*edge)-.16*closeup*(1.-field.b)*smoothstep(430.,1690.,dist);
					direct=(direct+silver*(.31*forward_glow+.14))*contrast;
					fill=(.09+.292*field.b+.113*field.a)*(.85+.15*edge)*(1.+1.19*rim)*contrast;
				}
				// The camera-scale rolls are resolved from the original field
				// in near_mist. Avoid adding a second veil of bright forward light.
				float near_mist=(1.-smoothstep(32.,420.,dist))*(1.-weather.z)*(1.-cover)*(1.-night);
				float diffuse=1.-near_mist*(.18+.42*forward_glow)*exposure;
				direct*=diffuse;
				fill*=diffuse;
				// The panorama extends to 35 km. Keep the shared 25 km depth bound
				// for near-field consumers such as the mirror and the replay camera.
				float weight = opacity*trans*(1.-smoothstep(far_deck?31200.:mix(13900.,31200.,quality),far_deck?35000.:mix(22200.,35000.,quality),dist));
				if(eye_active){
					// The shelf receives more sky than the low, dense bank. Keep the
					// local flash on the illuminated side of the volume, before
					// integrating extinction. It never affects the air in front.
					float shelf=smoothstep(3220.,5870.,p.y);
					float height_factor=.56+.59*shelf;
					float pocket=(.52+field.b*1.89+field.a*.27)*(1.+rim*1.19);
					float bounced=.051*pocket+.083*field.a*(1.-sun2)*(.55+.72*edge+.61*rim);
					bounced+=.176*min(1.,field.b+field.g)*(.3+field.b);
					direct*=height_factor;
					fill=bounced*height_factor+.5*max(.0,rim)*(.2+.8*exposure);
					if(arc.w>.001){
						vec3 delta=eye+rd*dist-arc.xyz;
						delta.y*=.55;
						float local=dot(delta,delta)*.00000036;
						float glow=arc.w/(1.+local*local);
						fill+=(glow+.115*flash)*(.56+.44*edge+exposure*.35);
					}
				}
				light += vec3(direct,fill,sqrt(min(dist,25000.)/25000.))*weight;
				trans -= weight;
			}
		}
		// The same baked sun and sky transmittance used to light the cloud
		// also picks out the columns of clear air below an overhang.
		if(fair>.001 && t>140. && t<16200.){
			float opening=field.g*field.g;
			float beam=opening*(.04+(1.-field.b)*1.42+.87*smoothstep(.62,.95,field.a));
			float slab=clamp(min(p.y-720.,6420.-p.y)*.0018,0.,1.);
			float ramp=clamp((t-140.)*.0017,0.,1.)*clamp((16200.-t)*.00019,0.,1.);
			open_air+=trans*step_length*slab*ramp*beam;
		}
		t += step_length;
	}
	// Empty samples next to the horizon still need a valid distance.
	// Otherwise upsampling interpolates a distant cloud onto nearby peaks.
	float aerosol=open_air*.000104;
	float shafts=(.073+1.87*forward_glow)*aerosol/(1.+1.63*aerosol);
	float phase=.53+.13*mu*mu+.25*pow(mu,5.)+.092/(1.062-mu);
	// Red carries the integral, including clear air even if extinction
	// is zero. Keep the distance and transmission channels independent.
	vec3 result=trans>.9999 ? vec3(.0,.39,1.) : light/max(.00001,1.-trans);
	if(eye_active)result.g*=.5;
	result.r=.625*(min(1.-trans,light.r)+fair*shafts/phase);
	if(lunar)result.rg=light.rg*vec2(.625,1.);
	COLOR=reprojection(vec4(result,1.-trans),normalize(middle),lunar);
}
