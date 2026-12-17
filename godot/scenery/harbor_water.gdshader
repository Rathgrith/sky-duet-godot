shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Only the port samples the vessel tracks and the reflected skyline.
#include "res://scenery/surface.gdshaderinc"
uniform sampler2D harbor_chart:repeat_enable,filter_linear;
uniform sampler3D detail:repeat_enable,filter_linear;
uniform sampler2D bay_mirror:source_color,filter_linear,repeat_disable;
uniform float mirror_gain=0.;
uniform vec4 routes[2];
uniform vec4 extents[2];
uniform vec4 trails[24];
varying vec3 world_point;
float sat(float x){return clamp(x,0.,1.);}
float lobe(float x,float radius){
  float d=x/radius;
  return 1./(1.+d*d);
}
vec3 passage(int i,vec3 water,vec2 p,float direct,float px,float dist){
  vec4 bounds=extents[i];
  if(any(lessThan(p,bounds.xy))||any(greaterThan(p,bounds.zw)))return water;
  vec4 boat=routes[i];
  float size=i==0?294.:91.12;
  float beam=i==0?.077:.103;
  vec2 v=p-boat.xy;
  vec2 local=vec2(dot(v,boat.zw),dot(v,vec2(-boat.w,boat.z)))/size;
  float side=abs(local.y);
  float bow=.483-local.x;
  // Closest point on the curved propeller track. Before the first
  // segment, continue forward along the hull to join the bow wave.
  float best=1.0e9,run=0.;
  for(int n=0;n<12;n++){
    vec4 path=trails[i*12+n];
    vec2 q=p-path.xy;
    float t=clamp(dot(q,path.zw)/max(.01,dot(path.zw,path.zw)),0.,1.);
    q-=t*path.zw;
    float d2=dot(q,q);
    if(d2<best){best=d2;run=(float(n)+t)*(2.35/12.);}
  }
  float across=sqrt(best)/size;
  float seam=smoothstep(.0,.34,run);
  float astern=mix(-.478-local.x,run,seam);
  float along=.961+astern;
  float crossSea=mix(side,across,seam);
  float fade=(1.-smoothstep(1.03,2.35,astern))*smoothstep(-.04,.052,along);
  if(fade<.001||crossSea>.18+.32*along)return water;
  // Small eddies drift with the water instead of riding the mesh.
  float t=wind;
  vec2 uv=p/size;
  vec3 slow=textureLod(detail,vec3(uv*.256+vec2(.003,-.002)*t,.26+t*.011),0.).rgb;
  vec3 grain=textureLod(detail,vec3(uv*1.07+slow.rb*.146,.61+t*.036),0.).rgb;
  vec3 bubbles=textureLod(detail,vec3(uv*3.41+.13*grain.rg,.27+t*.057),0.).rgb;
  float feather=min(.03,px/size)*.58;
  float noise=(.64*slow.x+.23*grain.b+.13*bubbles.g)-.48;
  float winds=(.53*bubbles.r+.32*grain.g+.15*slow.y);
  float offset=noise*(.022+.093*max(0.,along));
  float r=abs(crossSea+offset);
  float front=max(0.,along);
  float z=r-front*.29;
  float edge=.005+.018*front+feather;
  float lead=lobe(z,edge);
  float stepWave=.036+.044*front;
  float train=lobe(z+stepWave,edge*.58)+.52*lobe(z+stepWave*1.72,edge*.47);
  // The bow branches lose definition when the stern sweeps sideways.
  // Attenuate their overlap under a turn but retain the propeller wash.
  float drift=abs(astern+.478+local.x)+abs(across-side);
  float fan=(lead+.56*train)*fade*(1.-.64*smoothstep(.11,.64,drift));
  float hull=beam*(1.-smoothstep(.247,.49,local.x))*(1.-.29*smoothstep(.411,.508,-local.x));
  float wetted=lobe(side-hull+noise*.028,.016+feather)*smoothstep(-.566,-.39,local.x)*(1.-smoothstep(.449,.51,local.x));
  // White spray decays faster than the two bands of aerated water.
  float width=.026+.095*max(0.,astern);
  float churn=(1.-smoothstep(width*.3,width*1.55,r))*smoothstep(-.046,.054,astern);
  float screws=lobe(r-(.033+.021*astern),width*.49+feather)*smoothstep(-.064,.015,astern);
  float froth=fade*(.54*churn+.69*screws)*exp(-max(0.,astern)*.68);
  float crest=(.68*fan+.79*wetted+froth)*(.38+.82*winds+.47*noise);
  float foam=smoothstep(.136,1.04,crest+(.6*grain.r+.4*bubbles.r-.49)*min(crest,.67)*3.41);
  float dye=fade*sat(churn*.44+screws*.26+fan*.31+wetted*.22);
  float day=1.-night;
  vec3 jade=mix(vec3(.011,.068,.11),vec3(.035,.31,.34),day);
  vec3 white=mix(vec3(.108,.195,.291),vec3(.62,.83,.92)*(.46+.54*direct),day);
  vec3 col=mix(water,jade,dye);
  col=mix(col,white*(.52+.91*winds),foam*.91);
  float amount=1.-smoothstep(3400.,11200.,dist);

  return mix(water,col,amount);
}

void vertex(){
	world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 p=world_point;
	vec3 ray=p-CAMERA_POSITION_WORLD;
	float dist=length(ray);
	vec3 rd=ray/max(.0001,dist);
	float footprint=max(.05,2.*dist/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])));
	float stretch_px=footprint*min(9.,1./max(.001,-rd.y));
	float unresolved=smoothstep(2.5,13.,stretch_px);
	float close=1.-smoothstep(3.,14.,footprint);
	float h=min(0.,(textureLod(harbor_chart,p.xz/34000.+.5,0.).r*255.-35.)*5.6);
	vec3 base=texture(detail,vec3(p.xz*.000317,.63)).rgb;
	float direct=sunlight(p);
	vec3 color;
    vec2 flow=mat2(vec2(.86,.51),vec2(-.51,.86))*p.xz;
    float layer=.16+dot(flow,vec2(.00044,-.00071));
    vec3 waves=texture(detail,vec3(flow*vec2(.00143,.00365)+(base.xy-.5)*.37+wind*vec2(.0009,.003),layer)).rgb;
    waves=mix(waves,vec3(.48),unresolved*.95);
    vec3 ripple=vec3(.5);
    if(close>.01){
      vec2 uv=p.xz*vec2(.0091,.0177)+waves.rb*.36+wind*vec2(.005,.009);
      ripple=mix(ripple,texture(detail,vec3(uv,.77+dot(p.xz,vec2(.00347,-.00183)))).rgb,close);
    }
    float swell=waves.r*.45+waves.b*.3+base.r*.25;
    float grazing=pow(max(.0,1.-abs(rd.y)),4.);
    color=mix(vec3(.004,.026,.062),vec3(.017,.093,.135),.12+swell*.55+grazing*.4);
    float bank=exp(h*(.023+.016*base.r))*(1.-smoothstep(12.,54.,stretch_px));
    color=mix(color,vec3(.019,.187,.156)*(.54+.9*swell),bank);
    color*=(.51+.6*direct+.08*direct)*(1.+(ripple.r-.5)*.29);
{
      float foam=(1.-smoothstep(.2,3.+waves.g*8.,-h))*(1.-smoothstep(2.,12.,stretch_px));
      color=mix(color,vec3(.47,.62,.61)*(.53+.47*direct),foam*(.2+.62*ripple.r));
    }
    float glint=sat(dot(reflect(rd,vec3(0.,1.,0.)),sun));
    float sparkle=mix(smoothstep(.52,.80,waves.y*.31+waves.z*.24+ripple.b*.45),.022,unresolved);
    if(night>.5)color*=vec3(.11,.14,.25);
    // Resolve capillary waves in the foreground only. Sample a reflected
    // sky lobe above the local horizon so low-level passes retain depth
    // even when the sky tile is filled entirely by the sea.
    float nearWater=1.-smoothstep(55.,570.,dist);

    if(nearWater>.001){
      vec2 breeze=flow*vec2(.042,.127)+wind*vec2(-.038,.093)+ripple.rg*.31;
      vec3 wavelet=texture(detail,vec3(breeze,.14+.07*wind)).rgb;
      vec2 slope=(waves.rg-.5)*.096+(ripple.rb-.5)*.143+(wavelet.xy-.5)*.19;
      vec3 bounce=reflect(rd,normalize(vec3(slope.x,1.,slope.y)));
      float view=sat(bounce.y);
      float travel=3200./max(.08,view);
      vec2 q=p.xz+bounce.xz*min(11000.,travel)+deck+vec2(9.,2.)*wind;
      float cloud=textureLod(volume,vec3(q/26000.+.5,(3200.-lift-720.)/5700.),0.).r;
      float veil=mix(.29,smoothstep(.12,.74,cloud),1.-smoothstep(3400.,10800.,travel));
      vec3 reflected=mix(vec3(.053,.135,.243),vec3(.32,.389,.48),veil);
      if(night>.5)reflected=mix(vec3(.008,.019,.061),vec3(.052,.096,.165),veil);
      float rim=.045+.48*pow(1.-view,3.);
      float fleck=pow(sat(dot(sun,bounce)),1160.);
      color=mix(color,reflected,nearWater*rim);
      color+=sunlight_color()*(1.+3.6*direct)*fleck*nearWater;
    }
    if(mirror_gain>.0 && dist<12300.){
      vec2 at=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+vec2(.010,-.036)*(waves.rb-.5+.81*(ripple.rg-.5));
      vec4 sample_mirror=textureLod(bay_mirror,at,0.);
      float reflectance=.23+.38*grazing+.085*night;
      float surface=1.-smoothstep(8800.,12300.,dist);
      float cover=mirror_gain*reflectance*surface*smoothstep(.0,.014,sample_mirror.a)*smoothstep(.0,.13,min(at.y,1.-at.y));
      color=mix(color,sample_mirror.rgb*(.67+.69*waves.g),cover);
    }
    color+=sunlight_color()*(.12+.88*direct)*(pow(glint,39.)*.12+pow(glint,119.)*(.17+5.4*sparkle));
    if(dist<11200.){
      vec3 wake=passage(0,color,p.xz,direct,footprint,dist);
      color=passage(1,wake,p.xz,direct,footprint,dist);
    }
    vec3 mist=marine_haze(rd,dist);
	float offshore=smoothstep(3600.,11000.,dist)*(1.-night)*weather.x;
	vec3 seawater=mix(color,mist,1.-exp(-dist*.000062));
	seawater*=mix(vec3(1.),vec3(.81,1.,1.079),offshore);
	float veil=smoothstep(6900.,13400.,dist)*(1.-smoothstep(1760.,3220.,CAMERA_POSITION_WORLD.y));
	vec3 bay_air=mix(vec3(.155,.145,.217),vec3(.007,.013,.039),night);
	seawater=mix(seawater,bay_air,veil*.57*(1.-smoothstep(18100.,29900.,dist)));
	ALBEDO=seawater;
}
