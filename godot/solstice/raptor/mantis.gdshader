shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D inlay : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 air_light=vec3(1.,1.,0.);
uniform vec3 mist;
uniform mat3 port;
uniform mat3 starboard;
uniform float moon;
varying vec3 plate;
varying float wing;

void vertex(){
	plate=VERTEX;
	float id=UV2.x;
	wing=float(abs(abs(id)-1.)<.1);
	// The scythes hang under a folded shoulder. Keep the original
	// moving wing sockets, the trailing feathers and their navigation lights.
	float fold=max(0.,VERTEX.y-2.9);
	VERTEX.y-=fold*.57;
	VERTEX.z+=fold*1.62;
	if(fold>.0){
		NORMAL.y=(NORMAL.y-1.62*NORMAL.z)/.43;
		NORMAL=normalize(NORMAL);
	}
	if(wing>.5){
		vec3 origin=vec3(id*3.17,.51,-1.67);
		mat3 hinge=starboard;
		if(id<0.)hinge=port;
		VERTEX=origin+hinge*(VERTEX-origin);
		NORMAL=hinge*NORMAL;
	}
}

void fragment(){
	vec2 q=vec2(abs(plate.x),plate.z);
	vec3 body=COLOR.rgb*COLOR.rgb;
	vec3 insignia=texture(inlay,vec2(q.x/25.,(q.y+12.)/30.)).rgb;
	vec3 pigment=mix(body,insignia,wing*(1.-step(.5,UV.y))*smoothstep(1.9,4.,q.x)*.89);
	float level=dot(pigment,vec3(.36,.45,.19));
	vec3 carbon=vec3(.006,.017,.038);
	vec3 sea=vec3(.006,.169,.172);
	vec3 mint=vec3(.033,1.12,.72);
	vec3 paint=mix(carbon,sea,smoothstep(.02,.34,level));
	paint=mix(paint,vec3(.33,.53,.54),smoothstep(.38,.84,level)*.81);
	float key=abs(q.x-8.8+.72*q.y);
	float mark=abs(abs(key-3.05)-.38);
	float luminous=1.-smoothstep(.06,.149+fwidth(mark),mark);
	luminous=max(luminous,smoothstep(.57,.83,pigment.r-pigment.g));
	paint=mix(paint,vec3(.013,.69,.53),luminous);
	float grazing=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),3.);
	float fog=air_light.z;
	ALBEDO=paint*air_light.x*(1.-fog);
	EMISSION=mix(paint*(.14+.21*grazing)*air_light.y+mint*(luminous*.39+COLOR.a*3.+.063*grazing),mist,fog);
	METALLIC=.33+.29*UV.y;
	ROUGHNESS=mix(.29,.55,UV.x);
}
