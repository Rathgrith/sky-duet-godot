shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Generated from src/elite.js and src/crown-livery.js by source/extract.mjs.
uniform vec4 fin;
uniform vec3 deck_fill=vec3(0.);
uniform int crownNo;
uniform bool tempest=false;
uniform bool phoenix=false;
uniform sampler2D tailArt : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D crownCodes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 planePoint;
void vertex(){ planePoint=VERTEX; }
float stripe(float offset,float width,float footprint){
     float aa=max(.001,footprint*.58);
     return (1.-smoothstep(max(.0,width-aa),width+aa,abs(offset)))*min(1.,width*1.75/aa);
   }
void fragment(){
   vec3 radiance=vec3(0.0);
   vec3 pt=planePoint;
   float edge=abs(pt.x);
   vec3 black=vec3(.006,.008,.016);
   vec3 gold=vec3(.97,.56,.145);
   vec3 red=vec3(.57,.016,.024);
   float band=pt.z-.91*edge;
   vec2 st=vec2(edge,pt.z-.83*edge);
   float fine=1.-smoothstep(.053,.38,max(length(dFdx(pt)),length(dFdy(pt))));
   float panels=sin(floor(st.y*.92)*7.+floor(edge*1.27)*.42);
   float facets=sin(floor(edge*1.34+.335*pt.z)*2.32+floor(st.y*1.54)*2.7);
   float chevron=smoothstep(-.5,.45,cos(3.*st.y+1.3*pt.x))*step(.64,facets);
   vec3 paint=mix(vec3(.015,.020,.035),vec3(.094,.113,.149),.23+.24*chevron+.09*panels);
   // Deep-blue satin under the lacquer. Stagger fine panel joins so the
   // long tracking shot reads as metal rather than a checked pattern.
   vec2 tile=st*vec2(.82,1.058);
   tile.y+=.35*mod(floor(tile.x),2.);
   vec2 delta=fract(tile+.5)-.5;
   vec2 seams=abs(delta)/vec2(.82,1.058);
   vec2 aa2=max(vec2(.001),fwidth(st));
   float seam=max(stripe(seams.x,.0105,aa2.x),stripe(seams.y,.009,aa2.y))*fine;
   float glint=max(stripe(delta.x+.019,.006,aa2.x),stripe(delta.y+.021,.004,aa2.y))*fine;
   float pins=stripe(seams.x-.058,.012,aa2.x)*stripe(fract(st.y*6.)-.5,.075,aa2.y*6.)*fine;
   paint*=1.-.82*seam;
   paint+=vec3(.13,.17,.21)*(.24*glint+.52*pins);
   float pix=max(.001,fwidth(edge));
   paint=mix(paint,black,smoothstep(4.69-pix,4.69+pix,edge));
   paint=mix(paint,red,stripe(edge-4.985,.145,pix));
   float piping=max(stripe(edge-4.57,.074,pix),stripe(edge-5.22,.047,pix));
   piping=max(piping,stripe(band+2.4,.043,fwidth(band)));
   float border=stripe(band+2.16,.012,fwidth(band))*smoothstep(.2,1.,edge);
   piping=max(piping,border*.76);
   float plume=max(.0,1.-abs(edge-3.78)*.73);
   float scallop=st.y+1.84-.52*abs(edge-3.45);
   float plumeMark=stripe(scallop,.11*plume,fwidth(scallop));
   plumeMark=max(plumeMark,stripe(scallop-.31,.045*plume,fwidth(scallop)));
   paint=mix(paint,gold*.53,plumeMark);
   paint=mix(paint,gold,piping);
   // A visible grazing reflection traces the silhouette as the squadron
   // turns from the gold horizon into the darker portion of the cloud bank.
   vec3 eyeDir=normalize(VIEW);
   vec3 coatNormal=normalize(NORMAL);
   float facing=abs(dot(coatNormal,eyeDir));
   float grazing=pow(max(0.,1.-facing),3.);
   float shimmer=reflect(-eyeDir,coatNormal).y;
   vec3 gloss=mix(vec3(.16,.265,.49),vec3(.98,.568,.186),smoothstep(-.11,.041,shimmer));
   radiance+=gloss*(.24*grazing+.036)*(.17+.83*exp(-abs(shimmer)*4.6));
   // Positive y maps to the top of the flipped canvas. The raven faces
   // forward on both sides of each fin. Correct the height for cant.
   float swept=step(6.,fin.x);
   if(pt.y>mix(.44,.75,swept)&&pt.z>3.3&&edge>1.42){
     float rise=pt.y-fin.y;
     float centre=fin.x+rise*mix(-.007,.307,swept);
     vec2 mark=vec2(centre-pt.z,rise*mix(1.13,1.09,swept))/fin.z+vec2(.5,.467);
     vec4 crest=texture(tailArt,vec2(mark.x,1.0-mark.y));
     float cap=fin.w-pt.y;
     paint=black;
     if(cap<.118)paint=gold;
     if(cap>.173&&cap<.239)paint=red;
     if(rise<-.405*fin.z&&rise>-.425*fin.z)paint=gold;
     paint=mix(paint,crest.rgb,crest.a);
     radiance+=paint*.31;
   }
if(crownNo>0){
  float rank=float(crownNo);
  vec3 accent=crownNo==1?vec3(1.,.584,.107):crownNo==2?vec3(1.,.086,.055):vec3(.223,.687,.888);
  vec3 face=cross(dFdx(pt),dFdy(pt));
  face*=sign(dot(mat3(VIEW_MATRIX*MODEL_MATRIX)*face,VIEW));
  float lane=edge-5.97-.146*(pt.z-3.5);
  float foot=max(.001,fwidth(lane));
  float gate=1.-smoothstep(5.7,6.51,pt.z);
  float bands=crownNo==1?stripe(lane,.367,foot):
              crownNo==2?stripe(abs(lane)-.278,.17,foot):
              max(stripe(lane,.11,foot),stripe(abs(lane)-.389,.108,foot));
  // Pinstripes close the swept bar ends and echo the original gilt piping.
  float keyline=stripe(abs(lane)-.594,.031,foot)*gate;
  float tip=stripe(edge-7.18,.162,pix)*gate;
  float coat=max(gate*bands,tip);
  float cap=fin.w-pt.y;
  float seamWidth=fwidth(cap);
  if(pt.y>.75&&pt.z>3.3&&edge>1.42){
    coat=stripe(cap-.108,.098,seamWidth);
    keyline=stripe(cap-.228,.018,seamWidth);
  }
  paint=mix(paint,accent,coat);
  paint=mix(paint,gold,keyline);
  piping=max(piping,max(keyline,coat*.64));
  radiance+=accent*coat*.18+gold*keyline*.1;
  // The surface derivatives give the viewer-facing side even on a
  // double-sided triangle. Lettering stays upright on either flank.
  bool nose=pt.z<0.;
  bool finCode=pt.y>.75&&pt.z>5.&&edge>2.75;
  vec2 uvCode;
  if(nose)uvCode=vec2(-sign(face.x)*(pt.z+5.39),.302-pt.y)/vec2(1.34,.67);
  else if(finCode)uvCode=vec2(-sign(face.x)*(pt.z-7.66),1.037-pt.y)/vec2(.692,.346);
  else uvCode=vec2(sign(face.y)*(pt.x-sign(pt.x)*3.647),pt.z-3.62-.119*(edge-3.647))/vec2(1.984,.992);
  vec2 tileCode=vec2(mod(rank-1.,2.),step(2.5,rank));
  vec2 uvSheet=(uvCode+.5+tileCode)*.5;
  vec2 dxCode=dFdx(uvSheet),dyCode=dFdy(uvSheet);
  if(max(abs(uvCode.x),abs(uvCode.y))<.49){
   vec4 glyph=textureGrad(crownCodes,uvSheet,dxCode,dyCode);
   float ink=glyph.a*(1.-smoothstep(.064,.25,max(length(dxCode),length(dyCode))));
   paint=mix(paint,glyph.rgb,ink);
   radiance+=glyph.rgb*ink*.27;
  }
 }

   if(phoenix){
     // Suzaku. Fan the primaries away from the shoulders in the aircraft's
     // local plane. The same marks read right-side-up through a full roll.
     vec3 lacquer=vec3(.70,.010,.025);
     vec3 ruby=vec3(.145,.004,.024);
     vec3 charcoal=vec3(.028,.004,.014);
     vec3 leaf=vec3(1.,.535,.092);
     vec3 gilt=vec3(1.,.87,.42);
     float width=max(.001,max(pix,fwidth(pt.z)));
     float mantle=pt.z-edge*.892+2.64;
     float lead=stripe(mantle,.064,fwidth(mantle));
     float contour=stripe(mantle-.193,.024,fwidth(mantle));
     float flank=smoothstep(.3,1.5,edge-.095*pt.z);
     float under=smoothstep(4.,6.6,edge)+smoothstep(4.,7.,pt.z);
     vec3 base=mix(ruby,lacquer,.35+.62*flank+.03*panels);
     base=mix(base,charcoal,clamp(.63*under,0.,1.));
     float throat=edge-.178*(pt.z+8.3);
     base=mix(base,vec3(.925,.044,.024),.92*stripe(throat,.235,fwidth(throat)));
     base=mix(base,charcoal,smoothstep(.0,.34,throat)*(1.-smoothstep(-4.,-.4,pt.z)));
     float neck=max(stripe(throat-.237,.035,width),stripe(throat+.261,.022,width))*(1.-smoothstep(-2.,3.,pt.z));
     float vane=0.;
     float stem=0.;
     float light=0.;
     // A copper spine and a split gold tip per feather. Widths thin toward
     // the tips and the outermost feather carries the longest streamers.
     for(int i=0;i<5;i++){
       float n=float(i);
       float reach=5.52-.655*n;
       float t=clamp((edge-1.05-.115*n)/reach,0.,1.);
       float arc=sin(t*3.14159);
       float centre=.44+.43*n+(.26+.33*n)*t-.39*arc;
       float slit=mantle-centre;
       float radius=(.21+.041*n)*arc;
       float tapered=clamp(arc*20.,0.,1.);
       float blade=(1.-smoothstep(radius-width*.6,radius+width*.6,abs(slit)))*tapered;
       vane=max(vane,blade);
       float vein=stripe(slit+.058*arc,.019,width);
       float split=stripe(slit-.23*arc,.026,width);
       stem=max(stem,blade*mix(vein,.72*split,smoothstep(.38,.55,t)));
       float gild=stripe(slit+radius,.034+.045*arc,width);
       light=max(light,max(gild*tapered,blade*smoothstep(.64,.92,t)));
     }
     paint=mix(base,vec3(.99,.105,.012),vane);
     paint=mix(paint,leaf,max(light,stem));
     piping=max(lead,contour)*smoothstep(.32,1.,edge);
     piping=max(piping,neck);
     // Flame trails over the tailplanes and a gold spine between the engines.
     float spine=edge-.146*(pt.z+1.8);
     float fork=pt.z-.82*edge-3.50;
     float trail=max(stripe(spine,.082,width),stripe(spine-.17,.026,width));
     trail=max(trail,max(stripe(fork,.12,width),stripe(fork-.31,.042,width))*smoothstep(1.65,2.55,edge));
     piping=max(piping,trail*smoothstep(-.7,.45,pt.z));
     paint=mix(paint,gilt,piping);
     paint*=1.-.60*seam;
     paint+=leaf*(.06*glint+.17*pins);
     radiance+=paint*(.16+.12*vane)+leaf*(.26*light+.30*piping+.17*stem);
     piping=max(piping,max(light,stem));
     if(pt.y>.44&&pt.z>3.3&&edge>1.42){
       // A rising firebird and sun. Mirrored model-space artwork keeps
       // both tail faces independent of atlas resolution and squadron IDs.
       vec2 uv=vec2(fin.x-pt.z,1.13*(pt.y-fin.y))/fin.z;
       float x=abs(uv.x);
       float y=uv.y;
       float w=max(.0008,max(fwidth(x),fwidth(y)));
       float r=length(uv);
       float disk=1.-smoothstep(.365-w,.365+w,r);
       float halo=max(stripe(r-.39,.013,w),stripe(r-.425,.0045,w));
       float pinion=0.;
       for(int j=0;j<3;j++){
         float n=float(j);
         float t=clamp((x-.011)/(.361-.054*n),0.,1.);
         float shape=(.043-.007*n)*sin(3.14159*t);
         float bar=y+.042+.058*n-(.314-.092*n)*t+.03*sin(t*3.14159);
         pinion=max(pinion,(1.-smoothstep(shape-w,shape+w,abs(bar)))*clamp(t*(1.-t)*55.,0.,1.));
       }
       // Curving neck, hooked beak and crown plume facing the nose.
       float neckline=.044*smoothstep(.014,.141,y);
       float necksize=.072-.043*smoothstep(-.056,.083,y);
       float neckband=stripe(uv.x-neckline,necksize,w)*smoothstep(-.22,-.104,y)*(1.-smoothstep(.125,.153,y));
       float head=1.-smoothstep(.052-w,.052+w,length(uv-vec2(.048,.137)));
       float beak=clamp(1.-length(vec2(uv.x-.134,(y-.124)*.38))*11.,0.,1.);
       head=max(head,stripe(y-.12+.29*(uv.x-.119),.039*beak,w)*smoothstep(.027,.077,uv.x));
       float curl=clamp((.05-uv.x)*5.4,0.,1.);
       float crown=stripe(y-.172-.084*curl+.032*sin(3.14159*curl),.028*sin(3.14159*curl),w);
       float plumeT=clamp((-y-.073)*3.34,.0,1.);
       float arcT=sin(plumeT*3.14159);
       float quill=stripe(x-(.044+.164*plumeT-.031*arcT),.034*arcT,w);
       float fan=max(quill,stripe(x,.039*arcT,w));
       float crest=clamp(max(max(pinion,neckband),max(fan,max(crown,head))),.0,1.);
       float cap=fin.w-pt.y;
       float trim=max(stripe(cap-.075,.077,width),stripe(cap-.207,.017,width));
       paint=mix(charcoal,ruby,smoothstep(-.45,.51,y));
       paint=mix(paint,lacquer,disk);
       paint=mix(paint,leaf,max(trim,halo));
       paint=mix(paint,gilt,crest);
       paint=mix(paint,ruby,1.-smoothstep(.009,.009+w,length(uv-vec2(.061,.15))));
       radiance=paint*.32+leaf*.22*(crest+halo);
       piping=max(halo,crest);
     }
   }

   // Each canopy has its own sill and taper. The low amber horizon
   // reflected in the glass moves with the camera, while the frame and
   // the forward windscreen seam stay attached to the airframe.
   float along=(pt.z+mix(5.12,5.86,swept))/mix(1.67,1.38,swept);
   float sill=mix(.58,1.018,swept)+.073*along;
   float rim=max(length(vec2(edge/.46,along))-1.,(sill-pt.y)*2.7);
   float aa=clamp(.57*fwidth(rim),.001,.55);
   float glass=(1.-smoothstep(-.09-aa,-.09+aa,rim))*
               (1.-stripe(along+.425,.032,fwidth(along)));
   float outline=1.-smoothstep(-aa,aa,rim);
   paint=mix(paint,black,outline);
   paint=mix(paint,vec3(.81,.52,.19),stripe(rim+.045,.029,aa));
   if(glass>.001){
     vec3 eye=normalize(VIEW);
     vec3 n=normalize(NORMAL);
     float sky=reflect(-eye,n).y;
     float fresnel=1.-clamp(abs(dot(n,eye)),.0,1.);
     vec3 reflection=mix(vec3(.033,.063,.098),vec3(.74,.336,.061),smoothstep(-.03,.12,sky));
     reflection=mix(reflection,vec3(.21,.138,.106),smoothstep(.18,.86,sky));
     reflection+=vec3(1.,.77,.48)*(.82*exp(-abs(sky-.082)*22.)+.31*pow(fresnel,4.));
     paint=mix(paint,reflection,glass);
     radiance+=reflection*(.39*glass);
   }
   if(tempest && edge>1.4){
     float zig=band+1.5+clamp((edge-4.)*3.,-.67,.67);
     float streak=stripe(zig,.255,fwidth(zig));
     float rail=stripe(zig-.43,.049,fwidth(zig));
     float mask=clamp(streak+rail*1.4,0.,1.)*smoothstep(1.4,2.2,edge);
     paint=mix(paint,vec3(.155,.083,.33),step(.1,edge)*.32);
     paint=mix(paint,vec3(.64,.48,1.),mask);
     radiance+=vec3(.31,.16,.96)*mask;
   }
   if(pt.y<-.33)paint*=.62;

   ALBEDO=OUTPUT_IS_SRGB?sqrt(max(paint, vec3(0.0))):paint;
   EMISSION=radiance+min(paint,vec3(.15))*deck_fill;
   ROUGHNESS=mix(.385+.061*panels+.14*seam-.11*piping,.17,glass);
   METALLIC=mix(.46+.35*piping,.69,glass);
}
