shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D interior : filter_linear, repeat_disable;
uniform mat3 headFrame;
uniform vec4 cabin;
uniform vec4 pane;
uniform vec4 opticEdge;
uniform vec4 opticProfile;
uniform vec4 laminate;
uniform float moonlight;
uniform vec4 cabinLight;
uniform vec4 rainState;
uniform vec4 glassFlow;
uniform sampler2D rime : filter_linear_mipmap,repeat_enable;
uniform sampler3D wind : filter_linear,repeat_enable;
const float aspect = 1.7777778;
const float paneLens = 1.;
float reticleGlass(vec2 p){
  // Airframe-specific chamfer, crown and radiused shoulders. Keep this
  // implicit contour in sync with edgeDistance in cabin-glass.js.
  float side=abs(p.x)-.611+opticProfile.x*(p.y+.414);
  float top=p.y-opticProfile.y+opticProfile.z*p.x*p.x;
  vec2 q=vec2(side,top)+opticProfile.w;
  float rounded=length(max(q,vec2(0.)))+min(0.,max(q.x,q.y))-opticProfile.w;
  float bevel=(side+top)*.70710678+opticEdge.w;
  return max(max(rounded,bevel),-p.y-.55);
}
float thinLine(float dist,float radius,float aa){
  return 1.-smoothstep(radius-aa,radius+aa,abs(dist));
}

vec3 wetHash(vec2 cell){
  vec3 h=fract(cell.xyx*vec3(.1031,.1030,.0973));
  h+=dot(h,h.yxz+33.33);
  return fract((h.xxy+h.yzz)*h.zyx);
}
// A random collection of small beads on the outer surface. Each bead
// grows in place, slips a little downwind and finally peels away.
float beadHeight(vec2 p,float t){
  vec2 grid=p*41.;
  vec3 h=wetHash(floor(grid));
  float age=fract(t*(.37+h.y*.88)+h.z);
  vec2 q=fract(grid)-.5+(h.xy-.5)*.46;
  vec2 flow=p/max(.01,length(p));
  q-=flow*(age*age-.32)*.17;
  q-=flow*dot(q,flow)*(.31*age);
  float radius=.078+.142*h.y*h.y;
  float growth=smoothstep(.0,.13,age)*(1.-smoothstep(.77,1.,age));
  float height=max(0.,1.-dot(q,q)/(radius*radius));
  return sqrt(height)*growth*smoothstep(.57,.85,h.x);
}
// Thin runnels stretch away from the windward pole of the canopy. Use
// integer lanes and wrap their keys so the sides meet around the back.
float runnelHeight(vec2 p,float t,float flank){
  float r=length(p);
  float lane=(atan(p.y,p.x+.00001)*.15915494+.5)*238.;
  float track=mod(floor(lane),238.);
  vec3 h=wetHash(vec2(track,11.));
  // Stretch the lanes smoothly as water leaves the front pane. Warp
  // distance, not time, so old streaks do not shear as the clock grows.
  float arc=max(0.,r-.78);
  float path=r*5.2-1.85*arc*arc/(arc+.44);
  vec2 uv=vec2(fract(lane),path+h.z*19.-t*(1.37+h.y*3.3));
  vec3 drop=wetHash(vec2(track,floor(uv.y)));
  vec2 d=fract(uv)-vec2(.5,.81);
  d.x+=(drop.x-.5)*.42+.044*sin(r*167.+track);
  float trail=smoothstep(-.75,-.1,d.y);
  float head=exp(-abs(d.y)*21.);
  float width=(.06+.089*trail+.105*head)*(.78+.45*drop.y);
  width*=1.-.18*flank;
  // Measure a turn using the local tangent, away from atan's wrap.
  vec2 tangent=vec2(-p.y,p.x)/max(.0001,dot(p,p));
  float rate=abs(dot(tangent,dFdx(p)))+abs(dot(tangent,dFdy(p)));
  float footprint=clamp(18.18*rate,.027,.15);
  float line=(1.-smoothstep(.0,width+footprint,abs(d.x)))*width/(width+.58*footprint);
  float fall=1.-smoothstep(.0,.047,d.y);
  return line*fall*(.63*trail+.37*head)*smoothstep(.64,.96,drop.z);
}
// Ray from the moving eye to a common curved sheet. Unlike a planar
// projection this remains finite across either side and the crown.
vec3 canopyPoint(vec3 dir){
  vec3 eyeOffset=cabin.yzw*.58;
  float b=dot(eyeOffset,dir);
  return eyeOffset+dir*(sqrt(max(0.,1.-dot(eyeOffset,eyeOffset)+b*b))-b);
}
vec3 wetCanopy(vec3 sky,vec2 uv,vec3 n){
  float theta=acos(clamp(-n.z,-1.,1.));
  vec2 p=n.xy*(theta/max(.0001,length(n.xy)));
  float flank=smoothstep(.71,1.66,theta);
  // Beads are sparse on the flanks, where most of the water is already
  // streaming. Taper both fields before the polar lanes meet aft.
  vec2 slip=p+glassFlow.yz*(.21+.65*flank);
  float relief=beadHeight(slip,glassFlow.x)*(1.-.58*flank);
  if(rainState.w>.5)relief=max(relief,runnelHeight(slip,glassFlow.x,flank));
  relief*=1.-smoothstep(2.15,2.94,theta);
  vec2 slope=vec2(dFdx(relief),-dFdy(relief));
  float edge=length(slope);
  float wet=sqrt(max(rainState.x,.84*rainState.z))*smoothstep(.179,.387,theta);
  float cover=smoothstep(.02,.53,relief+.26*edge)*wet;
  if(cover>.002){
    vec2 displaced=uv+(.026-.012*flank)*slope*vec2(1./aspect,-1.);
    #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    vec3 refraction=vec3(.035,.061,.084);
    #else
    vec3 refraction=pow(max(vec3(.0),textureLod(world,displaced,0.).rgb),vec3(2.2));
    #endif
    vec3 glass=mix(sky,refraction,.56)*(1.-.54*min(1.,edge));
    float shine=dot(slope,vec2(.34,.94));
    float glint=smoothstep(.06,.73,shine)+.14*smoothstep(.08,.55,-shine);
    glass+=vec3(.69,.85,1.)*(.27+rainState.y*.47)*glint*smoothstep(.07,.5,relief);
    sky=mix(sky,glass,cover*(1.-.18*flank));
  }
  return sky;
}
// A heated oval in the forward pane remains clear. The frost grows
// out along separate branches on the physical glass, staying put under
// head movement. Thin facets catch light from the sun or storm flash.
vec3 frostGlass(vec3 sky,vec3 n,float sun){
  float a=acos(clamp(-n.z,-1.,1.));
  vec2 p=n.xy*(a/max(.0001,length(n.xy)));
  // Approximate the bow at the eye point in radians. Condensation
  // nucleates on both sides of the seal and thins across the bubble.
  float rim=length((p+vec2(.0,.117))*vec2(1.446,1.66));
  float sheet=abs(1.-rim);
  if(rim<.615||a>2.4)return sky;
  vec3 mottling=textureLod(wind,vec3(p*1.46,.366),0.).rgb-.5;
  float edge=max(0.,sheet+.15*mottling.x+.047*mottling.y);
  float rail=1.-smoothstep(.026,.204,edge);
  float band=1.-smoothstep(.016,.357,edge);
  float border=max(band,.175*smoothstep(.26,.7,abs(n.y)));
  border*=smoothstep(.615,.78,rim)*(1.-smoothstep(1.6,2.4,a));
  if(border*glassFlow.w<.01)return sky;
  vec2 uv=p*1.39+vec2(.39,.43)+.041*mottling.xy;
  vec3 fr=textureLod(rime,uv,.28).rgb;
  float lag=fr.b/max(.01,fr.r);
  float stage=glassFlow.w*.92+.47*border-.44;
  float grown=1.-smoothstep(stage-.096,stage+.096,lag);
  float ice=smoothstep(.012,.53,glassFlow.w)*border;
  float crystal=grown*fr.r;
  float rough=fr.g*(.2+.8*grown);
  // Fine powder under the separate fibres joins the roots into a
  // broken band at the seal. It retreats towards the frame on thaw.
  float powder=rail*(.165+.14*mottling.z+.146*rough)*smoothstep(.03,.92,glassFlow.w);
  float veil=ice*(.48*crystal+.094*rough+powder);
  float key=(.18+.82*cabinLight.y)*(1.-.63*moonlight);
  vec3 milk=vec3(.68,.82,.93)*key+vec3(.24,.43,.74)*cabinLight.w;
  float facets=smoothstep(.33,.96,rough);
  vec3 glitter=vec3(.99,.87,.62)*(.6+2.9*facets)*sun*sun;
  return mix(sky,milk+glitter,veil)+vec3(.037,.067,.115)*crystal*ice*(1.-.64*moonlight);
}

#include "res://cockpit/side_glass.gdshaderinc"

void fragment(){
  vec2 uv=vec2(UV.x,1.-UV.y);
  #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
  // A compatibility canvas can read an empty backbuffer in a multisampled
  // viewport. Resolve the glass optically over the world in this renderer.
  vec3 sky=vec3(0.);
  #else
  vec3 sky=pow(max(vec3(0.),texture(world,SCREEN_UV).rgb),vec3(2.2));
  #endif
  vec3 view=vec3((uv-.5)*vec2(aspect,1.),-1.);
  vec3 axis=headFrame*view;
  vec3 dir=normalize(axis);

  // Only intersect the forward pane within its physical extent. Fade
  // to the side optics well before a parallel ray or a rearward look
  // can project a second combiner on the glass behind the pilot.
  float front=smoothstep(.45,.81,-dir.z);
  vec2 p=cabin.yz+axis.xy*((2.+cabin.w)/max(.44,-axis.z));
  // The face and its rear boundary share the same physical thickness,
  // including in a narrow photo. Express the intersection back in the
  // drawing plane to test the bevel and the HUD aperture in one space.
  vec3 along=vec3(0.,laminate.x,1.);
  vec3 travel=axis/max(.27,-dot(axis,along));
  vec3 surface=cabin.yzw+travel*(laminate.y+dot(cabin.yzw,along));
  vec2 glass=surface.xy*(2./max(.44,-surface.z));
  float map=reticleGlass(glass);
  float aa=clamp(fwidth(map)*.61,.00056,.009);
  float plate=1.-smoothstep(-aa,aa,map);
  float gleam=pow(max(0.,dot(pane.xyz,dir)),4.)*pane.w;
  vec3 tone=opticEdge.rgb;
  vec3 rim=vec3(1.,.686,.355);

  float nearFoot=1.-smoothstep(-.56,-.36,p.y);

  vec3 normal=canopyPoint(dir);
  if(max(rainState.x,rainState.z)>.001)sky=wetCanopy(sky,SCREEN_UV,normal);
  if(front<1.)sky=mix(flankGlass(sky,SCREEN_UV,normal,view,gleam),sky,front);
  if(sheenGain>.001)sky=lining(sky,dir);
  if(glassFlow.w>.004)sky=frostGlass(sky,normal,gleam);

  if(front>0.){
    // Project the dashboard return into the current short-range pass.
    // This sees rotating needles, side displays, shadow and the actual
    // dimmer level. An off-axis glance never samples a stale display.
    vec2 face=vec2(.87*p.x,-.763-.93*(p.y+.435-.11*p.x*p.x));
    face-=vec2(.18,.23)*cabin.yz;
    vec2 mask=1.-smoothstep(vec2(.76,.125),vec2(.99,.218),abs(face+vec2(0.,.763)));
    if(mask.x*mask.y>.002){
       vec3 ray=(vec3(face,-2.)-cabin.yzw)*headFrame;
       vec2 scale=1./(vec2(aspect,1.)*paneLens*max(.14,-ray.z));
       vec2 at=.5+ray.xy*scale;
       vec2 fade=smoothstep(vec2(.012),vec2(.058),min(at,1.-at));
       float weight=fade.x*fade.y*mask.x*mask.y*front;
       if(weight>.001&&ray.z<-.3){
          // Integrate a defocused return in the curved glass. Keep
          // small glyphs well below the contrast of actual flight cues.
          vec3 light=vec3(0.);
          vec2 d=vec2(.84,.54);
          for(int i=0;i<5;i++){
            vec2 q=at+d*scale*sqrt((float(i)+.5)/5.)*vec2(.038,.03);
            light+=textureLod(interior,vec2(q.x,1.-q.y),0.).rgb;
            d=mat2(vec2(-.737369,.67549),vec2(-.67549,-.737369))*d;
          }
          vec3 beam=min(light/5.,vec3(.47));
          sky+=beam*(.021+.012*(1.-pane.w))*weight*mix(.24,1.,smoothstep(.56,.95,paneLens));
       }
    }

    float k=length(p*vec2(.61,.79));
    // Glancing sunlight catches the first centimetres of the laminated
    // edge. The flash in the weather layer reaches the glass before the
    // interior, where metal and the padded brow can screen it off.
    float bevel=1.-smoothstep(.0,.056,abs(map));
    float glow=cabinLight.w;
    // A narrow glint travels across the sun-facing bevel as the
    // airframe rolls. It must follow the light in local coordinates.
    vec2 outward=normalize(vec2(glass.x,glass.y+.144)+vec2(.00001,.0));
    float incidence=dot(outward,pane.xy);
    float edgeLight=smoothstep(.1,.95,incidence)*pane.w;
    float polish=pow(max(0.,incidence),14.)*pane.w;
    float stray=bevel*bevel*(.19+.81*edgeLight);
    sky+=stray*(vec3(.014,.037,.041)*cabinLight.x+glow*vec3(.041,.102,.17));
    sky+=bevel*bevel*polish*vec3(.144,.131,.089);
    // Blue tint in the side windows, faint amber and cyan birefringence
    // along the two laminated edges in the forward sight glass.
    float fringe=front*smoothstep(.7,1.37,k);
    sky*=mix(vec3(1.),vec3(.79,.939,.978),fringe);
    sky+=vec3(.013,.032,.047)*fringe;
    if(map<.065){
      // Looking across the laminate reveals the cut edge, not a second
      // fixed outline. Parallel rays collapse it on the near-normal side.
      vec3 reverseFace=surface+travel*laminate.z+along*laminate.w;
      float back=reticleGlass(reverseFace.xy*(2./max(.44,-reverseFace.z)));
      float farMask=1.-smoothstep(-aa,aa,back);
      float side=abs(plate-farMask);
      float lip=thinLine(map,.0028,aa);
      float foil=thinLine(back,.0019,aa);
      float height=smoothstep(-.44,.22,glass.y);
      float feather=1.-smoothstep(.0,.063,abs(map));
      float margin=1.-smoothstep(.01,.22,abs(map));
      float daylight=cabinLight.y*(1.-.89*moonlight);
      float glancing=1.-clamp(-dot(dir,normalize(along)),0.,1.);
      float light=.009+.133*daylight+.312*edgeLight+.74*polish+.475*glow;
      // Most of the field stays neutral. The green laminate and amber
      // substrate live mainly at the taper and at the bottom of the pane.
      vec3 filterColor=vec3(.096,.019,.045)+.16*(1.-tone);
      float dye=.37+.30*height+.61*margin+.44*glancing;
      vec3 tint=mix(tone,vec3(.175,.74,.62),.53);
      sky*=1.-filterColor*plate*dye;
      sky+=tint*plate*(.002+.006*daylight+.005*margin+.018*feather);
      sky+=plate*nearFoot*vec3(.012,.031,.045);
      vec3 cut=tint*light*vec3(.41,.54,.49);
      sky=mix(sky,sky*vec3(.185,.36,.34)+cut,side*.88);
      sky=mix(sky,vec3(.005,.021,.028)+tint*.1*light,.71*lip);
      sky=mix(sky,cut*.72,.42*foil);
      sky+=(tint*(.068+.49*light)+rim*(gleam*.22+.63*polish))*thinLine(map+.0036,.0018,aa);
      sky+=tint*light*.34*thinLine(back-.002,.0012,aa);
    }
  }

  #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
  float clear=.025+.065*plate*front+.05*(1.-front);
  float trim=(1.-smoothstep(.0,.021,abs(map)))*front;
  vec3 streak=pow(max(sky,vec3(.0)),vec3(.454545));
  float coverage=clamp(clear+.54*max(max(streak.r,streak.g),streak.b)+.44*trim,0.,.94);
  vec3 light=streak*(.24+.54*trim)+tone*plate*front*.022;
  COLOR=vec4(light/coverage,cabin.x*coverage);
  #else
  COLOR=vec4(pow(max(sky,vec3(.0)),vec3(.454545)),cabin.x);
  #endif
}
