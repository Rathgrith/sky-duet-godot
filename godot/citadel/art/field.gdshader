shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, blend_add;
varying vec3 hull;
uniform float power;
uniform float clock;
uniform float charge;
uniform float reduced;
uniform float strain;
uniform float opening;
uniform vec2 feed;
uniform vec4 contact[3];

void vertex(){
	hull=VERTEX;
}

// Kikko and paired silk cords on the curved hull. All distances below
// are measured in ship space so that a turn never displaces a ripple.
float cells(vec2 p){
 vec2 stepSize=vec2(1.,1.7320508);
 vec2 a=mod(p,stepSize)-.5*stepSize;
 vec2 b=mod(p+.5*stepSize,stepSize)-.5*stepSize;
 vec2 q=abs(dot(a,a)<dot(b,b)?a:b);
 return .5-max(q.x,dot(q,vec2(.5,.8660254)));
}

// Conserve brightness across the edge of a curve as it recedes.
float strand(float d,float r,float dx){
 return (1.-smoothstep(max(0.,r-dx),r+dx,abs(d)))*min(1.,1.5*r/dx);
}

void fragment(){
 const vec3 axes=vec3(583.,227.,271.);
 vec3 n=normalize(hull);
 vec3 p=n*axes;
 vec2 grid=p.xy/(30.+12.*abs(n.z));
 float aa=max(length(fwidth(grid))*.47,.003);
 float edge=cells(grid);
 float line=strand(edge,.015,aa);
 float inner=strand(edge-.068,.008,aa);
 float face=clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.);
 float rim=pow(1.-face,2.4);
 float x=abs(n.x);
 float side=mix(feed.x,feed.y,smoothstep(-.095,.095,n.x));
 float live=.135+.865*side;
 float t=clock;
 vec3 ember=vec3(1.,.06,.078);
 vec3 gold=vec3(1.,.51,.145);
 vec3 tint=mix(ember,vec3(1.,.255,.054),charge);
 float pulse=.5+.5*cos(x*17.+3.4*n.z+t*4.8);
 float glint=pulse*pulse*pulse;

 // Two loops unfurl away from the core as the shell opens. A node
 // failure cuts only its own strands, leaving the far side conducting.
 float gap=mix(.25,.63,opening);
 float rise=gap-.013*x+.185*n.z-.075*sin(9.*x+2.1*n.z+t*1.28);
 float cord=abs(n.y-.057*n.z)-rise;
 float split=.064*sin(15.*x+4.*n.z+t*2.1);
 float dx=max(.001,length(vec2(fwidth(cord),.55*fwidth(split)))*.54);
 float filament=strand(cord+split,.008,dx)+.78*strand(cord-split,.006,dx);
 float spill=exp(-10.*abs(cord));
 float free_edge=smoothstep(.17,.41,x);
 float drive=(.23+.77*glint)*free_edge*side;
 float grain=.5+.5*sin(x*45.+n.y*13.);
 float tension=mix(1.,smoothstep(.23,.55,grain),strain);
 float flow=drive*tension*(.57+.43*reduced);
 float current=(2.51+charge*1.24+opening*2.37)*flow;
 float weave=smoothstep(.01,.1,edge)*spill;
 vec3 light=power*(live*tint*(.48*rim+
   (.037+.10*glint+.12*charge+.25*spill*free_edge)*(line+.36*inner))+
   current*(gold*(1.24*filament+line*.22)+tint*weave*.34));
 light+=mix(gold,ember,.38)*power*side*pow(1.-face,9.)*.92;

 // Project the mount onto the near skin. Chord distance carries a wave
 // around the shoulders of the hull rather than clipping it at the rim.
 float sampleWidth=max(.42,length(fwidth(p))*.48);
 for(int i=0;i<3;i++){
  vec4 s=contact[i];
  if(s.z<0.||s.z>1.)continue;
  float strength=abs(s.w);
  vec2 anchor=s.xy/axes.xy;
  vec3 delta=p-vec3(s.xy,axes.z*sqrt(max(0.,1.-dot(anchor,anchor))));
  float d=length(delta);
  float radius=(325.+strength*61.)*s.z*(1.58-.58*s.z);
  float wave=d-radius;
  float gate=(1.-smoothstep(.09,1.,s.z))*strength*reduced;
  float flare=exp(-abs(wave)*.077);
  float wake=exp(-abs(wave)*.027);
  float fill=exp(-d*.014-s.z*5.);
  float crest=strand(wave,2.3,sampleWidth);
  float echo=strand(wave+19.+s.z*45.,1.7,sampleWidth)*smoothstep(.045,.18,s.z);
  // Strike glints sweep along the two crests in opposite directions.
  // The outboard wave starts on its own wing and turns back to the hub.
  float angle=s.z*4.2*reduced*sign(s.w);
  vec2 axis=vec2(cos(angle),sin(angle))*(s.x<0.?-1.:1.);
  float bearing=dot(axis,delta.xy)/max(1.,length(delta.xy));
  float sweep=smoothstep(.21,1.,bearing);
  vec3 color=s.w<0.?vec3(1.,.027,.39):vec3(.044,.57,1.);
  vec3 hot=mix(color,vec3(1.,.88,.57),.52);
  light+=gate*(color*(wake*(.068+1.15*line+.47*inner)+fill*.32+echo*(.61-.42*sweep))
    +hot*(flare*(.23+.62*line)+crest*(.39+1.33*sweep)));
 }
 ALBEDO=light;
 ALPHA=1.;
}
