shader_type spatial;
render_mode cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
varying vec3 glow;
varying vec3 paint;
varying vec4 exposureAt;

void vertex(){
    vec3 rgb=COLOR.rgb*COLOR.rgb;
    float lamp=step(.2,COLOR.a);
    vec3 charge=INSTANCE_CUSTOM.xyz;
    float peak=max(1.,(COLOR.a*255.-127.)/23.);
    vec3 site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(0.,1450.,1050.);
    exposureAt=vec4(site,smoothstep(.42,.86,abs(NORMAL.y))*smoothstep(21.,24.,VERTEX.y)*(1.-lamp));
    glow=lamp*rgb*peak*charge.x+vec3(1.65,1.33,.93)*charge.y;
    paint=rgb*mix(charge.z,.018,lamp);
}
void fragment(){
    ALBEDO=paint;
    METALLIC=.31;
    ROUGHNESS=.48;
    EMISSION=glow;
    vec2 uvWear=exposureAt.xz+vec2(.65,.4)*exposureAt.y;
     float wear=texture(patina,uvWear/81.).r;
     ALBEDO*=.78+.43*wear;
     if(exposureAt.w>.001){
       float pack=smoothstep(5880.,7600.,-exposureAt.z+670.*(wear-.5));
       float flake=texture(patina,uvWear/29.).r;
       float blanket=smoothstep(.21,.59,.44*wear+.56*flake);
       vec3 frost=vec3(.58,.71,.88)*(.66+.71*flake);
       ALBEDO=mix(ALBEDO,frost,pack*blanket*exposureAt.w);
     }

	ALBEDO=valley_paint(ALBEDO);
	EMISSION=valley_paint(EMISSION);
}
