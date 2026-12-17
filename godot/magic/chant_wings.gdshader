shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Ten folded vanes share one static mesh. UV2 holds vane index and hand.
uniform float strength;
uniform float phase;
uniform float pulse;
uniform float witch;
uniform vec4 chord; // age, size, fade, breath
uniform vec3 pose;  // bank, speed, motion
varying vec4 brush;
void vertex(){
 float x=UV.x,v=UV.y,j=UV2.x,s=UV2.y,t=j*.25;
 brush=vec4(x,v,j,s);
 float age=chord.x,scale=chord.y;
 float k=smoothstep(.68+.19*t,1.24+.19*t,age);
 float fan=mix(1.,.31+.69*k*chord.z,pose.z);
 float span=scale*(2.34-1.01*t+mix(.1*sin(j*.99),.23*cos(j*PI),witch))*(.51+.49*fan);
 float lift=scale*(fan*(.91+.20*witch-1.67*t)+.117*chord.w-.17*s*pose.x);
 float bow=x*(1.-x)*4.;
 float radius=scale*(.096+.043*(1.-t))*pow(max(0.,sin(PI*x)),.85)*(.71+.44*x);
 float curl=pose.z*sin(3.8*age-j*.32+1.6*x)*.059*x;
 float reach=.21+span*x+.08*bow;
 float y=.12+.093*(1.-2.*t)+lift*x+(.18-.32*t)*bow+curl-.33*(1.-fan)*x;
 float z=-.17+(.11+.75*pose.y+.73*(1.-fan))*x*x-.26*bow+.12*t;
 VERTEX=vec3(s*(reach-.47*v*radius),y+radius*v,z+radius*(v==0.?.74:-.46*v));
}


   float line(float p,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(p));}
   void fragment(){
    float x=brush.x,y=brush.y,i=brush.z,hand=brush.w;
    float side=step(.0,hand);
    float aa=clamp(fwidth(y)*.58,.014,.58);
    float upper=step(.0,y);
    float shaft=line(y,.065,aa),edge=line(abs(y)-.848,.071,aa);
    float seam=line(y-.53,.034,aa);
    float f=smoothstep(.37,.99,x);
    float halo=exp2(-5.*y*y);
    float trail=1.-smoothstep(.92,1.,abs(y));
    float fold=.52+.45*upper;
    float glint=exp2(-78.*pow(abs(x-1.55*phase+.26+i*.051),2.))*pulse;
    vec3 gold=vec3(2.09,.815,.112);
    vec3 cyan=vec3(.08,1.13,2.01);
    vec3 cream=vec3(2.93,2.47,1.54);
    vec3 pearl=vec3(1.92,2.57,3.);
    vec3 root=mix(vec3(1.07,.035,.124),vec3(.49,.154,.97),witch);
    vec3 color=mix(gold,cyan,side),hot=mix(cream,pearl,side);
    vec3 body=mix(root,color,smoothstep(.0,.63,x));
    // Enamel inlays. Shrine vanes carry the split bars of the seal,
    // while the witch gets an open diamond and a string of pearls.
    float bar=abs(fract(x*19.+y*.14)-.5);
    float window=smoothstep(.42,.445,x)*(1.-smoothstep(.58,.6,x));
    float inlay=window*(1.-smoothstep(.08,.174,bar))*line(y+.4,.26,aa);
    float star=abs((x-.693)*12.)+abs(y)*1.32;
    float seal=mix(inlay,line(star-.756,.107,aa)+line(star,.24,aa),witch);
    float groove=line(y+.432,.17,aa)*smoothstep(.16,.57,x);
    vec3 base=body*(.094+.26*fold+.192*halo+glint)*(1.-groove*.7);
    base+=mix(cream,pearl,witch)*seal*.91;
    base+=gold*line(abs(y)-.925,.038,aa)*1.13;
    base=mix(base,color*(1.23+.53*f),edge);
    base+=hot*(shaft*.84+seam*.26+glint*.49+f*.16);
    float dip=.34+.26*fold+.13*halo+.43*edge+.22*glint+.51*shaft;
    float alpha=clamp(dip+.36*seal,0.,1.)*trail*smoothstep(.0,.19,x)*(1.-.45*groove);
    ALBEDO=base; ALPHA=strength*alpha;
   }
