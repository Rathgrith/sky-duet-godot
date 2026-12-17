uniform sampler2D chart : filter_linear, repeat_disable;
uniform sampler2D ocean : filter_linear_mipmap, repeat_enable;
uniform sampler3D volume : filter_linear, repeat_enable;
uniform vec3 sun;
uniform float wind;
uniform float dusk;
uniform float water_level;
uniform float night;
uniform vec4 weather;
uniform int area;
uniform float flash;
uniform vec2 deck;
uniform float lift;

vec4 relief_at(vec2 pos){
	return textureLod(chart,pos/(64.*705.)+.5,0.);
}

float elevation(vec4 data){
	return (dot(data.rg,vec2(65280.,255.))-16384.)*.125;
}

float sunlight(vec3 pos){
	vec2 offset = (max(0.,810.-pos.y+lift)/sun.y)*sun.xz;
	vec2 q = (pos.xz+offset+deck+wind*vec2(9.,2.))/26000.+.5;
	float shadow = textureLod(volume, vec3(q,clamp((pos.y-lift-720.)/5700.,.018,.98)),0.).g;
	return (.35+.65*shadow)*(1.-.53*weather.z);
}

vec3 sunlight_color(){
	vec3 sunlight=weather.x*vec3(1.23,1.09,.92)+weather.y*vec3(1.62,.71,.45)
		+weather.z*vec3(.46,.69,.98)+weather.w*vec3(1.68,.92,.47);
	return mix(sunlight,vec3(.31,.53,.96),night);
}

// Atmospheric travel to the first solid hit, shared by the port's
// height map and water so neither side of the beach picks a different sky.
vec3 marine_haze(vec3 ray,float range_m){
	if(night>.5)return vec3(.012,.033,.078)+vec3(.026,.012,.021)*weather.y;
	vec3 near_color=weather.x*vec3(.125,.266,.472)+weather.y*vec3(.27,.108,.202)+weather.z*vec3(.047,.081,.18)+weather.w*vec3(.57,.295,.169);
	vec3 air=weather.x*vec3(.31,.29,.33)+weather.y*vec3(.48,.18,.21)+weather.z*vec3(.084,.13,.24)+weather.w*vec3(.49,.41,.29);
	return near_color+air*smoothstep(8000.,54000.,range_m)+vec3(.051,.035,.018)*pow(max(0.,dot(ray,sun)),10.);
}
