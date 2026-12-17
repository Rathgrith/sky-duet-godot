shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_mix;
#include "res://scenery/valley_color.gdshaderinc"
// Valley fleet. The same deterministic field breaks up the stern trails,
// turbulent water, smoke and spray. All share the mission clock.
uniform sampler2D salt : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float night;
varying vec4 state;
varying vec2 local;
varying float height;
uniform float water;
void vertex(){
    state=INSTANCE_CUSTOM;
    local=VERTEX.xy;
    vec4 eye=MODELVIEW_MATRIX[3];
    vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
    height=MODEL_MATRIX[3].y-water+dot(VIEW_MATRIX[1].xy,local*size);
    eye.xy+=local*size;
    POSITION=PROJECTION_MATRIX*eye;
}
void fragment(){
     float r=dot(local,local);
     if(r>1.)discard;
     float life=state.x,seed=state.y,mode=state.z,opacity=state.w;
     float alpha;
     vec3 color;
     if(mode<.5){
       alpha=opacity*pow(1.-sqrt(r),3.);
       color=vec3(4.,.084,.017)+vec3(2.6,1.2,.35)*exp(-r*60.);
     }else{
       vec2 uv=.031*local+vec2(seed*.067,-clock*.016);
       vec4 a=texture(salt,uv*.57);
       vec4 b=texture(salt,1.82*uv+.022*a.rg);
       vec4 c=texture(salt,3.17*uv+.024*b.ab);
       float cloud=.48*a.g+.33*b.r+.19*c.b;
       float w=1.-smoothstep(.0,.98,r+.86*(cloud-.5));
       alpha=w*opacity*(1.-smoothstep(.58,.99,r));
       color=mix(vec3(.031,.027,.058),vec3(.19,.173,.2),cloud)*(1.-.55*night);
       if(mode<1.5){
         color+=vec3(.56,.08,.013)*(1.-life)*w*w*smoothstep(0.,22.,height);
       }else if(mode<2.5){
         color=vec3(2.96,.17,.007)+vec3(2.,2.12,.43)*smoothstep(.25,.85,w*cloud*1.67);
       }else{
         color=mix(vec3(.61,.78,1.),vec3(.12,.29,.44),night)*(.45+cloud);
       }
     }
     ALBEDO=valley_paint(color);
     ALPHA=alpha*smoothstep(0.,6.,height);
}
