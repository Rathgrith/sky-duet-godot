// Resolve the camera's first few metres after temporal reconstruction.
// The three rolling scales are anchored to the same advected cloud field.
#include "res://scenery/cloud_lane.gdshaderinc"
uniform sampler3D near_field : repeat_enable, filter_linear;
uniform vec4 near_origin; // cloud offset in metres, weather clock
uniform vec2 near_turn;
uniform vec3 near_air; // direct light, skylight, local water
uniform float near_focus = 0.;

vec4 near_mist(vec3 eye,vec3 dir,float distance_z,float edge){
    float time=near_origin.w;
    vec3 base=eye+near_origin.xyz;
    if(!eye_active)base.xz+=time*vec2(9.,2.);
    vec3 p=base+dir*41.;
    if(p.y<720.||p.y>=6410.)return vec4(0.);
    if(eye_active)p.xz=mat2(near_turn,vec2(-near_turn.y,near_turn.x))*p.xz;
    float level=clamp((p.y-720.)/5700.,.009,.991);
    float cover=textureLod(near_field,vec3(p.xz/26000.+.5,level),0.).r;
    cover=shaped_cloud(cover,eye.xz+dir.xz*41.);
    float sea=eye_active?0.:smoothstep(720.,1500.,near_origin.y)*(1.-smoothstep(460.,1580.,eye.y));
    float corridor=area==6?.86*(1.-smoothstep(2340.,3410.,eye.y)):0.;
    if(area==5)corridor=.525*(1.-smoothstep(2450.,3340.,eye.y));
    cover-=max(sea,corridor);
    if(cover<=.14)return vec4(0.);
    vec3 wisp=textureLod(lake_noise,p/170.+time*.013,0.).rgb;
    vec3 drift=textureLod(lake_noise,(base+dir*88.)/232.+.13*(wisp.gbr-.5),0.).rgb;
    vec3 scud=textureLod(lake_noise,(base+dir*158.)/396.+.154*(drift.brg-.5),0.).rgb;
    float rolls=dot(wisp-.48,vec3(.42,.31,.18))+dot(drift-.48,vec3(.6,.33,.32))+
                dot(scud-.48,vec3(.48,.42,.26));
    float puff=smoothstep(-.51,.53,rolls);
    vec3 mist=vec3(.52,.64,.87)*weather.x+vec3(.69,.36,.48)*weather.y+
              vec3(.18,.26,.48)*weather.z+vec3(.91,.68,.45)*weather.w;
    if(night>.5)mist=vec3(.049,.088,.188)+weather.y*vec3(.083,-.025,.018);
    mist*=mix(vec3(.42,.52,.73),vec3(1.14,1.06,.94),near_air.x)*(.67+.33*near_air.y);
    float contrast=.54+.55*smoothstep(.27,.63,near_air.z);
    vec3 vapor=mist*(.91+(puff-.5)*1.28*contrast);
    // Retain the web film curve's blue lift below the native ACES toe.
    vapor*=mix(vec3(.93,.976,1.035)+weather.y*vec3(.04,.06,.18),vec3(1.09,1.32,1.27),night);
    // Perspective depth is axial here. A face in front of the lens sees
    // a much shorter column than a cloud behind the pilot.
    float path=.052+.948*smoothstep(0.,170.,distance_z);
    float column=mix(1.,path,smoothstep(.066,.205,near_air.z));
    if(near_focus<0.)column=.35;
    else if(near_focus>0.)column=mix(.76,.136,smoothstep(.22,.62,near_focus/max(.001,distance_z)));
    float fog=smoothstep(.14,.6,cover);
    return vec4(vapor,column*clamp(fog*(.105+.265*puff+edge*.77),.0,.64));
}
