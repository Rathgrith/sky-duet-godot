shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D inlay:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float moon;
uniform vec3 air_light=vec3(1.,1.,0.);
uniform vec3 mist;
uniform mat3 port=mat3(1.);
uniform mat3 starboard=mat3(1.);
uniform vec3 colorway:source_color=vec3(.78,.08,.05);
uniform vec3 lightway:source_color=vec3(1.,.45,.1);
uniform float charge=0.;
uniform float clock=0.;
uniform float trim=.65;
varying vec3 plate;
varying float span;
void vertex(){
	plate=VERTEX;
	float tag=UV2.x;
	span=step(.49,abs(tag));
	if(span>.5){
		vec3 p=vec3(tag*3.17,.51,-1.67);
		mat3 hinge=starboard;
		if(tag<0.)hinge=port;
		VERTEX=p+hinge*(VERTEX-p);
		NORMAL=hinge*NORMAL;
	}
}
void fragment(){
	vec2 q=vec2(abs(plate.x),plate.z);
	vec3 original=OUTPUT_IS_SRGB?COLOR.rgb:COLOR.rgb*COLOR.rgb;
	vec3 ink=texture(inlay,vec2(q.x/25.,(q.y+12.)/30.)).rgb;
	float wing=span*(1.-step(.5,UV.y))*smoothstep(1.8,4.,q.x);
	vec3 raw=mix(original,ink,wing*.87);
	float h=dot(raw,vec3(.38,.48,.14));
	float glass=step(.69,UV.y);
	vec3 graphite=vec3(.014,.025,.047);
	vec3 metal=mix(graphite,colorway,smoothstep(.037,.22,h));
	metal=mix(metal,vec3(.88,.91,.97),trim*smoothstep(.29,.77,h));
	float pattern=abs(q.x+.52*q.y-8.76);
	float edge=1.-smoothstep(.063,.15+fwidth(pattern),abs(pattern-2.49));
	float gold=1.-smoothstep(.14,.24+fwidth(pattern),abs(pattern-2.87));
	metal=mix(metal,vec3(.76,.415,.136),gold*wing);
	float crimson=smoothstep(.09,.49,raw.r-max(raw.g,raw.b));
	float glow=max(wing*edge,crimson*.38);
	// Restore a narrow border around the hand-painted leading-edge panels.
	float seam=smoothstep(.015,.12,abs(pattern-.91))*.17+.83;
	metal=mix(metal,metal*seam,wing);
	float rim=pow(1.-abs(clamp(dot(normalize(NORMAL),VIEW),-1.,1.)),3.);
	vec3 body=mix(metal,original*.8+vec3(.014,.036,.075),glass*.37);
	float hot=COLOR.a;
	vec3 luminous=lightway*(glow*(.3+charge*(1.1+.72*cos(.52*q.x-clock*6.)))+hot*(3.96+charge));
	float tr=1.-air_light.z;
	vec3 fill=mix(vec3(.136,.16,.24),vec3(.14,.085,.21),moon);
	vec3 bounce=body*fill+vec3(.008,.016,.037)*(.52+rim)+lightway*rim*.055;
	ALBEDO=body*air_light.x*tr*(1.-hot);
	ROUGHNESS=mix(.23,.67,UV.x);
	METALLIC=UV.y;
	SPECULAR=.5*min(1.43,air_light.x)*tr;
	EMISSION=mix(luminous+bounce*air_light.y,mist,air_light.z);
}
