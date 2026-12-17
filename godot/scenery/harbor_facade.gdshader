shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Native port of bay.frag.glsl and BayView's orthographic sun pass.
// One district batch carries original physical lot coordinates and seeds,
// the crossing members, and the metre coordinates along both quay walls.
uniform sampler2D lots : filter_nearest,repeat_disable;
uniform sampler2D silhouettes : filter_nearest,repeat_disable;
uniform sampler3D clouds : filter_linear,repeat_enable;
uniform float night;
uniform float quay_time;
uniform bool harbor=true;
varying vec3 w;
varying vec3 local;
varying vec4 volume;
varying vec4 span;
varying float kind_lot;

vec4 entry(int i,int row){
 return texelFetch(lots,ivec2(i%2048,row+i/2048),0);
}

void vertex(){
 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 local=vec3(0.);
 volume=vec4(0.);
 span=vec4(0.);
 kind_lot=-1.;
 // Only bay.res is at the world origin. The wheel and the two hulls
 // share this shader but have their own moving origins and index ranges.
 if(dot(MODEL_MATRIX[3].xyz,MODEL_MATRIX[3].xyz)<.0001){
  if(COLOR.a>.35 && COLOR.a<.82 && VERTEX_ID>=19944 && VERTEX_ID<105288){
   int lot=(VERTEX_ID-19944)/24;
   vec4 pivot=entry(lot,0);
   volume=entry(lot,2);
   kind_lot=floor(pivot.w);
   float s=fract(pivot.w),c=sqrt(1.-s*s);
   local=w-pivot.xyz;
   local.xz=mat2(vec2(c,s),vec2(-s,c))*local.xz;
   local+=.5*volume.xyz;
  }else if(VERTEX_ID<7944){
   span=entry(VERTEX_ID,4);
  }else if(VERTEX_ID>=122372 && VERTEX_ID<170902){
   span=entry(VERTEX_ID-122372,8);
  }
 }
}

float sample_sun(vec2 uv){
 return dot(textureLod(silhouettes,uv,0.).rg,vec2(256.,1.)/257.);
}
float shade(vec3 p,vec3 sun){
 vec3 delta=p-vec3(0.,0.,-4600.);
 vec3 east=normalize(vec3(sun.z,0.,-sun.x));
 vec3 up=cross(sun,east);
 vec2 t=(vec2(dot(delta,east),dot(delta,up))+vec2(5500.,1500.))/vec2(11000.,3350.);
 if(max(abs(t.x-.5),abs(t.y-.5))>.496)return 1.;
 float d=(8000.-dot(sun,delta))/16000.-.00037;
 vec4 depth=vec4(sample_sun(t+vec2(-.00023,-.00023)),
                 sample_sun(t+vec2(-.00023,.00023)),
                 sample_sun(t+vec2(.00023,-.00023)),
                 sample_sun(t+vec2(.00023,.00023)));
 return dot(smoothstep(vec4(d-.00027),vec4(d+.00016),depth),vec4(.25));
}

float hash(vec2 p){
 vec3 h=fract(p.xyx*.1031);
 h+=dot(h,h.yzx+33.33);
 return fract((h.x+h.y)*h.z);
}
float bar(float d,float width,float px){
 return (1.-smoothstep(max(0.,width-px),width+px,d))*min(1.,(width+.4)/px);
}

float joint(float u,float pitch){
 return abs(fract(u/pitch+.5)-.5)*pitch;
}
// Filter the paint in metres. Fade fine stripes before whole cells fall
// inside a pixel, especially when viewing down the axis of the bridge.
float bandAt(float d,float width,float aa){
 return (1.-smoothstep(max(0.,width-aa),width+aa,d))*min(1.,width/aa);
}

// The long faces of the islands and the baked, angled harbour walls use
// the same metre grid. Measure the footprint separately along each axis:
// on a low pass the coping stays sharp long after the piles merge.
void quayWall(vec2 shore,out vec3 c,out vec3 emit,out float gloss){
 float u=shore.x,len=abs(shore.y),y=w.y;
 float ax=clamp(fwidth(u)*.56,.035,32.),ay=clamp(fwidth(y)*.56,.035,18.);
 float freight=step(0.,-shore.y);
 vec3 steel=vec3(.036,.073,.095),rubber=vec3(.015,.025,.035);
 vec3 chalk=vec3(.66,.694,.69),amber=vec3(1.,.436,.071);
 vec3 guide=mix(vec3(.124,.655,.87),amber,freight);
 float wet=1.-smoothstep(1.7,4.8,y);
 float end=min(u,len-u);
 gloss=.13*wet;
 emit=vec3(0.);
 if(len<10.){
   // Projecting shock pads on the cargo berths.
   float lip=bandAt(abs(end-.55),.36,ax);
   float collar=bandAt(abs(y-15.6),1.44,ay);
   float hatch=bandAt(joint(u-y,3.),.73,ax+ay);
   c=rubber*(.74+.49*smoothstep(.3,1.3,end))+lip*steel;
   c=mix(c,mix(steel,amber,hatch),collar);
   c+=bandAt(abs(y-6.),.39,ay)*steel;
   emit=night*amber*hatch*collar*.17;
   return;
 }
 float pitch=len/max(1.,floor(len/mix(26.,22.,freight)+.5));
 float panel=floor(u/pitch),dx=(fract(u/pitch)-.5)*pitch;
 float edge=pitch*.5-abs(dx),corner=bandAt(end,4.2,ax);
 float rib=bandAt(edge,1.38,ax),fade=1.-smoothstep(.42,3.1,ax);
 float age=hash(vec2(panel,len));
 float salt=hash(vec2(floor(u*.81),len))-.5;
 float seam=bandAt(joint(y-3.1,4.9),.076,ay);
 float jointV=bandAt(joint(u,pitch*.5),.105,ax);
 float block=hash(vec2(floor(2.*u/pitch),floor((y-3.1)/4.9)));
 // Cast concrete, narrow drips under a drain and a dark tidal apron.
 float bleed=bandAt(abs(dx+5.+salt*.43*fade),1.19,ax)*smoothstep(6.+age*4.,12.,y);
 c=mix(vec3(.241,.268,.276),vec3(.158,.187,.205),freight);
 c*=.86+.17*age+.108*block+.064*salt*fade-.18*bleed-.35*seam-.33*jointV;
 c*=.69+.31*smoothstep(1.,2.68,edge);
 c=mix(c,vec3(.079,.134,.141),wet*.88);
 c*=.6+.4*smoothstep(0.,2.3+salt*.78*fade,y);
 float scupper=bandAt(abs(dx+5.),1.43,ax)*bandAt(abs(y-11.7),.42,ay);
 c=mix(c,rubber,scupper);
 // Recessed service gallery with brackets and a line of louvers.
 float recess=bandAt(abs(y-14.43),1.74,ay);
 float web=bandAt(joint(dx,pitch*.25),.18,ax);
 float grate=bandAt(joint(y,.67),.117,ay);
 vec3 vent=steel*(.62+.46*grate)+web*vec3(.093,.111,.121);
 c*=1.-.47*smoothstep(10.7,13.3,y);
 c=mix(c,vent,recess);
 c=mix(c,vec3(.274,.31,.317),rib);
 c*=1.-.58*bandAt(abs(edge-1.22),.17,ax);
 c+=vec3(.119,.137,.141)*bandAt(abs(y-12.7),.22,ay);
 // Alternate the rubber strips with recessed ladder wells. Keep cargo
 // fronts clear where separate full-height pads already project.
 float ladder=1.-step(.5,mod(panel,4.));
 float well=bandAt(abs(dx-5.),1.15,ax)*bandAt(abs(y-8.),7.8,ay)*ladder;
 float bars=max(bandAt(abs(abs(dx-5.)-.85),.114,ax),bandAt(joint(y,1.13),.1,ay));
 c=mix(c,mix(steel,chalk,bars),well);
 float pad=bandAt(edge,1.04,ax)*bandAt(abs(y-6.1),6.04,ay)*(1.-freight);
 c=mix(c,rubber+bandAt(abs(y-10.8),.49,ay)*amber*.72,pad);
 float danger=bandAt(joint(end+y,3.6),.93,ax+ay);
 c=mix(c,mix(steel,amber,danger),corner*bandAt(abs(y-10.1),3.4,ay));
 // Pale coping, inset lane and alternating work / navigation lamps.
 float cap=smoothstep(16.05-ay,16.29+ay,y);
 float line=bandAt(abs(y-17.34),.39,ay);
 c=mix(c,chalk*(.9-.28*jointV+.08*age),cap);
 c=mix(c,mix(steel,guide,max(corner,rib)),line);
 float beacon=max(bandAt(abs(dx),1.57,ax),bandAt(abs(end-2.2),1.61,ax));
 vec3 lamp=mix(vec3(1.,.58,.24),guide,max(corner,step(.65,age)));
 float bulb=beacon*bandAt(abs(y-14.77),.39,ay);
 float glow=bandAt(abs(y-13.85),3.1,ay)*bandAt(abs(dx),5.1,ax);
 c=mix(c,lamp,bulb);
 emit=lamp*bulb*(.44+night*2.84)+night*(lamp*glow*.112+guide*line*(.065+.3*rib));
}

void fragment(){
 vec3 sun=normalize(vec3(.381,.247,-.892));
 vec3 pigment=COLOR.rgb*COLOR.rgb;
 vec3 delta=w-CAMERA_POSITION_WORLD;
 float depth=length(delta);
 float fade_port=smoothstep(23500.,26000.,length(CAMERA_POSITION_WORLD.xz-vec2(0.,-4600.)));
 if(!harbor || w.y<0. || (fade_port>0. && hash(FRAGCOORD.xy)<fade_port))discard;
 vec3 ray=delta/depth;
 float px=clamp(depth*.00067,.55,19.);
 vec3 c=pigment,emit=vec3(0.);
 vec3 n=normalize(cross(dFdy(w),dFdx(w)));
 if(dot(n,ray)>0.)n=-n;
 vec3 view=reflect(ray,n);
 float light=max(0.,dot(n,sun)),gloss=0.,ao=1.;
 vec3 amber=vec3(1.,.46,.127),ice=vec3(.29,.78,1.);
 if(COLOR.a>.82){
  float bulb=smoothstep(.12,.48,max(pigment.r,max(pigment.g,pigment.b)));
  c=pigment*mix(mix(1.09,.12,night),mix(.52,1.64,night),bulb);
 }else{
 if(kind_lot>=0.){
  vec3 size=volume.xyz,face=n;
  float material=kind_lot,seed=volume.w;

 if(material<1.5){
   // Wall and roof patterns use the local building coordinates, including
   // setbacks and the glass towers turned away from the street grid.
   if(n.y<.5){
     float horizontal=abs(n.x)>.65?local.z:local.x;
     vec2 q=vec2(horizontal,local.y);
     vec2 panes=q/vec2(5.4,4.85);
     vec2 tile=fract(panes)-.5;
     // The browser jitters the bay buffer over multiple frames. Here
     // integrate subpixel panes in metres before they reach one pixel.
     float footprint=max(px,length(fwidth(q))*.55);
     float fade=1.-smoothstep(1.1,6.7,footprint);
     float glass=material>.5?.84:.51;
     float pane=mix(glass,(1.-smoothstep(.34,.49,abs(tile.y)+.17*(1.-material)))*
       (1.-smoothstep(.35,.5,abs(tile.x)+.1*(1.-material))),fade);
     float section=hash(floor(panes/vec2(2.,1.))+173.*seed);
     float band=hash(vec2(floor(panes.y),seed*228.));
     float vertical=bar(abs(fract(horizontal/27.)-.5)*27.,1.1,px);
     float top=bar(size.y-local.y,3.,px);
     float skyline=.28+.72*smoothstep(-.61,.69,view.y);
     vec3 tint=mix(vec3(.019,.067,.131),vec3(.29,.50,.69),skyline);
     float glow=pow(max(0.,dot(view,sun)),14.);
     c=mix(c,tint*(.57+.51*seed+.25*section)*(.68+.34*band),pane*.88);
     c*=.82+.18*band;
     c=mix(c,vec3(.49,.54,.58),(.43*vertical+.37*top)*material);
     gloss=pane*(.17+1.8*glow);
     ao=.56+.44*smoothstep(1.,90.,local.y);
     if(night>.5){
       float warm=hash(vec2(seed,41.));
       vec3 bulb=mix(vec3(1.,.52,.2),vec3(.34,.62,1.),step(.4,warm));
       float lum=smoothstep(.67,.96,section+.27*(band-.4));
       float windows=mix(.19,lum,1.-smoothstep(2.,9.,footprint));
       emit+=bulb*pane*windows*(.46+.83*seed);
       emit+=mix(ice,vec3(1.,.11,.16),step(.81,seed))*material*top*step(.42,seed)*.86;
       emit+=vec3(.08,.42,.93)*vertical*step(.82,seed)*material*.6;
     }
   }else{
     vec2 border=min(local.xz,size.xz-local.xz);
     float rim=bar(min(border.x,border.y),2.,px);
     float well=hash(floor(local.xz/vec2(7.,13.))+seed);
     c=mix(c,vec3(.45,.48,.52),.35)*(.63+.36*well);
     c+=rim*vec3(.17);
     if(night>.5&&seed>.79)emit+=rim*ice*.34;
   }
 }else if(material<3.5&&size.y>39.&&abs(n.y)<.5){
   vec2 along=vec2(face.z,-face.x);
   float len=dot(abs(along),size.xz);
   float u=dot(along,local.xz-size.xz*.5)+len*.5;
   quayWall(vec2(u,material>2.5?-len:len),c,emit,gloss);
 }else if(material<2.5&&n.y>.5){
   vec2 repeatAt=vec2(floor(seed),floor(fract(seed)*100.+.5));
   vec2 cell=local.xz/size.xz*repeatAt;
   vec2 u=(fract(cell)-.5)*size.xz/repeatAt;
   vec2 curb=(.5-abs(fract(cell)-.5))*size.xz/repeatAt;
   float d=min(curb.x,curb.y);
   float road=1.-smoothstep(13.,14.+px,d);
   float along=curb.x<curb.y?w.z:w.x;
   float lane=bar(abs(d-5.),.62,px);
   float rim=bar(abs(d-13.),1.15,px);
   vec2 edge=min(local.xz,size.xz-local.xz);
   float wall=bar(min(edge.x,edge.y),5.,px);
   c=mix(vec3(.13,.15,.166),vec3(.039,.054,.073),road);
   c+=lane*.19+rim*.13+wall*.16;
   float dash=bar(47.*abs(fract((along+quay_time*sign(u.x+u.y)*13.)/47.)-.5),3.1,px);
   float car=bar(abs(d-7.9),1.46,px)*dash;
   c+=car*.48;
   if(night>.5){
     float dotLamp=bar(34.*abs(fract(along/34.)-.5),3.6,px);
     emit+=amber*(road*.037+rim*(.37+dotLamp*1.37)+wall*.29);
     emit+=mix(vec3(.98,.14,.102),ice,step(0.,u.x+u.y))*car*1.74;
   }
 }else if(material>3.5){
    c*=.48+hash(floor(local.xz/12.))*.73;
 }

 }else{
  if(abs(span.y)>1. && span.w<.5)quayWall(span.xy,c,emit,gloss);
 // Member IDs and local coordinates are assigned before the static bake.
 float kind=span.w;
 if(kind>.5){
   float x=w.x,y=w.y,h=span.y,z=abs(span.z);
   float aa=clamp(depth*.00057,.065,3.6);
   vec3 steel=vec3(.078,.139,.18),chalk=vec3(.74,.787,.79);
   vec3 orange=vec3(.9,.329,.057);
   if(kind<2.5){
     // Ribbed piers, transverse formwork and tide-stained fenders. Mark
     // only the two outer corners of each caisson for navigation.
     bool broad=kind>1.5;
     bool front=abs(n.z)>.5;
     float u=front?span.x:span.z;
     float edge=(broad?(front?44.5:76.5):(front?8.:18.5))-abs(u);
     float cap=broad?65.5:54.;
     float fine=bandAt(joint(y,5.4),.095,aa);
     float ribs=bandAt(joint(u,broad?13.:7.),.49,aa);
     float wet=1.-smoothstep(1.,8.,y);
     float trim=bandAt(abs(y-11.),1.,aa);
     float corner=1.-smoothstep(broad?6.:1.4,broad?7.:2.4,edge);
     float pour=hash(vec2(floor(u/5.),floor(y/5.4)));
     c=vec3(.31,.345,.362)*(.91+.13*pour-.19*fine-.39*ribs);
     c=mix(c,steel,wet*.82+trim*.48);
     c*=.46+.54*smoothstep(0.,10.,cap-y);
     c+=corner*.09;
     if(broad){
       float stack=1.-smoothstep(4.,6.,abs(y-14.));
       float stripes=bandAt(joint(abs(u)+y,5.8),1.48,aa);
       c=mix(c,mix(steel,orange,stripes),stack*corner);
       float inset=bandAt(abs(y-54.),5.7,aa);
       c=mix(c,steel,inset*.85);
       float window=bandAt(joint(u,6.5),1.4,aa)*bandAt(abs(y-55.),1.1,aa);
       emit+=amber*window*night*1.65;
     }
     float mark=bandAt(abs(y-32.),2.6,aa)*bandAt(abs(u),1.7,aa);
     c=mix(c,orange,mark);
     emit+=night*(amber*mark*2.3+ice*corner*.11);
   }else if(kind<3.5){
     // Caps and shadow gaps above each intermediate pier.
     c=mix(steel,chalk*.75,bandAt(abs(h),2.4,aa));
     c*=1.-.51*bandAt(joint(span.x,7.4),.55,aa);
   }else if(kind<4.5){
     if(n.y>.5){
       // The edge lines run unbroken across the angled approach slabs.
       float outside=bandAt(abs(z-21.),.22,aa);
       float stripe=bandAt(joint(z-2.,4.6),.15,aa)*step(z,19.);
       float broken=bandAt(joint(x,14.),2.7,aa);
       float divider=bandAt(abs(z-2.),.25,aa);
       float track=bandAt(joint(z-.6,4.6),.66,aa);
       c=vec3(.053,.073,.09)*(.97+.09*hash(floor(w.xz*1.2))-.16*track);
       c=mix(c,chalk,max(outside,stripe*broken));
       c=mix(c,vec3(.86,.54,.17),divider);
       c*=1.-.6*bandAt(joint(x-340.,68.75),.38,aa);
       float row=joint(x-374.375,68.75);
       vec2 cone=vec2(row*.057,(z-5.)*.085);
       float pool=1./(1.+dot(cone,cone));
       emit+=night*(amber*(divider*.12+outside*.085)+vec3(.105,.074,.041)*pool*pool);
     }else{
       float stringer=bandAt(joint(z,9.5),.75,aa);
       float web=bandAt(joint(x,13.75),.72,aa);
       c=mix(vec3(.035,.06,.09),vec3(.17,.225,.253),max(web,stringer));
     }
   }else if(kind<5.5){
     // Steel edge girder with intersecting webs. A recessed strip above
     // carries the parapet and staggered reflectors on both approaches.
     float post=bandAt(joint(x,13.75),.68,aa);
     float rail=bandAt(abs(h-4.15),.97,aa);
     float rib=bandAt(joint(x,3.44),.22,aa);
     float web=bandAt(abs(joint(x,13.75)-3.44-h),.56,aa);
     float panel=bandAt(abs(h+.78),3.08,aa);
     float lower=bandAt(abs(h+5.2),.48,aa);
     c=mix(chalk*.75,mix(steel*.84,chalk*.58,max(web,post)),panel);
     c=mix(c,mix(steel*.42,chalk,rib),rail);
     c=mix(c,steel,lower);
     c*=1.-.62*bandAt(joint(x-340.,68.75),.42,aa);
     float marker=bandAt(abs(h-.85),1.19,aa)*bandAt(joint(x,27.5),1.32,aa);
     c=mix(c,orange,marker);
     emit+=night*(ice*(rail*.11+lower*.16)+amber*marker*2.9);
   }else if(kind<7.5){
     float width=kind<6.5?mix(18.,9.,clamp((y-22.)/270.,0.,1.)):8.;
     float groove=bandAt(abs(abs(span.x)-width*.52),width*.115,aa);
     float seam=bandAt(joint(y,8.),.16,aa);
     float collar=bandAt(joint(y-82.,52.),1.72,aa);
     float crown=smoothstep(223.,231.,y);
     c*=1.-.39*groove-.28*seam;
     c=mix(c,steel,collar*.53);
     c=mix(c,steel,crown*.5);
     c=mix(c,chalk,bandAt(joint(y-1.,5.),.41,aa)*crown);
     emit+=night*ice*(groove*.14+collar*.17+.052);
   }else{
     // Cable sockets stay on the exact original oblique stay surfaces.
     float sheath=1.-smoothstep(82.,85.,y);
     float collar=bandAt(abs(y-83.),.79,aa);
     c=mix(c*.76,steel,sheath);
     c=mix(c,orange,collar);
     emit+=night*(amber*collar*1.13+ice*.047);
   }
 }

 }
 float visibility=shade(w+n*2.1,sun);
 vec3 p=w+sun*max(0.,(810.-w.y)/sun.y)+quay_time*vec3(9.,0.,2.);
 float direct=textureLod(clouds,vec3(p.xz/26000.+.5,.02),0.).g;
 float sparkle=pow(max(0.,dot(view,sun)),74.);
 vec3 ambient=vec3(.51,.65,.88)*(.68+.25*n.y);
 vec3 tint=vec3(1.,.844,.692)*(.49+.51*direct)*visibility;
 c=(c*(ambient+tint*light*2.77)*ao+tint*gloss*(.067+sparkle*.9));
 c*=mix(vec3(1.),vec3(.042,.081,.169),night);
 c+=emit;

 }
 vec3 haze=mix(vec3(.158,.234,.342),vec3(.008,.024,.072),night);
 haze+=vec3(.23,.16,.10)*pow(max(0.,dot(ray,sun)),9.)*(1.-night*.84);
 // Blend neighbouring facade glow into the dark roof tiles at distance.
 float far_lots=smoothstep(2600.,8700.,depth);
 c+=mix(vec3(.0,.011,.029),vec3(.006,.012,.027),night)*far_lots;
 c=mix(c,haze,1.-exp(-depth*.000053));
 ALBEDO=c;
}
