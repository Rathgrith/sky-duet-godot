#include "res://scenery/surface.gdshaderinc"
#include "res://scenery/valley_air.gdshaderinc"
#ifdef TRIAL_AIR
#include "res://scenery/golden_sea.gdshaderinc"
#include "res://scenery/lake_air.gdshaderinc"
// Aircraft-relative clear sight distance follows its course, independent
// of the observer camera. The collision relief is always visible nearby.
uniform vec4 lake_course;
vec3 islands(vec3 p,float distance,vec2 cover){
    float h=max(.0,p.y-water_level);
    float detail=1.-smoothstep(3.,11.,distance*.0015);
    vec3 grain=texture(lake_noise,p*.0026).rgb;
    vec4 atlas=vec4(.0,.0,cover);
    vec3 color;
    vec3 n=normalAt(p.xz,false);
    vec3 leaves=texture(lake_noise,p*.0095+grain*.43).rgb;
    vec3 grove=texture(lake_noise,p*.026+leaves*.09).rgb;
    float lit=lake_sat(dot(normalize(n+(leaves-.48)*.55+(grove-.45)*detail*.62),sun));
    float wall=smoothstep(.3,.59,1.-n.y+.34*(leaves.r-.48));
    vec3 forest=mix(vec3(.005,.018,.026),vec3(.059,.145,.063),smoothstep(.07,.86,grain.x*.58+leaves.g*.42));
    float spring=smoothstep(.48,.71,atlas.a*.43+leaves.y*.32+grove.x*.25);
    forest=mix(forest,vec3(.42,.118,.147),spring*.88);
    color=mix(forest,vec3(.081,.077,.092)*(.55+grain.g),wall);
    color=mix(color,vec3(.45,.32,.196),(1.-wall)*(1.-smoothstep(0.,10.+leaves.g*15.,h)));
    color*=(vec3(.51,.82,1.03)+vec3(3.4,2.65,1.51)*lit)*(.72+.42*detail*(grove.r-.5)+.78*atlas.b);

    if(night>.5){
      float settlement=smoothstep(.76,.91,grove.b)*smoothstep(.62,.85,n.y)*smoothstep(.48,.72,grain.r);
      color=color*vec3(.054,.093,.16)+settlement*vec3(1.74,.84,.29);
    }
    return color;
}

#endif
varying vec3 pos;
varying vec2 shelter;
uniform float alpine;

void vertex(){
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec4 surface = relief_at(pos.xz);
	pos.y = elevation(surface);
#ifdef TRIAL_AIR
	if(area==5 && pos.y>water_level){
		// The original basin pass samples islands only below the -.008
		// horizon. Compress the far shoreline toward that tangent gradually
		// to avoid popping as the viewer descends or changes heading.
		vec2 local=pos.xz-lake_course.xy;
		float along=dot(local,lake_course.zw);
		float across=length(local-along*lake_course.zw);
		float path=(1.-smoothstep(190.,390.,across))*smoothstep(-95.,320.,along)
			*(1.-smoothstep(1250.,2180.,along));
		float eye_height=CAMERA_POSITION_WORLD.y-water_level;
		float distance_to_eye=length(pos.xz-CAMERA_POSITION_WORLD.xz);
		float far_bank=smoothstep(310.,510.,min(distance_to_eye,length(local)));
		float shallow=1.-smoothstep(14.,410.,eye_height);
		float tangent=max(-.18,eye_height-.008*distance_to_eye);
		pos.y=mix(pos.y,min(pos.y,water_level+tangent),far_bank*shallow*(1.-path));
	}
#endif
	shelter = surface.ba;
	VERTEX.y = pos.y;
}

void fragment(){
	vec3 n = normalize(cross(dFdx(pos),dFdy(pos)));
	n *= sign(n.y);
	// Sample rock strata in the slope direction. Vertical faces keep their scale.
	vec2 rock = vec2(pos.x+.32*pos.z, pos.z+.87*pos.y);
	vec4 beds = texture(ocean, rock*.00052);
	vec4 grain = texture(ocean, rock*.0038+beds.rg*.018);
	vec4 fine = texture(ocean, rock*.031+grain.gb*.02);
	float band = beds.a*.68+grain.a*.32;
	float speckle = (grain.g-.5)*.28+(fine.a-.5)*.74;
	vec2 rough = (grain.rg-.5)*.41 + (fine.gb-.5)*.28;
	n = normalize(n+vec3(rough.x,.0,rough.y));
	float incidence = max(0.,dot(n,sun));
	float cliff = 1.-smoothstep(.57,.88,n.y + .26*(band-.5)+speckle*.34);
	vec3 granite = mix(vec3(.064,.071,.087), vec3(.34,.27,.22),band);
	float striation = sin(pos.y*.39+grain.b*4.+pos.z*.045);
	granite *= .92 + .17*striation*(1.-smoothstep(240.,1650.,distance(CAMERA_POSITION_WORLD,pos)));
	float elevation = pos.y-water_level;
	float tundra = smoothstep(540.,1140.,elevation+275.*(beds.r-.5));
	float grove = smoothstep(.29,.65,band+.20*speckle);
	vec3 woods = mix(vec3(.019,.057,.046), vec3(.097,.152,.052),grove);
	woods = mix(woods, vec3(.126,.061,.021), alpine*smoothstep(.44,.78,beds.b)*.65);
	vec3 land = mix(woods,vec3(.185,.159,.066),tundra);
	land = mix(land,granite,cliff);
	float snow = smoothstep(1170.,1550.,elevation+345.*(band-.5)+112.*speckle)*smoothstep(.50,.77,n.y+speckle);
	land = mix(land,vec3(.69,.78,.85),snow);
	vec3 strand = mix(vec3(.16,.145,.096),vec3(.57,.46,.29),band);
	land = mix(strand,land,smoothstep(4.,22.,elevation+16.*speckle));
	land *= .78+.38*grain.a+.5*speckle;
	vec3 fill = mix(vec3(.35,.56,.84),vec3(.49,.34,.59),dusk) * (.31+.49*n.y) * shelter.y;
	vec3 light = sunlight_color()*(.29+1.42*incidence)*sunlight(pos)*(.20+.8*shelter.x);
	vec3 final_color = land*(fill+light);
	if(area==6){
		// Exposed rock on the broken outer ridges and red maple canopy below.
		vec3 local_pos=pos-vec3(.0,water_level+575.,water_level>800.?1050.:-2740.);
		vec3 to_eye=normalize(CAMERA_POSITION_WORLD-pos);
		float facing=max(.0,-dot(to_eye,sun));
		float patches = texture(ocean,pos.xz*.00161).a;
		float grain2 = texture(ocean,rock*.00641+rough*.027).r;
		float grove_color = clamp(.37*beds.b+.23*patches+.40*grain2,0.,1.);
		float canopy = smoothstep(.36,.64,n.y+speckle*.29);
		float treetops=texture(ocean,pos.xz*.00363).b;
		float cover=smoothstep(.47,.71,patches*.77+treetops*.23);
		vec3 cedar = mix(vec3(.018,.056,.037),vec3(.134,.037,.009),smoothstep(.18,.55,grove_color));
		cedar = mix(cedar,vec3(.276,.101,.025),smoothstep(.52,.84,grove_color));
		vec3 basalt = mix(vec3(.031,.035,.066),vec3(.189,.151,.167),band);
		basalt *= .62+.41*grain2+.31*speckle+.31*grain.a;
		float high = smoothstep(1170.,2250.,elevation);
		vec3 surface = mix(basalt,cedar,canopy*(1.-high));
		surface *= 1.+cover*(treetops-.5)*1.81;
		float ice=texture(ocean,rock*vec2(.0038,.00091)+rough*.014).g;
		float caps = smoothstep(1830.,3030.,elevation+815.*(band-.5)+413.*speckle+318.*(ice-.5))*smoothstep(.39,.74,n.y+speckle+.32*(ice-.5));
		surface = mix(surface,vec3(.61,.70,.86)*(.68+.68*ice),caps);
		vec3 light_dir = vec3(1.74,.95,.59)*(.053+1.15*incidence)*(.086+.914*shelter.x);
		vec3 shade = mix(vec3(.165,.194,.303),vec3(.361,.447,.704),shelter.y)*(.427+.29*n.y);
		final_color=surface*(shade+light_dir)*(.66+.46*patches+.17*grain2);
		float dist = distance(CAMERA_POSITION_WORLD,pos);
		// Subtle near occlusion under the tree line. The atmospheric pass
		// below runs after the leaf litter so it also veils the forest.
		final_color += vec3(.011,.014,.043)*smoothstep(900.,6800.,dist);
		float leaves=smoothstep(.405,.88,grain2)*smoothstep(.41,.81,patches);
		float shelf=(1.-smoothstep(1610.,2180.,pos.y))*smoothstep(950.,1240.,pos.y);
		final_color+=vec3(.172,.056,.012)*leaves*shelf*(.34+.66*shelter.x);
		final_color+=vec3(.013,.018,.031)*cover*canopy*(1.-high);
		float occlusion = smoothstep(440.,1350.,dist)*shelf*cover;
		final_color*=1.-.49*occlusion*smoothstep(.49,.82,treetops);
		// Distant deciduous crowns under the individually placed maples.
		vec4 clump=texture(ocean,pos.xz*.0123+rough*.044);
		float crown=smoothstep(.32,.71,clump.g*.5+grain2*.5);
		float treeline=(1.-smoothstep(1810.,2540.,pos.y))*smoothstep(12.,96.,elevation)*canopy;
		vec3 autumn=mix(vec3(.026,.023,.048),vec3(.193,.051,.014),smoothstep(.27,.79,clump.b*.42+patches*.58));
		vec3 deciduous=autumn*(.21+.22*crown+.71*incidence*shelter.x)*(.49+.68*grain2);
		final_color=mix(final_color,deciduous,treeline*(.21+.49*crown));
		float rim=pow(1.-clamp(dot(n,normalize(CAMERA_POSITION_WORLD-pos)),.0,1.),3.);
		final_color+=vec3(.056,.029,.047)*rim*treeline;
		float hollow = smoothstep(.05,.45,1.-shelter.y);
		final_color *= .78+.33*grain2-.23*hollow;
		// North of the railway, frost settles on exposed ledges, on the
		// same local height profile used for the tops of the trees.
		float frost=valley_snow(local_pos,beds.a)*smoothstep(.32,.77,n.y+.53*(grain2-.5)+.21*(grain.a-.5));
		vec3 rime=vec3(.63,.75,.89)*(.65+.23*grain2+.12*ice)*(shade+light_dir);
		final_color=mix(final_color,rime,.71*frost);
		// The distant range catches apricot light along ice and grazing
		// edges. Leave the intermediate foothills in cool silhouette.
		float far_face=smoothstep(1100.,2360.,elevation);
		float ridge_sun=clamp(incidence*1.1+.086,.0,1.);
		float ice_light=ridge_sun*(.15+.84*caps)*(.58+.88*ice);
		float edge_light=rim*(.07+.81*caps)*pow(facing,7.);
		vec3 rose=vec3(1.06,.428,.253)*(ice_light+.69*edge_light);
		final_color+=rose*far_face*(.27+.73*shelter.x);
		vec2 breeze=local_pos.xz+wind*vec2(13.,4.);
		float swell=texture(ocean,breeze/3640.).a;
		float curl=texture(ocean,breeze/1250.+swell*.36).a;
		float mist=texture(ocean,breeze/531.+curl*.29).a;
		float drift=.55*swell+.31*curl+.14*mist;
		vec3 canopy_air=valley_air(final_color,local_pos,dist,drift,facing);
		final_color=mix(canopy_air,final_color,far_face);
		float sunward=pow(facing,5.);
		float layer_y=pos.y-1470.*(swell-.49)-650.*(curl-.49)-389.*(mist-.48);
		float ground_haze=(1.-smoothstep(938.,1860.,layer_y))*smoothstep(5100.,11500.,dist);
		float saddle=(1.-smoothstep(1730.,3200.,layer_y))*smoothstep(11000.,18100.,dist);
		float veil=max(ground_haze*.42,saddle*.68)*(.58+.42*smoothstep(.30,.65,drift));
		vec3 inversion=vec3(.327,.159,.238)+vec3(.423,.208,.147)*sunward;
		final_color=mix(final_color,inversion,veil);
		// Strata at the top of the far slope stay blue in shade.
		final_color+=vec3(.018,.033,.078)*caps*(1.-ridge_sun);
	}
	final_color=mix(final_color,final_color*vec3(.43,.62,.84),weather.z);
	final_color+=vec3(.017,.055,.149)*flash;
	if(night>.5){
		final_color *= vec3(.043,.109,.23);
		float lights = smoothstep(.84,.975,fine.b)*smoothstep(.44,.69,band)*smoothstep(.75,.97,n.y);
		final_color += lights * vec3(1.78,.66,.15);
	}
	ALBEDO = final_color;
#ifdef TRIAL_AIR
	if(area==4 && night<.5){
		vec3 ray=pos-CAMERA_POSITION_WORLD;
		float d=length(ray);
		vec3 tone=mix(final_color,vec3(.032,.049,.043),.79*smoothstep(2900.,8400.,d));
		FOG=marine_air(pos,normalize(ray),d,tone);
	}
	if(area==5){
		vec3 delta=pos-CAMERA_POSITION_WORLD;
		vec3 rd=normalize(delta);
		float dist=length(delta);
		vec3 tint=islands(pos,dist,shelter);
		vec3 haze=vec3(.116,.223,.385)+vec3(.183,.142,.152)*pow(max(.0,dot(rd,sun)),11.);
		if(night>.5)haze=vec3(.014,.038,.094)+vec3(.015,.021,.048)*pow(lake_sat(dot(rd,sun)),11.);
		FOG=vec4(mix(tint,haze,1.-exp(-dist*.000068)),1.);
	}
#endif
}
