shader_type spatial;
render_mode cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"

uniform sampler2D markings : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D roadGrain : filter_linear_mipmap, repeat_enable;
varying vec3 apron;
void vertex(){
    apron=vec3(VERTEX.xz,1050.-MODEL_MATRIX[3].z);
}
void fragment(){
    vec4 pavement=texture(markings,(apron.xy+vec2(216.,322.))/vec2(432.,400.));
    if(pavement.a<.46)discard;
    ALBEDO=pavement.rgb;
    EMISSION=pavement.rgb*vec3(.095,.093,.147);
    ROUGHNESS=.94;
    vec2 road=apron.xy;
     vec2 yardUV=road+apron.z*vec2(.51,1.);
     float stain=texture(roadGrain,yardUV/475.).r;
     float gravel=texture(roadGrain,yardUV/19.).r;
     float fleck=texture(roadGrain,yardUV/78.).r;
     float frost=smoothstep(5880.,7600.,apron.z-road.y+670.*(stain-.5));
     float chalk=smoothstep(.62,.82,ALBEDO.r);
     vec3 asphalt=ALBEDO*vec3(.79,.87,.93);
     asphalt*=clamp(.99+1.27*(gravel-.48)+.77*(stain-.5)+.76*(fleck-.48),.49,1.41);
     asphalt+=vec3(.06,.038,.015)*smoothstep(.57,.79,stain+gravel*.12);
     float lane=abs(mod(road.y+95.,90.)-45.);
     float bay=abs(abs(abs(road.x)-111.5)-47.5);
     float way=min(max(abs(road.x),road.y+20.),min(max(lane,road.y+31.),max(bay,lane-31.)));
     float drift=smoothstep(6.8,18.1,way+18.*(fleck-.5)+36.*(stain-.5));
     float slush=smoothstep(.44,.78,.36*gravel+.23*fleck+.41*stain);
     float cover=frost*clamp(.056+.22*slush+drift*(.51+.41*slush),0.,.92);
     vec3 ice=vec3(.44,.58,.74)*(.47+.57*gravel+.46*fleck);
     ALBEDO=mix(asphalt,ice,cover*(1.-.68*chalk));

	ALBEDO=valley_paint(ALBEDO);
	EMISSION=valley_paint(EMISSION);
}
