#include "res://scenery/lake_air.gdshaderinc"
// Reflect the two shoulders and the outer skyline of the baked caldera.
// A rough surface only resolves broad slopes, so six height taps replace
// a second terrain march. Keep the same camera parallax as basinSky.
vec3 lakeMirror(vec3 camera,vec3 p,vec3 rd,vec3 ref,float distance,out float openLight){
  vec3 ray=normalize(mix(vec3(rd.x,-rd.y,rd.z),ref,.68));
  float height=max(0.,ray.y);

  float warm=pow(lake_sat(dot(ray,sun)),7.);
  vec3 haze=mix(vec3(.184,.285,.407)+vec3(.199,.137,.088)*warm,
                vec3(.014,.039,.087)+vec3(.016,.031,.054)*warm,night);
  float cover=0.;
  vec3 mountains=haze;
  if(height<.47&&distance<8400.){
    vec2 view=camera.xz*1750./sqrt(7200.*7200.+dot(camera.xz,camera.xz));
    vec2 bearing=normalize(ray.xz);
    float rise=height/length(ray.xz);
    float reach=distance*length(rd.xz);
    float ridge=.021,nearRidge=.009;
    for(int i=0;i<6;i++){
      float d=7650.+float(i)*2140.;
      vec2 at=view+bearing*d;
      float h=textureLod(basin,at/44000.+.5,0.).g*7650.;
      float grade=(h-water_level)/max(1900.,d-reach);
      ridge=max(ridge,grade);
      if(i<3)nearRidge=max(nearRidge,grade);
    }
    float foothills=1.-smoothstep(nearRidge-.017,nearRidge+.018,rise);
    float crest=smoothstep(.025,max(.055,ridge),rise);
    float snow=smoothstep(.14,.31,rise);
    float veil=textureLod(lake_noise,vec3(bearing*1.77+wind*.0015,height*2.6),0.).g;
    vec3 rock=mix(vec3(.078,.122,.199),vec3(.335,.291,.309),crest);
    rock+=snow*vec3(.205,.194,.191);
    rock*=mix(vec3(1.),vec3(.049,.091,.177),night);
    mountains=mix(rock,haze,.17+.38*veil+.15*(1.-crest));
    mountains*=1.-.23*foothills;
    cover=(1.-smoothstep(ridge-.014,ridge+.019,rise))*
      (1.-smoothstep(.37,.47,height))*(1.-smoothstep(4700.,8400.,distance));
  }
  openLight=1.-cover;
  if(cover>.999)return mountains;
  // A cloud slice sampled at constant radius produced vertical streaks
  // at grazing angles. Disperse it into the haze below the clear sky.
  vec2 point=p.xz+ref.xz*(2950.*inversesqrt(.024+height*height));
  float billows=textureLod(volume,vec3((point+deck)/26000.+.5,(4110.-lift-720.)/5700.),0.).r;
  vec3 sky=mix(vec3(.042,.123,.203),vec3(.332,.421,.525),smoothstep(.06,.87,billows));
  if(night>.5)sky=mix(vec3(.008,.026,.068),vec3(.053,.102,.171),smoothstep(.06,.87,billows));
  sky=mix(haze,sky,smoothstep(.096,.47,height));
  return mix(mountains,sky,openLight);
}
uniform sampler2D lake_jet : source_color, filter_linear, repeat_disable;
uniform vec4 lake_image;
// The reflected camera inverts screen Y. Distort the result by the same
// normal field that breaks up the sunlight at grazing incidence.
vec3 flight_on_lake(vec3 water,vec2 world,vec2 uv,vec2 wave,float incidence,float distance){
  vec2 delta=world-lake_image.xy;
  if(lake_image.w<.001 || dot(delta,delta)>92000. || distance>255.)return water;
  vec2 point=vec2(uv.x,1.-uv.y)+wave*vec2(.115,.41)*clamp(3.5*lake_image.z/distance,.25,1.33);
  if(max(abs(point.x-.5),abs(point.y-.5))>.498)return water;
  vec2 d=vec2(.47,1.15)/vec2(textureSize(lake_jet,0));
  vec4 image=textureLod(lake_jet,point,0.)*.53;
  image+=.235*(textureLod(lake_jet,point+d,0.)+textureLod(lake_jet,point-d,0.));
  float strength=lake_image.w*(1.-smoothstep(75.,255.,distance));
  strength*=.211+.48*pow(1.-clamp(incidence,0.,1.),2.);
  return mix(water,image.rgb*vec3(.71,.85,.98),image.a*strength);
}
vec3 lake_color(vec3 camera,vec3 p,vec3 rd,float distance,vec2 uv){
    float h=min(.0,lakeHeight(p.xz));
    float detail=1.-smoothstep(3.,11.,distance*.0015);
    vec3 color;
    vec2 flow=mat2(vec2(.8,.6),vec2(-.6,.8))*p.xz;
    vec3 swell=texture(lake_noise,vec3(flow*vec2(.00112,.00294),.75+wind*.0054)).rgb;
    vec3 ripples=texture(lake_noise,vec3(flow*vec2(.0098,.0211)+wind*vec2(.006,.015)+swell.rg*.3,.32)).rgb;
    vec3 fine=texture(lake_noise,vec3(flow*vec2(.024,.049)+wind*vec2(.019,.023)+ripples.gb*.14,.77)).rgb;
    // Filter waves shorter than their projected footprint. A wide glint
    // preserves their integrated sunlight without a temporal history.
    float far_water=smoothstep(500.,2650.,distance);
    vec2 slope=(swell.xy-.46)*.043+(ripples.xz-.48)*.076*(1.-.53*far_water)
      +(fine.rb-.46)*.084*detail*(1.-.73*far_water);
    vec3 normal=normalize(vec3(slope.x,1.,slope.y));
    vec3 ref=reflect(rd,normal);
    // A long broken path from the sun, soft cloud reflections and clear
    // jade water over the submerged shelf. Filter ripples at grazing angles.
    vec3 under=mix(vec3(.004,.032,.062),vec3(.01,.283,.25),exp(h*.018));
    float openLight;
    vec3 reflection=lakeMirror(camera,p,rd,ref,distance,openLight);
    float fresnel=.093+.78*pow(1.-lake_sat(-rd.y),3.);
    under*=mix(vec3(.83+.41*swell.y),vec3(.24,.12,.22),night);
    color=mix(under,reflection,fresnel);
    float glint=lake_sat(dot(ref,sun));
    float spotlight=pow(glint,mix(2350.,1040.,far_water))*(.33+1.4*fine.r)*(1.-.47*far_water)*openLight,path=pow(glint,185.)*openLight;
    if(night>.5){
      float disk=smoothstep(.9958,.9981,glint)*openLight;
      color+=vec3(.39,.68,1.)*(.063*pow(glint,37.)+.14*path+.55*disk+1.49*spotlight);
    }else color+=vec3(1.12,.74,.341)*(.136*pow(glint,37.)+.38*path+4.11*spotlight);
    float edge=1.-smoothstep(.3,2.+7.*ripples.g,-h);
    color=mix(color,night>.5?vec3(.046,.134,.186):vec3(.41,.59,.56),edge*(.31+.57*ripples.b));

  color=flight_on_lake(color,p.xz,uv,slope,-rd.y,distance);
  vec3 haze=vec3(.116,.223,.385)+vec3(.183,.142,.152)*pow(max(.0,dot(rd,sun)),11.);
  if(night>.5)haze=vec3(.014,.038,.094)+vec3(.015,.021,.048)*pow(lake_sat(dot(rd,sun)),11.);
  float fog=1.-exp(-distance*.000068);
  return mix(color,haze,fog)*mix(vec3(.97,1.047,1.08),vec3(1.),night);
}
