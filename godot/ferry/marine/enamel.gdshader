shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 trim;
uniform float hull; // 1 for ferries, 0 for towers
uniform float phase;
uniform float lit;
uniform float hit;
uniform float damage;
uniform float clock;
uniform float cycle;
uniform vec3 beacon;
varying vec3 local;
varying vec3 face;
varying vec3 normal_world;

vec3 srgb(vec3 v){
	if(!OUTPUT_IS_SRGB)return v;
	return mix(12.92*v,1.055*pow(max(v,vec3(0.)),vec3(1./2.4))-.055,step(vec3(.0031308),v));
}
void vertex(){
	local=VERTEX;
	face=NORMAL;
	normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float bit(vec2 id){
	vec3 p=fract(id.xyx*vec3(.1043,.1031,.1087));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment(){
	vec3 eye=normalize(CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(local,1.0)).xyz);
	vec3 n=normal_world*sign(dot(eye,normal_world));
	float fresnel=pow(max(0.,1.-dot(eye,n)),4.);
	vec3 moon=normalize(vec3(.53,.84,-.64));
	float shadow=clamp(dot(n,moon)*.57+.56,.0,1.);
	float bevel=abs(n.y);
	int mode=int(UV.x+.5);
	float y=local.y;
	float x=abs(face.z)>.71?local.x:local.z;
	float side=abs(face.z)>.71?local.z:local.x;
	vec3 white=vec3(.82,.9,.98);
	vec3 hot=vec3(1.64,.749,.237);
	vec3 ice=vec3(.12,.74,1.64);
	vec3 paint=white;
	vec3 lamp=vec3(.0);
	float power=(1.-damage*.7)*lit;
	// Dark cured steel, blue snow shadows and warm cabin glass.
	if(mode==1)paint=vec3(.20,.29,.39);
	if(mode==2)paint=vec3(.017,.028,.063);
	if(mode==3)paint=vec3(.04,.117,.24);
	if(mode==4)paint=trim;
	if(mode==5){
		vec2 plank=vec2(local.x*2.4,local.z*.19);
		plank.y+=floor(plank.x)*.34;
		paint=vec3(.47,.26,.19)*(.66+.38*bit(floor(plank)));
	}
	if(mode==6 || mode==7){
		float cabin=mode==7?1.:0.;
		vec2 uv=vec2(x*(mode==7?.32:.46),y*.1);
		float d=bit(vec2(floor(uv.x),floor((y-19.)/3.4))+phase);
		float frame=1.-smoothstep(.37,.44,abs(fract(uv.x)-.5));
		if(mode==7){
			frame*=smoothstep(.08,.17,fract((y-19.)/3.4))*(1.-smoothstep(.60,.7,fract((y-19.)/3.4)));
		}
		float distant=smoothstep(.24,2.,fwidth(uv.x));
		frame=mix(frame,.63-.22*cabin,distant);
		paint=mix(vec3(.017,.052,.112),white,(1.-frame)*(.41+cabin*.48));
		vec3 window=mix(hot,ice,smoothstep(.82,.89,d));
		if(mode==6 && y>24.)window=mix(ice,hot,smoothstep(.68,.79,d));
		float blind=.75+.25*smoothstep(.06,.1,abs(fract(uv.x)-.5));
		float glow=mix(.012,.15+.43*abs(sin(d*52.)),step(.16+.32*damage,d))*blind;
		glow=mix(glow,.28,distant);
		lamp=window*frame*glow;
		power*=hull>.5?1.:.44+.56*lit;
	}
	if(mode==8){paint=trim;lamp=mix(trim,white,.32)*1.88;}
	if(mode==9){paint=white;lamp=hot*1.85;}
	if(mode==10){
		paint=vec3(.92,.048,.029);
		if(y>122. || (hull>.5 && y>29.))lamp=vec3(4.,.05,.022)*(.2+.8*cycle);
	}
	if(mode==11)paint=vec3(1.,.21,.012);
	if(mode==12)lamp=beacon;
	if(mode==13){
		paint=vec3(.02,.23,.36);
		lamp=beacon*(.83+cycle*.4+lit*1.85)*(.81+.19*cos(y*9.5));
		power=1.;
	}
	if(mode==14){
		float progress=clamp((lit-(y-18.)*.0091)*5.5,.0,1.);
		paint=vec3(.1,.2,.28);
		lamp=beacon*(.05+progress*2.14)*(.72+.28*cycle);
		power=1.;
	}
	if(mode==15){paint=white;lamp=vec3(.29,.76,1.28);}
	if(mode==16){paint=white;lamp=vec3(.02,2.5,.52);}
	if(mode==17){paint=white;lamp=vec3(.67,.89,1.15);}
	if(mode==18)paint=white*1.62;
	vec2 surface=vec2(x,side+y);
	vec4 grit=texture(noise_tex,surface*.032);
	vec4 frost=texture(noise_tex,surface*vec2(.0089,.0019));
	float grain=.56*grit.g+.44*frost.a;
	float waterline=.52+.48*smoothstep(.0,5.8,y);
	vec3 light=vec3(.052,.082,.165)+shadow*vec3(.21,.265,.35);
	light+=vec3(.072,.22,.25)*max(0.,-n.x)*.55;
	light*=.78+.31*grain+.08*frost.r;
	// The bridge cap, gallery lips and cabin overhangs cast short, baked
	// contact shadows on the metal immediately below each opening.
	float under=1.-bevel;
	if(hull>.5){
		float recess=max(0.,fract((y-19.)/3.4)-.53);
		float level=1.-smoothstep(29.,31.,y);
		float wall=under*smoothstep(15.,20.,y)*level;
		light*=1.-wall*recess*.79;
		if(y<13. && mode==3){
			float line=fract(x*.116+.25*floor(y*.349));
			light*=.82+.18*smoothstep(.0,.025,line)+.22*grit.r;
		}
	}else{
		float joint=fract(y*.5);
		float frostline=smoothstep(.72,.93,frost.g+.2*grit.a-.27);
		float salt=(.7+.3*smoothstep(.0,.06,joint))*(.89+.24*frost.r);
		light*=mix(1.,salt,under);
		paint=mix(paint,white,.62*frostline);
	}
	float edge_snow=smoothstep(.5,.94,bevel)*smoothstep(.65,.97,grit.a+.19*frost.r);
	paint=mix(paint,white,.26*edge_snow);
	float sheen=pow(max(dot(reflect(-eye,n),moon),.0),49.);
	vec3 color=paint*light*waterline+vec3(.19,.32,.5)*(.43*sheen+.15*fresnel);
	if(hull>.5){
		float window=pow(.5+.5*cos(x*1.48),2.)*(1.-bevel)*smoothstep(-81.,-53.,local.z);
		color+=vec3(.27,.112,.041)*exp(-abs(y-16.5)*.37)*window*power;
		float scorch=length((local-vec3(7.,27.,23.))*vec3(.75,.72,.69));
		float burn=damage*(1.-smoothstep(6.,22.,scorch+2.*grain));
		color*=1.-.73*burn;
		color+=vec3(.89,.146,.013)*burn*(.43+.19*sin(clock*18.));
		color+=vec3(1.62,.45,.07)*hit;
	}else{
		color+=beacon*exp(-abs(y-108.)*.13)*(.025+lit*.16);
	}
	ALBEDO=srgb(color+lamp*power);
}
