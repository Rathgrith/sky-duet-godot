shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, fog_disabled;
uniform sampler3D noiseMap : filter_linear, repeat_enable;
uniform sampler3D volume : filter_linear, repeat_enable;
uniform vec2 deck;
uniform float lift;
uniform float wind;
uniform bool cyclone;
uniform vec2 vortex;
uniform bool valley;
uniform vec3 mistLight;
vec3 sample_air(vec3 world) {
 vec2 point=world.xz+deck;
 point=cyclone?mat2(vortex,vec2(-vortex.y,vortex.x))*point:point+wind*vec2(9.,2.);
 float level=clamp((world.y-lift-720.)/5700.,.018,.98);
 vec3 cloud=textureLod(volume,vec3(point/26000.+.5,level),0.).rgb;
 float altitude=world.y-lift;
 float slab=step(720.,altitude)*(1.-step(6420.,altitude));
 if(valley)slab*=smoothstep(2340.,3410.,world.y);
 return mix(vec3(0.,1.,1.),cloud,slab);
}

uniform bool player_wings=false;
uniform vec3 wingtip;
uniform vec4 leading;
uniform vec4 strain;
uniform float quality;
uniform float clock;
varying vec4 root;
varying vec4 turn;
varying vec3 tip;
varying vec3 entry;
varying vec3 ray;
varying vec3 sunLocal;
varying vec3 clipZW;

// The box is only a broad phase. The ray starts on its near face, in
// airframe coordinates. The shared plume fades when the wing is distant.
void vertex(){
 float model=floor(INSTANCE_CUSTOM.w);
 float span=length(MODEL_MATRIX[0].xyz);
 vec3 center=MODEL_MATRIX[3].xyz;
 mat3 local=transpose(mat3(MODEL_MATRIX))*(1./span);
 vec3 rel=local*(center-CAMERA_POSITION_WORLD)/span;
 float reach=(quality<1.?465.:quality<2.?815.:1260.)*clamp(.63*abs(PROJECTION_MATRIX[1][1]),.73,2.2);
 float fade=1.-smoothstep(.50*reach,reach,length(rel));
 if(fade<=0.) {
  POSITION=vec4(2.,2.,2.,1.);
 }else{
  root=model<1.?vec4(1.39,.79,-3.08,2.42):model<5.?vec4(2.13,.055,-1.45,.73):vec4(1.72,-.058,-1.34,.69);
  tip=model<1.?vec3(7.32,.46,5.86):model<5.?vec3(7.46,.034,4.96):vec3(6.72,-.398,3.77);
  turn=vec4(INSTANCE_CUSTOM.xyz,clock*8.2+fract(INSTANCE_CUSTOM.w)*64.);
  if(player_wings){
   root=leading;
   tip=wingtip;
   turn=strain;
  }
  vec3 bankAir=sample_air(center);
  float column=bankAir.r+.96*sample_air(mix(CAMERA_POSITION_WORLD,center,.43)).r;
  if(!player_wings)turn.x*=fade*exp2(-length(rel)*span*(.00021+.0086*column));
  entry=VERTEX*vec3(abs(tip.x)+.58,3.30,8.72)+vec3(.0,.15,3.65);
  vec4 mv=MODELVIEW_MATRIX*vec4(entry,1.);
  ray=entry+rel;
  sunLocal=local*vec3(.381,.247,-.892);
  clipZW=vec3(PROJECTION_MATRIX[2][2],PROJECTION_MATRIX[3][2],-mv.z);
  POSITION=PROJECTION_MATRIX*mv;
 }
}
// Clip each half to its swept planform before sampling. Coordinates
// are span fraction, height over wing, distance behind the leading
// edge and distance past the trailing edge. Both chords can change.
vec2 interval(vec4 a,vec4 d,float wake){
 vec4 slope=mix(vec4(-1.),vec4(1.),step(0.,d))/max(abs(d),vec4(.00001));
 vec4 nearT=(vec4(0.,-2.10,-.12,-8.6)-a)*slope;
 vec4 farT=(vec4(1.,2.10,8.4+wake,wake)-a)*slope;
 vec4 lo=min(nearT,farT),hi=max(nearT,farT);
 return vec2(max(0.,max(max(lo.x,lo.y),max(lo.z,lo.w))),
             min(min(hi.x,hi.y),min(hi.z,hi.w)));
}

void fragment(){
 vec3 dir=normalize(ray);
 float amount=turn.x,pull=turn.y,twist=turn.z,drift=turn.w;
 float count=quality<1.?(player_wings?7.:6.):!player_wings&&clipZW.z>125.?8.:quality<2.?10.:15.;
 float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))-.5;
 float alpha=0.,lighting=0.,frontDepth=0.;
 float flip=1.-2.*smoothstep(.13,.64,-pull);
 float tail=root.w*(1.+.35*smoothstep(5.85,6.4,tip.z));
 float chordSlope=tail-8.4;
 float sweep=tip.z-tail-root.z;
 float back=pow(max(0.,dot(dir,sunLocal)),5.);
 float side=entry.x<0.?-1.:1.;
 for(int wing=0;wing<2;wing++){
  if(wing>0)side=-side;
  if(wing>0&&entry.x*dir.x>=0.)break;
  float roll=side*twist;
  float gain=clamp(amount*(1.+.70*roll),0.,1.);
  float wake=1.6+2.64*gain;
  float x=(side*entry.x-root.x)/(tip.x-root.x);
  float dx=side*dir.x/(tip.x-root.x);
  float z=entry.z-root.z-sweep*x,dz=dir.z-sweep*dx;
  vec4 a=vec4(x,entry.y-mix(root.y,tip.y,x),z,z-8.4-chordSlope*x);
  vec4 d=vec4(dx,dir.y-(tip.y-root.y)*dx,dz,dz-chordSlope*dx);
  vec2 t=interval(a,d,wake);
  if(t.y<=t.x||gain<.01)continue;
  // A side view can intersect both clouds. Occlude the distant one
  // gradually where the ray crosses the fuselage between the wings.
  float visibility=1.-.21*smoothstep(.55,.98,abs(dir.x));
  if(wing>0){
   vec2 mid=entry.yz-dir.yz*(entry.x/dir.x);
   float body=1.-smoothstep(.61,1.42,abs(mid.x-.27));
   visibility*=1.-body*(1.-smoothstep(5.,8.8,abs(mid.y-.8)));
   if(visibility<.002)break;
  }
  float stepLen=(t.y-t.x)/count;
  vec3 stepP=d.xyz*stepLen;
  vec3 p=a.xyz+d.xyz*t.x+stepP*(.5+.21*jitter);
  float litSide=side*sunLocal.x;
  float sunHeight=flip*sunLocal.y;
  for(int i=0;i<15;i++){
   if(float(i)>=count)break;
   if(i>0)p+=stepP;
   float span=smoothstep(.0,.129,p.x)*smoothstep(0.,.20,1.-p.x);
   float chord=8.4+chordSlope*p.x;
   float u=p.z/chord;
   float rear=smoothstep(.35,1.,u);
   float aft=max(0.,(p.z-chord)/wake);
   float end=1.-smoothstep(.0,1.,aft);
   float front=smoothstep(-.01,.126,u);
   float crest=front*(1.-smoothstep(.24,1.06,u));
   float bank=span*(.75*crest+.25*front*end);
   float centre=flip*(.16+bank*(.12+.36*gain+.085*roll))-.49*pull*aft;
   float width=.09+(.19+.48*gain)*bank+.21*rear;
   float h=(p.y-centre)/width;
   float distanceAft=p.z/(chord+wake);
   float core=(p.x-.192+.092*distanceAft)*11.;
   if(abs(h)>1.64&&abs(core)>1.74)continue;

   // A shared drift moves the two scales of detail aft. Stretch the
   // small cells into fingers as they leave the low-pressure region.
   vec3 flow=vec3(side*mix(root.x,tip.x,p.x)*.219,p.y*.313+.066*twist,
                  (p.z+sweep*p.x-drift*1.7)*.046);
   vec3 n=textureLod(noiseMap,flow,0.).rgb-.5;
   vec3 f=textureLod(noiseMap,flow*vec3(3.15,2.48,1.89)+n.grb*.161,0.).rgb-.5;
   float curl=.68*n.r+.64*n.g+.57*f.r+.39*f.b;
   float crestHeight=h+curl*(.93+.54*rear);
   float cloud=1.-smoothstep(.0,1.17,abs(crestHeight));
   float froth=clamp(.73+.21*gain+curl*2.62,.0,1.42);
   float cap=bank*cloud*froth;
   float threads=span*rear*end*cloud*smoothstep(.01,.34,curl+.67*f.g+.042);
   // The inner strand rises above the sheet and rolls into its wake.
   float axis=core+curl*.58+f.b*.35;
   float arc=(p.y-centre-flip*(.12+.62*distanceAft+.16*curl))/
             (.21+.26*distanceAft);
   float rollUp=max(0.,1.-axis*axis-arc*arc)*span*front*end;
   float coverage=visibility*gain*(cap+.61*threads+.84*rollUp);
   // Fade the far side of the sheet over solid wing surfaces while
   // leaving detached streaks visible on either side during a roll.
   float hidden=smoothstep(.012,.24,dir.y*flip)*(1.-rear);
   float density=1.-exp(-stepLen*.297*coverage*(1.-.91*hidden));
   float opacity=(1.-alpha)*density;
   frontDepth+=min(max(.09-alpha,0.),opacity)*(t.x+(float(i)+.29)*stepLen);
   float rim=front*(1.-smoothstep(.09,.39,u));
   float slope=clamp(crestHeight*flip,-1.,1.);
   float shade=.74+.36*curl+.32*n.z+.24*rim+.14*rollUp
              +.28*slope*(.63+sunHeight)+.11*litSide+.27*back;
   lighting+=opacity*clamp(shade,.34,1.57);
   alpha+=opacity;
  }
 }
 if(alpha<.002)discard;
 // Test the first thin layer of the volume against the airframe so
 // the tail and canopy can hide billows rolling off the opposite wing.
 float distanceToMist=frontDepth/min(.09,alpha);
 float depth=clipZW.z*(1.+distanceToMist/length(ray));
 float ndc=-clipZW.x+clipZW.y/max(.01,depth);
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 ndc=.5+.5*ndc;
 #endif
 DEPTH=clamp(ndc,0.,1.);
 ALBEDO=mistLight*lighting/max(alpha,.005);
 ALPHA=alpha*(1.-.30*alpha*alpha);
}
