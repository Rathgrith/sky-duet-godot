// World-space equal-area stars and moving atmospheric sheets.
uniform float moment;
uniform float pixel_angle=.0015;
vec3 tint(vec3 morning,vec3 red,vec3 storm,vec3 gold){
	return weather.x*morning+weather.y*red+weather.z*storm+weather.w*gold;
}
vec3 seed3(vec2 cell){
  vec3 k=fract(cell.xyx*vec3(.1031,.1030,.0973));
  k+=dot(k,k.yzx+33.33);
  return fract((k.xxy+k.yzz)*k.zyx);
}
// Equal-area hemispherical projection. Integrate each point's energy over
// the pixel footprint: a banking camera must not sparkle at cell boundaries.
vec3 stellar(vec2 p,float scale,float footprint,float probability){
  vec2 grid=p*scale;
  vec3 seed=seed3(floor(grid));
  vec2 delta=fract(grid)-.19-.62*seed.xy;
  float size=seed.z*seed.z;
  float sigma=scale*(.00027+.00053*size);
  float blur=min(.115,footprint*scale*.36);
  float variance=blur*blur+sigma*sigma;
  float d=dot(delta,delta)/variance;
  float lum=(.123+1.49*size*size)*sigma*sigma/variance;
  float core=exp(-.61*d)+.046*exp(-.068*d);
  float mask=smoothstep(1.-probability,1.,fract(seed.y*27.1));
  return mix(vec3(.41,.65,1.),vec3(1.,.79,.62),seed.x)*core*lum*mask;
}
vec3 galaxy(vec3 v){
  vec3 dust=textureLod(detail,v*.69,0.).rgb;
  float belt=dot(v,normalize(vec3(.37,.74,.464)))+.15*(dust.x-.5);
  float arm=exp(-belt*belt*32.);
  vec3 cloud=textureLod(detail,v*2.64+dust*.14,0.).rgb;
  float core=smoothstep(.85,1.54,dust.r+.82*cloud.g+.26*cloud.x);
  float cloudlet=textureLod(detail,v*12.49+cloud*.12,0.).g;
  float rift=1.-.83*exp(-440.*pow(abs(belt+.057*(cloud.g-.5)),2.));
  float glow=(.14+.54*dust.b+.81*core+.68*cloudlet)*rift;
  float pix=pixel_angle;
  vec2 s=v.xz*inversesqrt(1.+max(0.,v.y));
  vec3 points=stellar(s+1.08,33.,pix,.135)+.41*stellar(s+2.19,82.,pix,.28);
  if(pixel_angle<.0032)points+=stellar(s+3.62,147.,pix,.45)*(.085+.24*arm);
  vec3 dustColor=mix(vec3(.005,.009,.031),vec3(.036,.017,.047),core);
  return dustColor*glow*arm+points*(.62+.48*arm);
}
// Two high curtains, sampled on concentric upper-atmosphere shells. Wind
// slides their folds across the sky while beams keep a vertical tangent.
vec3 aurora(vec3 ray){
  vec2 pole=ray.xz*inversesqrt(max(.001,dot(ray.xz,ray.xz)));
  float t=moment*.012;
  vec3 warp=textureLod(detail,vec3(.37*pole,t*.21),0.).rgb;
  float lat=ray.y-.064*warp.r+.037*warp.b;
  float crest_height=.21-.16*pole.x+.057*sin(6.71*pole.x+3.65*pole.y+t);
  float height=lat-crest_height;
  if(height<-.155||height>.62)return vec3(0.);
  vec3 folds=textureLod(detail,vec3(pole*1.46+vec2(t*.19,.13*lat),t*.31),0.).rgb;
  float offset=.096*(folds.x-.5)+.061*(warp.y-.4);
  float beam=textureLod(detail,vec3(pole*10.7+offset*.91+vec2(t*.83,lat*.32),.47),0.).g;
  float fine=textureLod(detail,vec3(pole*22.+vec2(t*.27,lat*.091),.88),0.).r;
  float sheet=height-offset;
  float farSheet=height+.061-.054*warp.r+.109*folds.y;
  float glow=smoothstep(-.025,.012,sheet)*exp(-max(0.,sheet)*12.);
  glow+=.58*smoothstep(-.014,.017,farSheet)*exp(-max(0.,farSheet)*18.);
  float band=exp(-24.*abs(sheet+.017))+.39*exp(-13.*abs(farSheet+.023));
  float veil=glow*(.18+1.12*beam*beam+.37*fine)+band*.16;
  vec3 low=tint(vec3(.011,.155,.149),vec3(.188,.022,.139),vec3(.016,.061,.156),vec3(.092,.19,.162));
  vec3 high=tint(vec3(.047,.035,.169),vec3(.114,.037,.209),vec3(.037,.044,.18),vec3(.157,.042,.144));
  float strength=smoothstep(.12,.88,warp.g+.34*folds.b);
  return mix(low,high,smoothstep(.002,.126,sheet))*veil*(.19+.84*strength)
     *smoothstep(.01,.097,ray.y)*(1.-smoothstep(.65,.86,ray.y));
}

vec3 nocturne(vec3 rd,float mu,vec2 position_xz){
  vec3 horizon=tint(vec3(.022,.067,.132),vec3(.129,.023,.091),vec3(.015,.037,.076),vec3(.108,.054,.121));
  float h=max(0.,rd.y);
  vec3 sky=vec3(.0018,.0042,.017)+horizon*exp(-h*6.6)+vec3(.001,.004,.018)*pow(1.-h,2.);
  float visible=smoothstep(.012,.138,h);
  if(visible>0.){
    sky+=galaxy(rd)*visible+aurora(rd);
    // A direction-domain veil has a bounded footprint close to the horizon.
    vec3 p=rd*vec3(.56,1.72,.71)+vec3(position_xz*.000008,.19)+moment*.00034;
    float mist=textureLod(detail,p,0.).r;
    float plume=textureLod(detail,p*vec3(1.2,2.7,1.6)+.122*mist,0.).g;
    sky+=vec3(.012,.018,.045)*visible*smoothstep(.96,1.51,mist+.78*plume);
  }
  // The main directional light, the silver lining bake and this disk share
  // one axis, including the reflection underneath the cloud layer.
  float dist=sqrt(max(0.,2.-2.*mu));
  vec3 ice=mix(vec3(.56,.78,1.),vec3(1.,.63,.72),weather.y*.85+weather.w*.49);
  float radius=.075;
  float edge=max(0.,dist-radius);
  vec3 halo=ice*(.038*exp(-3.96*edge)+.094*exp(-18.*edge)+.125*exp(-114.*edge));
  halo+=vec3(.007,.012,.024)*exp(-1900.*(dist-.213)*(dist-.213));
  if(dist<radius+.01){
    vec3 right=normalize(cross(sun,vec3(0.,1.,0.)));
    vec2 proj=vec2(dot(rd,right),dot(rd,cross(right,sun)))/radius;
    float limb=sqrt(clamp(1.-dot(proj,proj),0.,1.));
    float aa=(.5*pixel_angle);
    float map=textureLod(moon_map,.5+.5*vec2(proj.x,-proj.y),clamp(log2(512.*aa/radius),0.,8.)).r;
    vec3 moon=mix(ice,vec3(1.),.32)*(.21+1.83*map*map)*(.66+.34*limb);
    return mix(sky+halo,moon,smoothstep(-aa,aa,radius-dist));
  }
  return sky+halo;
}
