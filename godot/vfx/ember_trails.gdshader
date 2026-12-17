shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// src/ember-trails.js. Coordinates run from the incandescent tip to the
// rising wake, using quadratic spacing to resolve the narrow hot end.
uniform sampler3D gases : filter_linear, repeat_enable;
uniform float moonlight;
varying vec4 ash;
varying vec2 flow;
varying vec3 solar;
uniform vec3 sun;
float hash(float n){return fract(sin(n*91.72+17.21)*1971.151);}
void vertex(){
  vec4 centerRadius=vec4(MODEL_MATRIX[3].xyz,length(MODEL_MATRIX[0].xyz));
  vec4 life=INSTANCE_CUSTOM;
  float f=VERTEX.x*VERTEX.x,i=VERTEX.z;
  float seed=i+life.y*21.53;
  float a=hash(seed+.25),b=hash(seed+1.37),c=hash(seed+.83);
  float age=life.x;
  float u=(age-.012-.048*c)/(.42+.35*a);
  if(life.w<.01||u<=.001||u>=1.||i>=life.w){
    POSITION=vec4(2.,2.,2.,1.);
  } else {
    float arc=i*2.39996+life.y*3.2+.74*a;
    float y=b*1.78-.78;
    vec3 axis=vec3(cos(arc),0.,sin(arc))*sqrt(1.-y*y);
    axis.y=y;
    vec3 bend=vec3(-axis.z,.38,axis.x);
    float head=1.-exp(-4.53*u);
    float extent=(1.17+1.07*c)*head;
    float reach=extent*(1.-f);
    float grav=u*u*(1.72+1.13*b);
    float rumble=.028*f*(1.+u);
    float frequency=29.*(.5+.7*b)+a*13.;
    float flip=(f*frequency+seed*14.)+3.*u;
    vec3 p=axis*reach+bend*(.27*(a-.5)*u*reach+sin(flip)*rumble);
    p.y+=.52*f*u-.22*age*age-grav*(1.-f)*(1.-f)+.78*rumble*cos(flip*.72);
    vec3 tip=axis*extent+bend*(.27*(a-.5)*u*extent);
    vec3 tangent=tip;
    tangent.y-=2.*grav*(1.-f)+.52*u;
    vec3 at=mat3(VIEW_MATRIX)*(centerRadius.xyz-CAMERA_POSITION_WORLD+centerRadius.w*p);
    vec3 right=cross(mat3(VIEW_MATRIX)*tangent,at);
    float size=mix(.021,.052+.083*f+.042*u,smoothstep(.0,.28,f))*(.58+.51*b);
    vec3 spread=right/max(.003,length(right))*VERTEX.y;
    float reachTip=smoothstep(.0,.013,f);
    at+=spread*max(size*centerRadius.w,-at.z*.00145)*(.09+.91*reachTip);
    POSITION=PROJECTION_MATRIX*vec4(at,1.);
    float range=length(centerRadius.xyz-CAMERA_POSITION_WORLD)/centerRadius.w;
    float fade=smoothstep(.01,.17,u)*(1.-smoothstep(.48,.97,u));
    fade*=smoothstep(1.15,3.2,range)*(1.-smoothstep(22.,37.,range));
    ash=vec4(f,VERTEX.y,fade,u);
    flow=vec2(seed,extent/max(size,.01));
    solar=vec3(dot(axis,sun),a,c);
  }
}
void fragment(){
  float f=ash.x,u=ash.w;
  float x=flow.y*f;
  vec3 uvw=vec3(flow.x+.168*ash.y,f*3.28-u*.176,flow.x*.35+u*.133);
  vec3 gas=texture(gases,uvw).rga-.5;
  float side=abs(ash.y+smoothstep(.0,.14,f)*(.63*gas.r+.22*gas.g));
  float billow=smoothstep(.08,.93,.86-side+gas.b*1.21+gas.g*.56);
  float glow=exp(-.31*x-5.*side*side);
  float burn=(1.-smoothstep(.12,.55,u))*(.61+.39*solar.z);
  vec3 dark=mix(vec3(.046,.041,.06),vec3(.014,.015,.029),moonlight);
  float fleck=clamp(.34+gas.g+.63*gas.b+.15*solar.x,0.,1.);
  vec3 smoke=dark*(.65+1.83*fleck)+vec3(.29,.045,.006)*burn*(.19+fleck);
  float sparkle=burn*(.51+.49*solar.y)*(11.8*glow+1.37*exp(-14.*f)*billow);
  vec3 color=smoke+vec3(1.,.217,.013)*sparkle+vec3(2.,1.76,.94)*glow*burn;
  float feather=(1.-smoothstep(.49,1.,abs(ash.y)))*smoothstep(0.,.008,f);
  float alpha=ash.z*feather*(1.-smoothstep(.39,.96,f));
  ALBEDO=color;
  ALPHA=alpha*min(.96,.84*billow+glow);
}
