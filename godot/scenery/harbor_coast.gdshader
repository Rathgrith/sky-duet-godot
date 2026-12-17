shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://scenery/surface.gdshaderinc"
uniform sampler2D coast:filter_linear,repeat_enable;
uniform sampler3D detail:filter_linear,repeat_enable;
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 uv=p.xz/34000.+.5;
	float h=textureLod(coast,uv,0.).r;
	// Suppress far subpixel sawteeth without changing the navigable rim.
	float distant=smoothstep(6300.,11100.,distance(CAMERA_POSITION_WORLD.xz,p.xz));
	if(distant>.0 && h>35./255.){
		float s=1.85/1024.;
		float mean=textureLod(coast,uv+vec2(s,s),0.).r+textureLod(coast,uv+vec2(-s,s),0.).r
			+textureLod(coast,uv+vec2(s,-s),0.).r+textureLod(coast,uv-vec2(s),0.).r;
		h=mix(h,.25*mean,.78*distant);
	}
	p.y=(h*255.-35.)*5.6;
	VERTEX.y=p.y;
}
vec3 seed3(vec2 cell){
  vec3 k=fract(cell.xyx*vec3(.1031,.1030,.0973));
  k+=dot(k,k.yzx+33.33);
  return fract((k.xxy+k.yzz)*k.zyx);
}
vec3 settlement(vec2 point,float height,float flatness,float footprint){
  float valley=(1.-smoothstep(52.,327.,height))*smoothstep(1.,13.,height)*smoothstep(.71,.96,flatness);
  if(valley<.001)return vec3(0.);
  vec2 cell=mat2(vec2(.96,-.28),vec2(.28,.96))*point;
  vec3 fold=textureLod(detail,vec3(cell*.00019,.51),0.).rgb;
  vec2 grid=(cell+fold.gb*132.)/46.;
  float city=smoothstep(.29,.69,fold.r+.45*fold.g-.22);
  vec3 seed=seed3(floor(grid));
  float road=1.-smoothstep(0.,.139,abs(fract(grid.x*.15625+fold.b)-.5));
  vec2 bulb=fract(grid)-.5+(seed.rg-.5)*.68;
  float k=min(.48,footprint*.013);
  float variance=.0039+k*k;
  float dots=exp(-dot(bulb,bulb)/variance)*.0039/variance;
  dots=mix(dots,.011,smoothstep(21.,71.,footprint));
  float lum=(road+.12+smoothstep(.29,.62,seed.z))*(dots+.0016);
  return mix(vec3(4.7,1.76,.43),vec3(1.52,2.51,3.),smoothstep(.76,.99,seed.y))*valley*city*lum;
}

float sat(float value){return clamp(value,0.,1.);}
// Follow the same height samples as the visible ridges. A widening
// penumbra keeps the low sun from drawing bands on distant slopes.
float islandShelfShadow(vec2 pos,float h,float reach){
  vec2 uv=(pos+sun.xz*reach)/34000.+.5;
  float shelf=(textureLod(coast,uv,0.).r-35./255.)*1428.;
  float spread=4.+reach*.119;
  return smoothstep(-spread,spread,h+sun.y*reach-shelf);
}

vec3 islandLand(vec3 eye,vec3 point,vec4 terrain,float h,vec3 base,float close,float footprint,float direct,float skyLight,vec3 sunColor){
  vec2 lateral=terrain.gb*2.-1.;
  vec3 n=normalize(vec3(lateral.x,sqrt(max(.001,1.-dot(lateral,lateral))),lateral.y));
  float slope=1.-n.y;
  float pitch=abs(dot(n,normalize(eye-point)));
  float pixel=footprint*inversesqrt(.13+.87*pitch);
  float trees=close*(1.-smoothstep(1.4,6.7,pixel));
  float leaves=1.-smoothstep(.24,1.32,pixel);

  // Broad patches of cedar and lighter crowns break at the same exposed
  // spurs as the rock. Use solid coordinates so the cliff faces keep
  // their texture when seen side on.
  vec4 patchNoise=textureLod(detail,point*.00218+base*.35,0.);
  vec4 folds=textureLod(detail,point*.0062+patchNoise.agr*.17,0.);
  vec4 tuft=vec4(0.);
  float rim=0.;
  if(trees>.001){
    vec3 uv=point*.0178+(folds.agr-.5)*.091;
    vec4 branch=textureLod(detail,uv,0.);
    tuft=(branch-vec4(.5,.46,.46,.5))*trees;
    float lit=textureLod(detail,uv+.043*sun,0.).g;
    rim=trees*clamp((branch.g-lit)*2.85,-.52,.52);
    if(leaves>.001){
      vec4 fine=textureLod(detail,point*.067+branch.gbr*.14,0.);
      tuft+=leaves*(fine-vec4(.5,.46,.46,.5))*.52;
    }
  }
  float canopy=sat(.51+tuft.g*1.92+tuft.b*.64+rim*.58);
  float species=smoothstep(.24,.75,.36*base.r+.37*patchNoise.g+.27*folds.r+.21*tuft.a);
  vec3 wood=mix(vec3(.012,.048,.041),vec3(.116,.185,.056),species);
  wood*=.49+.93*canopy+.29*tuft.r;

  // Long, gently folded beds of stone under a broken line of scrub.
  float escarpment=slope+.34*(folds.g-.46)+.29*(patchNoise.r-.5)+.18*tuft.r;
  float rock=smoothstep(.16,.41,escarpment);
  vec3 beds=point*vec3(.0037,.022,.0037)+.14*patchNoise.brg+.057*folds.rag;
  float strata=(textureLod(detail,beds,0.).r-.5)*close;
  float mineral=sat(.28*patchNoise.r+.47*folds.b+.25*base.b+.19*tuft.a);
  vec3 basalt=mix(vec3(.042,.049,.072),vec3(.318,.262,.196),mineral);
  basalt*=max(.32,.97+.77*strata+.56*tuft.g+.39*tuft.r);
  vec3 albedo=mix(wood,basalt,rock);

  // Wet sand at the waterline, dry sand higher up. Only the shallow
  // beaches open into a pale strip. Dark rocks reach the surf on capes.
  float shore=h+6.*tuft.r;
  float beach=(1.-smoothstep(4.,15.+12.*folds.r,shore))*(1.-smoothstep(.04,.26,escarpment));
  vec3 sand=mix(vec3(.137,.101,.076),vec3(.48,.39,.235),smoothstep(.1,4.2,shore));
  albedo=mix(albedo,sand*(.82+.33*folds.g+.21*tuft.b),beach);
  float snow=smoothstep(758.,973.,h+245.*(n.y-.76)+167.*(folds.r-.5)+94.*tuft.g);
  albedo=mix(albedo,vec3(.604,.69,.817)*(.90+.23*folds.a),snow);

  float light=min(islandShelfShadow(point.xz,h,83.),islandShelfShadow(point.xz,h,262.));
  light=min(light,islandShelfShadow(point.xz,h,829.));
  // The browser resolves multiple jittered samples per frame history.
  // Below a pixel, retain the regional rock colour and suppress the
  // high-frequency normal, which otherwise flashes during a turn.
  float far_slope=smoothstep(3.,14.,footprint);
  vec3 normal=normalize(n+.29*(1.-far_slope)*(folds.arg-.5)+.48*tuft.arb);
  albedo=mix(albedo,mix(vec3(.046,.093,.054),vec3(.158,.143,.131),rock),far_slope*.48*(1.-snow)*(1.-beach));
  float foliage=(1.-beach)*(1.-snow)*(1.-rock);
  float exposure=.47+.99*terrain.a;
  float diffuse=max(0.,dot(normal,sun)+rim*.39*foliage);
  vec3 ambient=vec3(.36,.48,.67)*(.59+.41*skyLight)*(.72+.28*n.y);
  vec3 beam=sunColor*(.56+2.64*direct)*(.17+.83*light);
  vec3 color=albedo*(ambient+beam*diffuse)*exposure;
  color+=beam*vec3(.055,.047,.012)*foliage*canopy*max(.0,rim);
  if(night>.5){
    color*=vec3(.048,.092,.164);
    color+=settlement(point.xz,h,n.y,footprint)*smoothstep(340.,1030.,length(eye-point))*smoothstep(.19,1.04,pitch);
  }
  return color;
}

void fragment(){
	// The chart has a whole band of vertices quantized to zero. Give
	// their surface exclusively to the ocean to avoid coplanar flicker.
	if(p.y<.12)discard;
	vec4 terrain=textureLod(coast,p.xz/34000.+.5,0.);
	vec3 ray=p-CAMERA_POSITION_WORLD;
	float d=length(ray);
	// As in sky.glsl, use the projected pixel at this range. Screen
	// derivatives of the world position explode along a grazing ridge.
	float footprint=max(.1,2.*d/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])));
	float close=1.-smoothstep(3.,14.,footprint);
	vec3 base=textureLod(detail,vec3(p.xz*.000317,.63),0.).rgb;
	vec3 air=p+vec3(deck.x,-lift,deck.y)+vec3(9.,0.,2.)*wind;
	air+=sun*max(0.,(810.-air.y)/sun.y);
	vec3 field=textureLod(volume,vec3(air.xz/26000.+.5,clamp((air.y-720.)/5700.,.008,.992)),0.).rgb;
	vec3 key=weather.x*vec3(1.,.85,.64)+weather.y*vec3(1.,.6,.4)+weather.z*vec3(.45,.57,.83)+weather.w*vec3(1.24,.85,.46);
	key=mix(key,vec3(.39,.68,1.),night);
	vec3 color=islandLand(CAMERA_POSITION_WORLD,p,terrain,max(.1,p.y),base,close,footprint,field.g,field.b,key);
	vec3 mist=marine_haze(ray/d,d);
	// Let the land recede into the offshore mist before the wrap seam.
	float relief=1.-smoothstep(12700.,23700.,d);
	vec3 land=mix(mist,color,relief*exp(-d*.000062));
	// The coast renders at full resolution in the native colour pipeline.
	// Recover the blue scattered light along long grazing rays.
	float offshore=smoothstep(3600.,11000.,d)*(1.-night)*weather.x;
	land*=mix(vec3(1.),vec3(.81,1.,1.079),offshore);
	float shelf=smoothstep(7400.,11550.,d)*(1.-smoothstep(1760.,3220.,CAMERA_POSITION_WORLD.y));
	// The far divide spans only the northern half of the bay. Open
	// ocean to the south receives marine haze, not mountain fog.
	float divide=smoothstep(-.17,.23,dot(ray.xz/d,vec2(-.238,-.971)));
	float pool=p.y+145.*(base.r-.5)+93.*(base.g-.5);
	float fogbank=smoothstep(10100.,13000.,d)*(1.-smoothstep(80.,880.,pool))*divide;
	vec3 headland=mix(vec3(.186,.157,.221),vec3(.009,.016,.042),night);
	vec3 valley=mix(vec3(.313,.302,.365),vec3(.016,.027,.061),night);
	land=mix(land,headland,shelf*mix(.34,.68,divide));
	ALBEDO=mix(land,valley,fogbank*shelf*mix(.78,.48,night));
}
