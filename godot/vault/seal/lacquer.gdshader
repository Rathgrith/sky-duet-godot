shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform float night;
uniform float strike;
uniform float life;
uniform float burst;
uniform float perfect;
varying vec4 ink;

mat2 turn(float t){
	float s=sin(t), c=cos(t);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex(){
	vec3 p=VERTEX;
	float n=UV2.x;
	float w=UV2.y;
	float m=length(p.xy);
	float time=clock*2.1;
	if(w>.5 && w<1.5){
		float f=smoothstep(220.,612.,abs(p.x));
		p.y+=f*18.*sin(time-m*.009);
		p.z+=f*36.*cos(time-m*.009);
	}else if(w>1.5 && w<2.5){
		p.x+=12.*sin(time*1.32+n*6.)*smoothstep(1.,60.,length(p.xy-UV));
	}else if(w>2.5 && w<3.5){
		p.xy=turn(.42*clock)*p.xy;
	}else if(w>3.5){
		p.y+=sin(clock*1.3+n*4.)*8.;
	}
	float hit=exp(-abs(m-(1.-strike)*660.)*.014)*step(.001,strike);
	p.z+=hit*28.;
	float at=clamp(burst-.18*(m/506.)-.06*n,0.,1.6);
	float k=1.-exp(-at*1.7);
	vec3 pivot=vec3(UV,0.);
	vec3 local=p-pivot;
	float v=fract(n*23.13);
	float h=fract(n*31.57);
	local.xy=turn(at*(v-.5)*9.)*local.xy;
	local.yz=turn(at*(h-.5)*6.2)*local.yz;
	vec2 dir=normalize(UV+vec2(.0001));
	p=pivot+local*(1.-smoothstep(.48,1.42,at));
	p.xy+=k*turn((n-.5)*1.55+perfect*.68)*dir*(120.+450.*v);
	p.y+=k*(perfect*210.+h*96.)-250.*at*at;
	p.z+=k*(h-.42)*515.;
	VERTEX=p;
	vec3 bright=mix(vec3(1.,.64,.21),vec3(.29,.84,1.),night);
	float sheen=pow(max(.0,cos(m*.014-clock*2.4+p.x*.003)),18.);
	vec3 pigment=COLOR.rgb*COLOR.rgb*.79*(1.+sheen*.40);
	float flash=hit+1.15*exp(-4.*at)*smoothstep(.0,.043,at);
	pigment+=bright*flash*.76+perfect*vec3(.5,1.,.9)*flash;
	float flicker=.39+.32*cos(n*47.+burst*22.);
	pigment+=bright*2.05*flicker*smoothstep(.1,.83,at);
	float near=smoothstep(58.,233.,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
	float opacity=COLOR.a*near*(1.-smoothstep(.42+n*.41,1.53,at));
	ink=vec4(pigment,opacity);
}

void fragment(){
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(ink.rgb,vec3(.0))):ink.rgb;
	ALPHA=ink.a;
}
