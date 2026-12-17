#include "res://hangar/sky_return.gdshaderinc"
uniform vec4 laminate : source_color;
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float rim=1.-clamp(dot(n,VIEW),0.,1.);
	float horizon=exp(-abs(ray.y)*11.);
	float incidence=smoothstep(.06,.91,rim);
	float night=air_light.y;
	vec3 glass=mix(vec3(.72,.925,1.),vec3(1.,.77,.49),incidence);
	vec3 sky=sky_return(ray,.174);
	float clarity=mix(1.08,2.9,night)*(.85+.45*incidence);
	vec3 light=sky*clarity+mix(vec3(.038),vec3(.002),night)*horizon;
	vec3 indoor=mix(vec3(.021,.056,.104),vec3(.008,.022,.061),night);
	light=mix(indoor*(.64+horizon*1.44),light,air_light.w);
	ALBEDO=laminate.rgb;
	METALLIC=.31;
	ROUGHNESS=.174;
	CLEARCOAT=.89;
	CLEARCOAT_ROUGHNESS=.093;
	float amber=air_light.w*air_light.x*(1.-night)*(1.-air_light.z);
	glass=mix(glass,glass*vec3(1.63,1.22,.67),amber);
	EMISSION=glass*light*(.38+.77*rim);
#ifndef SOLID_WINDOW
	ALPHA=mix(.815,.987,rim*rim);
#endif
}
