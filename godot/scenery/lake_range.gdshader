shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform vec3 sun;
uniform float night;
#include "res://scenery/lake_air.gdshaderinc"
varying vec3 position;
varying vec2 column;
void vertex(){
    vec2 delta=CAMERA_POSITION_WORLD.xz;
    vec2 eye=delta*1750./sqrt(7200.*7200.+dot(delta,delta));
    position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    column=position.xz-delta+eye;
    position.y=textureLod(basin,column/44000.+.5,0.).g*7650.;
    VERTEX.y=position.y;
}
vec3 rangeColor(vec3 p,vec3 rd,float distance){
  vec3 n=normalAt(p.xz,true);
  vec3 grain=texture(lake_noise,p*.00089).rgb;
  vec3 veins=texture(lake_noise,p*.00391+grain*.42).rgb;
  vec3 l=normalize(n+.32*(veins-.48));
  float lit=max(.0,dot(l,sun));
  float freeze=smoothstep(3130.,3650.,p.y+(grain.g-.5)*920.+(veins.r-.5)*880.+(l.y-.73)*1550.);
  float dark=1.-smoothstep(1350.,1930.,p.y);
  vec3 basalt=mix(vec3(.041,.044,.071),vec3(.154,.115,.116),grain.x);
  vec3 color=mix(basalt,vec3(.67,.85,1.),freeze)*(.88+.47*(veins.y-.5));
  color*=vec3(.49,.55,.63)*(.57+.42*l.y)+vec3(2.39,1.64,1.07)*lit;
  // A narrow warm rim across ridges exposed to the rising sun.
  color+=vec3(.57,.26,.13)*lit*lit*(.38+.91*freeze);
  vec3 air=vec3(.091,.19,.37)+vec3(.17,.16,.13)*pow(lake_sat(dot(rd,sun)),8.);
  float mist=1.-exp(-(.000043*distance+.19*dark)*max(.54,1.28-p.y*.00017));
  float shore=1.-smoothstep(800.,1150.,p.y);
  color=mix(color,vec3(.028,.092,.09),shore*.72);
  if(night>.5){
    color*=vec3(.046,.095,.188);
    air=vec3(.013,.033,.087)+vec3(.019,.043,.062)*pow(lake_sat(dot(rd,sun)),8.);
  }
  // Integrate sub-pixel facets on the ice and distant scree.
  vec3 broad=mix(basalt*.51,vec3(.26,.37,.53),smoothstep(3090.,3720.,p.y));
  if(night>.5)broad*=vec3(.046,.095,.188);
  color=mix(color,broad,.22*smoothstep(4700.,16300.,distance));
  if(night<.5){
    vec3 incense=vec3(.227,.136,.116)*pow(max(0.,dot(rd,-sun)),3.);
    air+=incense*.20;
    color+=vec3(.022,.012,.021)*dark;
  }
  return mix(color,air,mist);
}

void fragment(){
    vec3 ray=position-CAMERA_POSITION_WORLD;
    float range=length(ray);
    float limit=night<.5 ? clamp((CAMERA_POSITION_WORLD.y-800.)*10000.,14500.,21600.) : 21600.;
    if(range>limit || range<2900. || position.y<798.)discard;
    ALBEDO=rangeColor(vec3(column.x,position.y,column.y),normalize(ray),range);
}
