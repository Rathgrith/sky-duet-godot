shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform sampler3D noiseMap : filter_linear, repeat_enable;
uniform vec3 sun;
uniform vec3 windDir;
uniform float moonlight;
varying vec3 eye;
varying vec3 sight;
varying vec4 life; // time in plume lengths, seed, opacity, sample budget
varying vec4 roll; // visible height, slope, heat, detached base
varying vec3 clipZW;

// Reuse the tiled volume baked for clouds. Keep the rising eddies in the
// curved frame of the smoke, so they follow the wind through a bend.
vec3 column(vec3 p){
  p.x-=roll.y*p.y*(.17+.83*p.y);
  p.xz+=.026*sin(vec2(22.,17.)*p.y+vec2(1.,5.)*life.y-vec2(15.,12.)*life.x)*(.36+p.y);
  p.xz+=.007*sin(vec2(47.,37.)*p.y-vec2(36.,31.)*life.x+life.y);
  return p;
}
vec3 texelAt(vec3 q){
  return vec3(q.x,q.y-life.x,q.z)*vec3(1.77,1.72,1.77)+vec3(life.y,.23,.71)+vec3(.041,0.,-.021)*life.x;
}
float noise(vec4 n){
  return dot(n-.5,vec4(.56,.49,.24,.24));
}
float breadth(float y){
  return .078+.125*y+.041*roll.w+.009*sin(32.*(y-.84*life.x)+life.y);
}
void vertex(){
  life=INSTANCE_CUSTOM;
  roll=COLOR;
  float h=length(MODEL_MATRIX[0].xyz);
  float y=.5*(VERTEX.y+1.)*roll.x;
  vec3 p=vec3(VERTEX.x*.34+roll.y*y-.065,y,VERTEX.z*.29);
  vec3 d=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/h;
  eye=vec3(dot(d,windDir),d.y,dot(d,vec3(-windDir.z,0.,windDir.x)));
  sight=p-eye;
  VERTEX=vec3(windDir.x*p.x-windDir.z*p.z,y,windDir.z*p.x+windDir.x*p.z);
  clipZW=vec3(0.,0.,-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z);
}
void fragment(){
  vec3 ray=normalize(sight);
  vec3 L=vec3(dot(sun,windDir),sun.y,dot(sun,vec3(-windDir.z,0.,windDir.x)));
  vec3 inv=ray;
  inv.x-=roll.y*ray.y;
  inv=mix(vec3(-1.),vec3(1.),step(vec3(0.),inv))/max(abs(inv),vec3(.00001));
  vec3 from=eye-vec3(roll.y*eye.y-.065,0.,0.);
  vec3 a=(vec3(-.34,0.,-.29)-from)*inv;
  vec3 b=(vec3(.34,roll.x,.29)-from)*inv;
  vec3 lo=min(a,b),hi=max(a,b);
  float t0=max(.018,max(lo.x,max(lo.y,lo.z)));
  float t1=min(hi.x,min(hi.y,hi.z));
  if(t1<=t0)discard;
  float stepLen=(t1-t0)/life.w;
  float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
  float t=t0+(.16+.67*jitter)*stepLen;
  float first=t1;
  float back=pow(max(0.,dot(ray,L)),5.);
  vec3 rim=mix(vec3(.53,.335,.27),vec3(.136,.158,.318),moonlight);
  vec3 shade=mix(vec3(.019,.012,.021),vec3(.005,.003,.015),moonlight);
  vec3 sum=vec3(0.);
  float trans=1.;
  for(int i=0;i<42;i++){
    if(i>0)t+=stepLen;
    if(float(i)>=life.w||trans<.015)break;
    vec3 p=eye+ray*t;
    vec3 q=column(p);
    float y=q.y;
    float r=breadth(y);
    float radial=length(q.xz)/r;
    if(radial>1.63)continue;
    vec3 uv=texelAt(q);
    vec4 base=textureLod(noiseMap,uv,0.);
    vec4 cell=textureLod(noiseMap,uv*2.85+.35*(base.arg-.5)+vec3(0.,-.19*life.x,.22),0.);
    float n=noise(base)+.63*noise(cell);
    float bulk=.809-radial+1.91*n;
    if(bulk<-.17)continue;
    float feather=1.-smoothstep(.58*roll.x,roll.x,y-.085*n);
    feather*=1.-smoothstep(.87*roll.x,roll.x,y);
    float foot=smoothstep(-.024+.92*roll.w,.032+.92*roll.w,y+.04*n);
    float d=foot*feather*smoothstep(-.17,.34,bulk)*smoothstep(.02,.32,t);
    if(d<.007)continue;
    if(trans>.96)first=t;
    // Probe the same billow toward the light to shade its recessed folds.
    vec3 lit=column(p+L*r*.72);
    float edge=.79-length(lit.xz)/breadth(lit.y)+1.96*noise(textureLod(noiseMap,texelAt(lit),0.));
    float light=exp(-4.2*max(0.,edge+.19)-max(0.,bulk)*2.35);
    float fleck=clamp(.46+cell.a-.5,0.,1.);
    vec3 tint=shade*(.54+1.36*y+fleck*.41)+rim*((.05+y*.17)*(.16+.51*fleck)+light*(.299+.59*back));
    float fire=exp(-y*13.-radial*radial*1.21)*roll.z;
    tint+=vec3(2.48,.355,.054)*fire*(.51+1.12*fleck);
    float alpha=1.-exp(-d*stepLen*(35.-21.*y));
    sum+=tint*trans*alpha;
    trans*=1.-alpha;
  }
  float alpha=1.-trans;
  if(alpha<.009)discard;
  // Test the near, visible smoke against opaque terrain rather than the
  // back of its bounds. A cliff can cut through the enclosing box.
  float depth=max(.01,clipZW.z*first/length(sight));
  vec4 clip=PROJECTION_MATRIX*vec4(0.,0.,-depth,1.);
  float z=clip.z/clip.w;
  #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
  z=z*.5+.5;
  #endif
  DEPTH=clamp(z,0.,1.);
  vec3 haze=mix(vec3(.205,.096,.148),vec3(.024,.015,.064),moonlight);
  vec3 color=mix(sum/alpha,haze,1.-exp(-.00013*depth));
  ALBEDO=color;
  ALPHA=alpha*life.z*mix(.41,1.,smoothstep(.02,.37,first));
	ALBEDO=valley_paint(ALBEDO);
}
