shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform float night;
uniform float dusk;
uniform bool mountain=false;
uniform bool bell_pass=false;
uniform float pass_clock;
varying vec3 pos;

float dice(vec2 p) {
	return fract(53.1123*fract(dot(p,vec2(.06711056,.00583715))));
}

void vertex(){
	// Five paper folds hang from each odd socket. Use the original
	// material and the local rope profile so vertex order is irrelevant.
	if(bell_pass && COLOR.g>.66 && COLOR.b>.5 && COLOR.a<.1){
		vec3 p=VERTEX-vec3(-3610.,1310.,-5550.);
		if(abs(p.x)<450. && abs(p.z)<35.){
			float t=round((p.x+642.)/80.25)/16.;
			float socket=-12.-872.*t*(1.-t)+4.6*sin(144.51326*t);
			float fold=clamp(round((socket-7.-p.y)/16.2),.0,5.);
			float a=p.x*.006+pass_clock*1.93-fold*.42;
			float wave=sin(a)*.68+sin(1.73*a+.65)*.32;
			VERTEX.z+=fold*fold*(.59+.87*wave);
			VERTEX.x+=fold*1.4*sin(a*.85);
			VERTEX.y+=fold*fold*.24*(.5+.5*wave);
		}
	}
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 n=normalize(cross(dFdy(pos),dFdx(pos)));
	vec3 rd=normalize(pos-CAMERA_POSITION_WORLD);
	if(dot(n,rd)>0.)n=-n;
	vec3 key = normalize(vec3(.38,.247,-.892));
	vec3 daylight = mix(vec3(1.15,1.,.85),vec3(1.54,.63,.32),dusk);
	vec3 fill = mix(vec3(.33,.462,.63),vec3(.34,.22,.37),dusk);
	vec3 shading = (.67+.35*n.y)*fill+daylight*(.19+.94*max(0.,dot(n,key)));
	shading = mix(shading, vec3(.108,.158,.314)*(.64+.54*n.y+max(0.,dot(n,key))), night);
	vec3 timber = COLOR.rgb*COLOR.rgb;
	vec3 color = timber*shading;
	if(COLOR.a>.82) {
		color=timber*(3.4+2.6*night);
	} else if(COLOR.a>.35 && pos.y>20. && abs(n.y)<.15) {
		vec2 glass=vec2((pos.x*n.z-pos.z*n.x)*.226,pos.y*.235);
		vec2 loc=fract(glass);
		vec2 pattern=smoothstep(vec2(.09),vec2(.15),loc)*(1.-smoothstep(vec2(.87),vec2(.95),loc));
		float window=pattern.x*pattern.y;
		vec3 ray=reflect(rd,n);
		float light=pow(max(0.,dot(ray,key)),38.);
		float selected=step(.56,dice(floor(glass)+floor(pos.z*.003)));
		vec3 sunlit=mix(vec3(.025,.061,.123),vec3(.33,.546,.752),max(0.,ray.y))+.48*daylight*light;
		vec3 warm=mix(vec3(.49,.82,1.),vec3(1.,.54,.18),step(.63,dice(floor(glass*.07))));
		vec3 windows=mix(sunlit,vec3(.012,.025,.059)+warm*selected*1.73,night);
		float fade=1.-smoothstep(800.,5700.,length(pos-CAMERA_POSITION_WORLD));
		color=mix(color,windows,window*fade*.85)+night*selected*warm*.22*(1.-fade);
	} else if(n.y<.56) {
		color *= .945+.055*cos(pos.y*1.45+pos.x*.17);
	}
	if(bell_pass){
		vec3 p=pos-vec3(-3610.,1310.,-5550.);
		if(abs(p.z)<150. && abs(p.x)<810.){
			if(COLOR.a>.82){
				color=timber*vec3(2.3,1.81,1.13)*(1.+.34*night);
			}else if(COLOR.b>.5 && COLOR.g>.66 && abs(p.x)<450.){
				color=timber*vec3(.95,1.12,1.31)*(.52+.46*max(.0,dot(n,key)))*(1.-.66*night);
			}else{
				float rim=pow(max(.0,1.-abs(dot(-rd,n))),2.);
				float glint=pow(max(.0,dot(reflect(rd,n),key)),26.);
				color=timber*(vec3(.227,.238,.317)+vec3(1.22,.875,.468)*max(.0,dot(n,key)));
				color+=vec3(.48,.34,.18)*(.33*rim+glint)*timber.r;
				color*=1.-.67*night;
			}
		}
	}
	ALBEDO=mountain?valley_paint(color):color;
}
