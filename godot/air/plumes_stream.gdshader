shader_type spatial;
render_mode unshaded, depth_draw_never, blend_premul_alpha, cull_back;
uniform int steps=14;
// Integrate a finite glowing stream inside a closed cylinder. Distances
// are local to the emitter. Front, rear and side views sample one field.
varying vec3 point;
varying vec3 viewRay;
uniform float t;
uniform float power;
uniform float idle;
uniform float reach;

void vertex(){
  VERTEX.z*=reach;
  point=VERTEX;
  viewRay=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz*mat3(MODELVIEW_MATRIX);
}
void fragment(){
  vec3 d=normalize(viewRay);
  float A=max(.000001,dot(d.xy,d.xy));
  float B=dot(point.xy,d.xy);
  float C=dot(point.xy,point.xy)-.7056;
  float edge=(sqrt(max(.0,B*B-A*C))-B)/A;
  float axial=(d.z>.0?reach-point.z:point.z)/max(.000001,abs(d.z));
  float travel=max(.0,min(edge,axial));
  vec3 start=point;
  // Keep small column silhouettes readable as the flame rotates from
  // side-on to a direct rear view, without blowing out the face texture.
  float facing=abs(d.z);
  float side=smoothstep(.09,.53,length(d.xy));
  float blend=smoothstep(.02,.88,power);
  vec3 color=mix(vec3(1.75,.31,.042),vec3(.038,.286,1.31),blend);
  vec3 flame=mix(vec3(2.25,.86,.10),vec3(.067,.87,2.27),blend);
  vec3 tail=mix(vec3(.84,.087,.042),vec3(.207,.055,.91),blend);
  vec3 diamonds=mix(vec3(1.48,.49,.085),vec3(.72,.63,1.76),blend);
  float flow=t*21.5;
  float spacing=11.5+power*21.;
  float phase=.18*sin(9.*t);
  float cap=travel/float(steps);
  float filterWidth=cap*abs(d.z)*spacing/reach;
  float contrast=1.-smoothstep(1.18,3.9,filterWidth);
  vec3 emitted=vec3(0.);
  float haze=0.;
  for(int i=0;i<steps;i++){
    vec3 p=start+d*(cap*(float(i)+.5));
    float f=clamp(p.z/reach,0.,1.);
    float life=1.-f;
    vec2 drift=sin(vec2(3.37,4.31)*p.z-vec2(.71,.82)*flow+vec2(.0,3.07));
    vec2 u=p.xy+drift*(.012+.078*f*f);
    float cell=(.86+.19*f)*f*spacing+phase;
    float lobe=cos(cell);
    float band=.5+.5*lobe*contrast;
    float fall=smoothstep(.04,.34,f);
    // Narrow axial ribbons drift independently of the softer sheath.
    // Interleave two converging bands instead of painting floating dots.
    vec2 waves=sin(vec2(dot(u,vec2(31.,-27.)),dot(u,vec2(24.,34.)))+
      vec2(2.6,4.1)*p.z-flow*vec2(.47,.73));
    float streak=1.+(.23*waves.x+.16*waves.y)*contrast;
    float radius=(.36-.065*f)*(.87+.13*band);
    float r2=dot(u,u)/(radius*radius);
    float r=sqrt(r2);
    float stripe=abs(fract(cell*.15915+.5)-.5);
    float contour=abs(r-1.48*stripe);
    float edgeLight=exp(-28.*contour*contour)*contrast;
    float core=exp(-5.7*r2);
    float body=1.-smoothstep(.37,1.16,r);
    float wide=exp(-.96*r2);
    vec3 warm=mix(color,tail,fall);
    vec3 light=warm*(wide*.37+body*.19)*streak;
    light+=flame*(body*(.24+.31*band)+core*.67)*life;
    light+=diamonds*(.14+fall*.89)*(1.39*edgeLight+1.82*band*band*core)*streak;
    haze+=(1.23*wide+.72*body)*life*streak;
    emitted+=light*life*life;
  }
  float gain=.028+.14*idle+.70*power;
  float depth=travel/(1.+.54*travel*facing);
  // Retain just enough extinction to separate the cool jet from a sunlit
  // cloud. Premultiplied emission is independent of the background loss.
  // Match the web renderer's independent RGB film curve. The engine's
  // ACES transform mixes red into the saturated blue and blue into amber.
  float cold=smoothstep(.37,.97,power);
  float warm=1.-smoothstep(.02,.41,power);
  vec3 energy=emitted*(depth/float(steps))*gain*mix(.41,1.15,side);
  energy*=vec3(1.-.87*cold,1.+.10*cold,1.-.79*warm);
  ALBEDO=energy;
  ALPHA=1.-exp(-haze*depth*(.016+.72*power)*(1.+.38*cold)/float(steps));
}
