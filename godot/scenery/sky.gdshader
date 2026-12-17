shader_type sky;

uniform float sector_height;
uniform vec3 sun = vec3(0.381, 0.247, -0.892);
uniform float dusk = 0.0;
uniform float night;
uniform vec4 weather;
uniform float storm_cover = -1.;
uniform bool squall = false;
uniform vec3 origin;
uniform sampler3D detail : filter_linear, repeat_enable;
uniform int area;
uniform sampler2D lake_atlas : repeat_enable, filter_linear;
uniform bool ridge;
uniform vec2 deck;
uniform sampler2D moon_map : filter_linear_mipmap, repeat_disable;



#include "res://scenery/nocturne.gdshaderinc"
#include "res://scenery/lunar_scatter.gdshaderinc"

// Campaign cirrus lives at 10.4 km, in the same sector coordinates as
// the volume below. Projecting the sheet from the camera keeps its heading
// through rolls and preserves parallax during high passes.
vec3 ridge_sky(vec3 eye,vec3 rd,float h,float mu,float a){
	vec3 top=weather.x*vec3(.004,.028,.113)+weather.y*vec3(.025,.016,.092)+weather.w*vec3(.011,.054,.166);
	vec3 rim=weather.x*vec3(.022,.158,.467)+weather.y*vec3(.28,.076,.174)+weather.w*vec3(.393,.177,.109);
	vec3 dust=weather.x*vec3(.248,.34,.452)+weather.y*vec3(.667,.147,.056)+weather.w*vec3(.998,.491,.157);
	vec3 sky=mix(top,rim,pow(max(0.,1.-h),3.16))+dust*(exp(-h*14.)+pow(mu,10.)*(.14+.21*weather.w));
	if(rd.y>.015){
		vec2 q=(eye.xz+deck+rd.xz*((10400.-eye.y)/rd.y))*.000021;
		vec4 veil=textureLod(detail,vec3(q*vec2(.62,1.21),.14),0.);
		q.y+=(veil.r-.5)*.122+q.x*.084;
		float n=veil.r*.82+veil.g*.17;
		n+=textureLod(detail,vec3(q*vec2(1.4,8.9),.14),0.).g*.224;
		n+=textureLod(detail,vec3(q*vec2(4.,21.),.31),0.).b*.116;
		float edge=smoothstep(.02,.38,h);
		vec3 ice=weather.x*vec3(.55,.67,.81)+weather.y*vec3(.84,.29,.35)+weather.w*vec3(1.16,.65,.29);
		sky+=ice*smoothstep(.692,1.18,n)*edge*.42;
		float streak=textureLod(detail,vec3(q.x*.56,q.y*7.+n*.66,.37),0.).g;
		sky+=vec3(.41,.042,.064)*smoothstep(.74,1.13,n*.73+streak*.49)*edge*weather.y;
	}
	vec3 corona=weather.x*vec3(1.,.74,.46)+weather.y*vec3(1.1,.37,.18)+weather.w*vec3(1.29,.65,.23);
	sky*=vec3(1.01,1.,1.02);
	if(ridge)sky+=vec3(.58,.36,.135)*pow(mu,31.)*exp(-abs(h-.072)*6.6);
	sky+=corona*(.00154/(.0031+a)+.00012/(a+.000029));
	return sky+vec3(36.,30.,19.)*(1.-smoothstep(.000017,.000046,a));
}

vec3 openSky(vec3 rd,float mu,vec3 eye,vec3 cloudOffset,float frontCover){
  if(night>.5)return nocturne(rd,mu,eye.xz);
  float h=max(.0,rd.y),s=max(0.,mu);
  vec3 zenith=tint(vec3(.004,.028,.113),vec3(.025,.016,.092),vec3(.003,.008,.032),vec3(.011,.054,.166));
  vec3 limb=tint(vec3(.022,.158,.467),vec3(.28,.076,.174),vec3(.031,.066,.154),vec3(.393,.177,.109));
  vec3 dust=tint(vec3(.248,.34,.452),vec3(.667,.147,.056),vec3(.12,.191,.38),vec3(.998,.491,.157));
  vec3 sky=mix(zenith,limb,pow(1.-h,3.16))+dust*exp(-h*14.);
  sky+=dust*pow(s,10.)*(.14+.21*weather.w);
  if(rd.y>.015){
    vec2 q=(eye.xz+cloudOffset.xz+rd.xz*((10400.-eye.y)/rd.y))*.000021;
    q+=moment*.00027;
    vec4 veil=textureLod(detail,vec3(q*vec2(.62,1.21),.14),0.);
    q.y+=(veil.r-.5)*.122+q.x*.084;
    float n=veil.r*.82+veil.g*.17;
    n+=textureLod(detail,vec3(q*vec2(1.4,8.9),.14),0.).g*.224;
    n+=textureLod(detail,vec3(q*vec2(4.,21.),.31),0.).b*.116;
    vec3 ice=tint(vec3(.55,.67,.81),vec3(.84,.29,.35),vec3(.11,.20,.41),vec3(1.16,.65,.29));
    float edge=smoothstep(.02,.38,rd.y);
    sky+=ice*smoothstep(.692-.14*weather.z,1.18,n)*edge*.42;
    // Cirrus scatters a partial arc into the high sky. Evaluate in the
    // world frame before the cloud march, so a nearer bank can hide it.
    if(mu>.871&&mu<.96&&weather.z<.97&&eye.y<10400.){
      float angle=(.927184-mu)*2.669;
      vec3 band=vec3(angle)+vec3(.006,0.,-.009);
      vec3 d=band*mix(vec3(94.),vec3(35.),smoothstep(vec3(-.004),vec3(.012),band));
      vec3 scatter=exp(-d*d);
      float spill=max(.0,angle-.014);
      scatter+=.33*exp(-spill*spill*310.)*smoothstep(-.018,.019,angle);
      // Ice plates near the sun's elevation cast a pair of short,
      // vertical flares. Keep the central glare and lower cloud tops clear.
      float dy=(rd.y-sun.y)*19.;
      float plate=exp(-dy*dy);
      float crystals=smoothstep(.34,.92,n)*(.32+.68*smoothstep(.37,.77,veil.r));
      float clear=(1.-frontCover)*(1.-smoothstep(.07,.97,weather.z));
      float strength=(.117+.255*plate)*crystals*clear*edge*(1.-smoothstep(8000.,10400.,eye.y));
      sky+=scatter*mix(vec3(1.,.89,.78),ice,.41)*strength;
    }
    // Thin high-altitude streamers pick up the light from below. A darker
    // anvil layer closes the zenith as the fortress comes out of its veil.
    if(weather.y+weather.z>.09){
      float fringe=edge*smoothstep(.09,.17,weather.y+weather.z);
      float streak=textureLod(detail,vec3(q.x*.56,q.y*7.+n*.66,.37),0.).y;
      float ribbon=smoothstep(.74,1.13,n*.73+streak*.49);
      sky+=vec3(.41,.042,.064)*ribbon*fringe*weather.y;
      sky=mix(sky,vec3(.009,.016,.049),smoothstep(.24,.83,n)*weather.z*fringe*.83);
    }
  }
  float a=max(0.000001,1.-mu);
  vec3 corona=tint(vec3(1.,.74,.46),vec3(1.1,.37,.18),vec3(.27,.42,.81),vec3(1.29,.65,.23));
  vec3 light=corona*(.00154/(.0031+a)+.00012/(a+.000029));
  light+=vec3(36.,30.,19.)*(1.-smoothstep(.000017,.000046,a));
  // Attenuate the HDR disc before it clips, leaving a softer glow as
  // the overcast closes. The horizon stays bright a little longer.
  float beam=1.-frontCover;
  return sky+light*(1.-weather.z*.71)*beam*beam;
}
vec3 atmosphere(vec3 rd,float mu,vec3 eye,vec3 cloudOffset,float frontCover){
  vec3 clearLight=vec3(0.);
  if(frontCover<1.)clearLight=openSky(rd,mu,eye,cloudOffset,frontCover);
  if(frontCover<=0.)return clearLight;
  float h=max(.0,rd.y),s=max(0.,mu);
  vec3 roof_color=mix(vec3(.004,.009,.025),vec3(.042,.116,.207),pow(1.-h,3.));
  roof_color+=vec3(.019,.086,.122)*pow(s,7.);
  vec2 top=eye.xz+cloudOffset.xz+rd.xz*max(120.,8190.-(eye.y+cloudOffset.y))/max(.01,rd.y);
  vec3 cell=textureLod(detail,vec3(top*.00012,.47),0.).rgb;
  float layer=textureLod(detail,vec3(top*.00033+.07*cell.xy,moment*.001),0.).g;
  float shelf=smoothstep(.08,.42,h)*smoothstep(.25,.89,.48*cell.r+.25*cell.g+.27*layer);
  float slit=exp(-abs(rd.y-.046-.026*(cell.x-.5))*11.);
  float backlit=pow(s,10.)*slit;
  vec3 lit_horizon=vec3(.64,.245,.235)*backlit*(.51+cell.g);
  vec3 front=mix(roof_color,vec3(.003,.007,.016),shelf)+vec3(.135,.31,.54)*pow(s,33.)*(1.-shelf)+lit_horizon;
  if(frontCover>=1.)return front;
  // The bank lifts first along its broken lower edge. Keep the horizon
  // light local to the opening rather than exposing the entire sky.
  vec3 trim=night>.5?vec3(.062,.092,.17):vec3(.46,.174,.054);
  front+=trim*(1.-frontCover)*backlit*(1.-shelf)*(.4+.6*cell.g);
  return mix(clearLight,front,frontCover);
}

void sky(){
	vec3 rd=EYEDIR;
	float h=max(0.,rd.y),mu=clamp(dot(rd,sun),0.,1.);
	float a=max(.000001,1.-mu);
	float front=storm_cover>=0.?storm_cover:smoothstep(.19,.91,weather.z);
	vec3 offset=vec3(deck.x,-sector_height,deck.y);
	if(squall)offset=-origin;
	vec3 color=atmosphere(rd,mu,POSITION,offset,front);
	vec3 mist=mix(vec3(.212,.392,.666),vec3(.807,.386,.356),dusk);
	if(ridge){
		color=ridge_sky(POSITION,rd,h,mu,a);
		mist=vec3(.19,.12,.225);
	}
	if(area==6 && !ridge && night<.5){
		color*=vec3(.66,.72,.84);
		color+=vec3(.067,.048,.098)*exp(-abs(h-.053)*12.);
		color+=vec3(.66,.39,.15)*pow(mu,20.);
		mist=vec3(.19,.12,.225);
	}
	if(area==4 && night<.5)mist=mix(vec3(.98,.69,.31),vec3(2.04,1.39,.49),pow(mu,3.));
	if(area==7)mist=vec3(.23,.304,.45);
	if(front>.001)mist=mix(mist,vec3(.041,.097,.202),front);
	if(night>.5){
		// Narrow the visible sea band near water level just as the ray
		// march does. A descending approach cannot cut a line in the sky.
		float edge=clamp(POSITION.y/1700.,.009,1.);
		float crossing=smoothstep(.005*edge,.09*edge,-rd.y);
		vec3 sky_light=mix(color,sea_haze(weather.y),crossing);
		COLOR=mix(moon_response(sky_light),sky_light,front);
	}else{
		COLOR=mix(mist,color,smoothstep(-.062,.019,rd.y));
	}
	if(area==5 && night<.5){
		vec3 high=ridge_sky(POSITION,rd,h,mu,a);
		COLOR=mix(vec3(.3,.41,.64),high,smoothstep(-.093,.012,rd.y));
		// basinSky bounds the near-horizontal rays at a finite water
		// distance when the camera is only a few metres above the surface.
		// Fade the sampling limit, keeping the mapped archipelago in motion.
		float span=max(0.,POSITION.y-800.)*10000.;
		if(span>3000. && span<33000. && rd.y>=0.){
			vec3 p=POSITION+rd*span;
			vec4 bank=textureLod(lake_atlas,p.xz/24000.+.5,0.);
			float island=smoothstep(57.5,59.,bank.r*255.);
			vec3 grain=textureLod(detail,p*.0026,0.).rgb;
			vec3 leaves=textureLod(detail,p*.0095+grain*.43,0.).rgb;
			float blossom=smoothstep(.43,.67,bank.a*.43+leaves.g*.32+grain.x*.25);
			vec2 u=p.xz/24000.+.5, stepUV=vec2(16./24000.,0.);
			float x=textureLod(lake_atlas,u-stepUV,0.).r-textureLod(lake_atlas,u+stepUV,0.).r;
			float z=textureLod(lake_atlas,u-stepUV.yx,0.).r-textureLod(lake_atlas,u+stepUV.yx,0.).r;
			vec3 n=normalize(vec3(x,32./796.875,z));
			float lit=max(.0,dot(normalize(n+.55*(leaves-.48)),sun));
			vec3 forest=mix(vec3(.033,.094,.049),vec3(.188,.115,.153),blossom);
			forest*=vec3(.32,.75,1.03)+vec3(1.48,1.89,1.14)*lit;
			forest=mix(forest,vec3(.31,.296,.19),1.-smoothstep(58.,63.,bank.r*255.));
			vec3 air=vec3(.116,.223,.385)+vec3(.183,.142,.152)*pow(mu,11.);
			vec3 shore=mix(vec3(.081,.168,.238),forest,island);
			vec3 image=mix(shore,air,1.-exp(-span*.000064))*vec3(.881,1.061,1.04);
			float fade=smoothstep(3000.,10300.,span)*(1.-smoothstep(29600.,33000.,span));
			COLOR=mix(COLOR,image,fade);
		}
	}
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The background and the resolved volume meet in display space.
	if(night<.5){
		vec3 raw=max(COLOR,vec3(0.));
		COLOR=mix(raw*12.92,1.055*pow(raw,vec3(1./2.4))-.055,step(vec3(.0031308),raw));
	}
	#endif
}
