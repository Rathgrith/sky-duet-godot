#include "res://scenery/valley_color.gdshaderinc"
#include "res://scenery/surface.gdshaderinc"
#include "res://scenery/ravine.gdshaderinc"
#ifdef TRIAL_AIR
#include "res://scenery/golden_sea.gdshaderinc"
#endif
#ifdef TRIAL_AIR
#include "res://scenery/lake_water.gdshaderinc"
#endif
varying vec3 pos;

void vertex(){
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 ray = pos-CAMERA_POSITION_WORLD;
	float dist = length(ray);
	vec3 rd = normalize(ray);
	vec2 field = pos.xz;
	float depth = max(.0,water_level-elevation(relief_at(field)));
	float local = 1.-smoothstep(140.,3200.,dist);
	vec4 swell = texture(ocean,field*.00033+wind*vec2(.00037,-.0011));
	vec4 roll = texture(ocean, field*.00131 + .031*swell.rg+wind*vec2(-.002,.0037));
	vec4 ripple = texture(ocean,field*.0098 + .024*roll.gb + wind*vec2(.0062,-.021));
	vec4 ripple2 = texture(ocean,field*.081 + .014*ripple.rg + wind*vec2(.034,.13));
	vec2 slope = (swell.rg-.5)*.19+(roll.rg-.5)*.21+(ripple.rg-.5)*.25+(ripple2.rg-.5)*.26;
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	vec3 reflected = reflect(rd,n);
	float horizon = pow(1.-clamp(reflected.y,0.,1.),3.5);
	float direct = sunlight(pos);
	float shore = exp(-depth*.018);
	float tide=texture(ocean,field*.0044+ripple.gb*.016+wind*.0023).b;
	float crests=smoothstep(.52,.86,.35*roll.b+.38*swell.b+.27*tide);
	float streak=smoothstep(.38,.84,roll.g)*smoothstep(.38,.81,ripple.b);
	vec3 deep = mix(vec3(.008,.039,.093),vec3(.023,.112,.172),swell.a);
	vec3 coast = vec3(.029,.282,.243)*(.67+.71*roll.a);
	vec3 water = mix(deep,coast,shore);
	water *= (.61+.61*direct)*(.65+.35*roll.b+.33*ripple.b);
	float reflection = textureLod(volume, vec3((field+deck+wind*vec2(9.,2.)+reflected.xz*min(9200.,max(820.,1650.+lift)/max(.10,reflected.y)))/26000.+.5,.18),0.).r;
	vec3 sky = mix(vec3(.052,.158,.33),vec3(.47,.606,.81),horizon);
	sky = mix(sky,vec3(.386,.476,.675),smoothstep(.08,.63,reflection));
	sky = mix(sky,sky*vec3(1.39,.62,.57),dusk);
	water = mix(water,sky,.06+.58*horizon);
	float spot = max(0.,dot(reflected,sun));
	float gleam = pow(spot,119.)*.32+pow(spot,1010.)*(.56+4.6*direct);
	gleam += pow(spot,241.)*streak*(.41+7.5*tide*tide);
	water += vec3(.021,.109,.113)*crests*(.44+.53*roll.a);
	water += sunlight_color() * direct * (.09*pow(spot,34.)+gleam);
	float broken = clamp((.42*swell.b+.58*roll.b-.697)*9.,0.,1.);
	float foam = broken*smoothstep(.38,.69,ripple.b)*(.19+.31*local);
	float breaker = smoothstep(.16,.8,.32+.28*sin(depth*.46+wind*1.33+roll.b*4.)+ripple.a*.55);
	float lace=smoothstep(.34,.81,.55*ripple.b+.45*tide);
	float coast_band=1.-smoothstep(3.,21.+swell.b*22.,depth);
	foam += coast_band*breaker*(.35+.88*lace);
	foam += crests*.33*streak*smoothstep(.17,.81,tide);
	water=mix(water,water*vec3(.24,.34,.51)+vec3(.003,.012,.024),weather.z);
	water+=flash*vec3(.32,.48,.86)*pow(spot,22.);
	if(night>.5){
		water *= vec3(.065,.114,.238);
		if(area==0){
			// Keep the low-angle lunar glints, attenuate the blue sky directly beneath.
			vec3 close_sea=vec3(.001,.004,.014)+water*(.11+.14*ripple.b);
			water=mix(water,close_sea,1.-smoothstep(420.,2600.,dist));
		}
		water += vec3(.32,.58,1.)*(pow(spot,202.)*.56+pow(spot,999.)*2.2);
	}
	if(area==6){
		water=gorge_water(pos,rd,.17+.77*direct,min(32.,length(fwidth(pos.xz))*.71),depth);
		foam*=.55;
	}
	ALBEDO = mix(water,vec3(.58,.77,.83)*(.48+.5*direct)*(1.-night*.80),clamp(foam,0.,1.));
	if(area==6)ALBEDO=valley_paint(ALBEDO);
#ifdef TRIAL_AIR
	if(area==4 && night<.5){
		// High passes integrate the ripples instead of reflecting one
		// arbitrary distant facet. Retain full resolution near the waves.
		float broad=1.-smoothstep(55.,570.,dist);
		float glint=clamp(dot(reflect(rd,vec3(0.,1.,0.)),sun),0.,1.);
		float sparkle=smoothstep(.52,.8,roll.g*.31+roll.b*.24+ripple.b*.45);
		vec3 surface=deep*(.51+.6*direct)*(.8+.4*roll.b);
		surface=mix(surface,coast,shore*(1.-smoothstep(800.,3600.,dist)));
		surface*=mix(vec3(1.),vec3(.91,.39,.33),smoothstep(500.,4400.,dist));
		surface+=vec3(1.24,.85,.46)*(.12+.88*direct)*(pow(glint,39.)*.12+pow(glint,119.)*(.17+5.4*sparkle));
		surface=mix(surface,vec3(.47,.62,.61)*(.53+.47*direct),min(1.,foam*.71));
		FOG=marine_air(pos,rd,dist,mix(surface,ALBEDO,broad));
	}
	if(area==5)FOG=vec4(lake_color(CAMERA_POSITION_WORLD,pos,rd,dist,SCREEN_UV),1.);
#endif
}
