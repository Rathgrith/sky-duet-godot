shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded,fog_disabled;
uniform float elapsed;
uniform float speed;
uniform float strength;
varying vec4 tint;
mat2 turn(float a){
  float c=cos(a),s=sin(a);
  return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
  vec4 drift=INSTANCE_CUSTOM;
  vec3 spin=COLOR.rgb;
  float t=elapsed;
  float lane=drift.w;
  float swirl=sign(lane);
  float r=drift.x;
  float arc=drift.y+swirl*(1.-exp(-1.85*t))*(1.35+spin.x*3.2);
  float slip=(1.-exp(-1.48*t))*speed*.685;
  float radius=(4.+r*(12.+44.*r))*(.91+min(t,1.)*.47);
  vec3 point=vec3(radius*cos(arc),.71*radius*sin(arc)-3.2*t*t,-(drift.z+slip*(.66+.61*spin.y)));
  point.xy+=vec2(cos(t*4.+spin.z*21.),sin(t*3.6+drift.y*2.))*(.5+3.*t);
  vec3 v=VERTEX;
  mat2 tilt=turn(spin.z*31.+t*(4.+spin.y*8.));
  v.yz=tilt*v.yz;
  v.xz=turn(spin.y*9.+t*(6.+spin.x*5.))*v.xz;
  v.xy=turn(arc-1.13+t*spin.z*3.)*v.xy;
  float hot=step(.79,spin.z);
  float fade=1.-smoothstep(1.15+spin.y*.25,2.1,t);
  float size=(.094+.246*spin.x+.28*r)*mix(1.,.41,hot)*strength;
  vec4 camera=MODELVIEW_MATRIX*vec4(point,1.);
  size*=smoothstep(1.,7.,-camera.z);
  float unfold=smoothstep(0.,.15,t+spin.z*.047);
  vec3 petal=mix(vec3(1.13,.075,.27),vec3(1.78,.86,1.18),spin.y);
  petal*=.86+.43*abs(tilt[0].x)+.31*UV.x;
  vec3 gilt=vec3(5.2,2.87,.643)*(.48+1.78*pow(abs(tilt[0].x),5.));
  tint=vec4(mix(petal,gilt,hot),fade*unfold);
  VERTEX=point+v*size;
}
void fragment(){
  ALBEDO=tint.rgb;
  ALPHA=tint.a;
}
