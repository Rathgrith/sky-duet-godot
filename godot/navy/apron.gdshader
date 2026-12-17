shader_type spatial;
uniform vec3 sky_bounce = vec3(0.);
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D markings : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float night_watch;
uniform vec4 sortie[2];
varying vec2 apron;
float spread(vec2 p){return exp2(-dot(p,p));}
void vertex(){
	apron=VERTEX.xz;
}
void fragment(){
	vec2 q=apron;
	float island=spread(vec2((q.x-30.)*.088,max(0.,abs(q.y-5.)-21.)*.18));
	float parked=0.;
	if(q.x<0.){
		float z=min(abs(q.y+67.),abs(q.y-clamp(floor((q.y+2.)/22.),0.,2.)*22.+13.));
		parked=spread(vec2((q.x+27.66)*.21,z*.153));
	}else parked=spread(vec2((q.x-27.23)*.21,min(abs(q.y+65.),abs(q.y-58.))*.153));
	vec3 color=texture(markings,UV).rgb*(1.-.66*island-.67*parked);
	vec2 lane=vec2((abs(q.x)-14.8)*.31,(mod(q.y+6.,12.)-6.)*.206);
	float cone=spread(lane);
	vec2 gantry=vec2((q.x-20.)*.145,(mod(q.y-1.,22.)-11.)*.088);
	float spill=spread(gantry)*(1.-smoothstep(20.,40.,abs(q.y)));
	vec3 glow=night_watch*(vec3(.009,.059,.103)*cone+vec3(.129,.056,.012)*spill);
	for(int i=0;i<2;i++){
		vec4 jet=sortie[i];
		vec2 d=q-jet.xz;
		float pressure=jet.w*(1.-smoothstep(30.,52.,jet.y));
		float body=spread((d-vec2(0.,-1.))*vec2(.232,.081));
		float wing=spread((d-vec2(0.,2.8-.21*abs(d.x)))*vec2(.103,.218));
		float occlusion=1.-.86*pressure*max(body,wing);
		color*=occlusion;
		glow*=occlusion;
		vec2 aft=vec2(abs(d.x)-1.85,d.y-15.);
		float haze=spread(aft*vec2(.257,.149))+.36*spread((aft-vec2(0.,6.))*vec2(.128,.062));
		glow+=pressure*vec3(.49,.125,.026)*haze*(.34+night_watch*.29);
	}
	ALBEDO=max(color,vec3(0.));
	EMISSION=glow+sky_bounce*ALBEDO;
	METALLIC=.18;
	ROUGHNESS=.81;
}
