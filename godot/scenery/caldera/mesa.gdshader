shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D chart : filter_linear, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D basalt : filter_linear_mipmap, repeat_enable;
uniform float cell;
uniform float wind;
#include "res://scenery/caldera/aerosol.gdshaderinc"
varying vec3 p;
varying vec3 smooth_n;

vec2 relief(vec2 q){
	vec2 uv=q/(cell*vec2(textureSize(chart,0)))+.5;
	return textureLod(chart,uv,0.).rg;
}
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	smooth_n=vec3(.0,1.,.0);
	if(UV.x<.5){
		vec2 dx=vec2(cell,0.);
		VERTEX.y=relief(p.xz).x;
		p.y=VERTEX.y;
		smooth_n=normalize(vec3(relief(p.xz-dx).x-relief(p.xz+dx).x,2.*cell,relief(p.xz-dx.yx).x-relief(p.xz+dx.yx).x));
	}
}

void fragment(){
	vec3 delta=p-CAMERA_POSITION_WORLD;
	vec3 v=normalize(delta);
	float range=length(delta);
	float t=smoothstep(.0,1.,eclipse);
	float night=t*t;
	vec3 N=normalize(cross(dFdx(p),dFdy(p)));
	N*=-sign(dot(N,v));
	N=normalize(mix(smooth_n,N,.17+.83*UV.x));
	float shelves=UV.y;
	float fault=texture(grit,p.xz*.00058).r;
	float spots=texture(grit,(p.xz+vec2(16.,282.))*.00284).r;
	float grains=texture(grit,p.xz*.0297).r;
	// Triplanar joints on the vertical faces and stacked sediment seams.
	vec3 weights=pow(abs(N),vec3(5.));
	weights/=max(.0001,weights.x+weights.y+weights.z);
	vec3 q=p*vec3(.004,.0067,.004);
	q.y+=.031*q.x-.015*q.z+.113*fault;
	vec3 a=texture(basalt,q.zy).rgb;
	vec3 b=texture(basalt,q.xz).rgb;
	vec3 c=texture(basalt,q.xy).rgb;
	vec3 normal=vec3(.0,a.g-.5,a.r-.5)*weights.x+vec3(b.r-.5,.0,b.g-.5)*weights.y+vec3(c.r-.5,c.g-.5,.0)*weights.z;
	float facets=a.b*weights.x+b.b*weights.y+c.b*weights.z;
	float weathered=texture(grit,vec2(p.x-p.z*.67,p.y+.14*p.z)*.0081).r;
	float steep=(1.-smoothstep(.47,.94,N.y))*.68+UV.x*.32;
	float y=p.y+fault*42.+spots*6.7+p.x*.014-p.z*.009+34.*shelves;
	float seam=texture(grit,vec2((p.x+p.z)*.00074,y*.0123)).r;
	float stratum=sin(y*.026)+.67*sin(y*.153+shelves*.43)+.39*sin(y*.47);
	float slots=texture(basalt,vec2((p.x-p.z*.74)*.0047,y*.00061)).b;
	float cut=texture(grit,vec2((p.x+p.z)*.0029,y*.0016)).r;
	float bands=smoothstep(-.73,.86,stratum+seam*.48);
	float chalk=smoothstep(1.46,1.96,stratum+.44*(facets-.5));
	vec3 stone=mix(vec3(.318,.057,.019),vec3(.536,.121,.046),bands);
	stone=mix(stone,vec3(.69,.307,.141),chalk*.31);
	stone*=.19+weathered*.41+seam*.27+facets*.41+.09*shelves;
	stone*=.48+.64*slots+.38*cut;
	stone*=.57+.43*smoothstep(.083,.56,slots+.33*cut);
	// Fine crests are confined to the flats. Fade below pixel size so
	// a low, banked pass does not cause shimmering over the desert.
	float contour=p.x*.019+p.z*.042+fault*8.7+spots*1.92;
	float ridge=sin(contour)+.43*sin(2.*contour+1.4);
	float drift=texture(grit,vec2(p.x*.00035-.00021*p.z,contour*.0057)).r;
	float silk=texture(grit,vec2(p.x*.00112,contour*.037+spots*.13)).r;
	ridge*=1.-smoothstep(.39,2.35,fwidth(contour));
	float dunes=smoothstep(.18,.86,fault+.22*spots);
	float wash=abs(p.x-1270.*sin(p.z*.00043)-520.*cos(p.z*.00096)+(spots-.5)*213.);
	float river=1.-smoothstep(146.,375.,wash);
	vec3 sand=mix(vec3(.502,.158,.053),vec3(.776,.308,.112),dunes);
	sand=mix(sand,vec3(.308,.112,.077)*(.67+.67*spots),river*.84);
	sand*=.36+.19*grains+.23*spots+.34*facets+.096*ridge+.29*drift+.221*silk;
	vec3 color=mix(sand,stone,clamp(steep*1.37+UV.x*.33,0.,1.));
	color*=.82+.24*spots+.17*grains;
	// Sheltered rock feet darken before the airborne dust is applied.
	float base=relief(p.xz).r;
	color*=1.-.38*UV.x*exp(-max(.0,p.y-base)*.011);
	vec3 face=normalize(N+normal*(.38+steep*1.54));
	float grazing=max(.0,dot(face,sun));
	vec2 slant=vec2((p.x+.25*p.z)*.8,p.z);
	float shadow_h=relief(slant+vec2(.0,-12.+12.*spots)).g;
	float sunlight=smoothstep(-42.,19.,p.y-shadow_h+27.+11.*facets);
	float light=(.115+1.07*grazing)*sunlight;
	float top=clamp(.28+.74*face.y,.12,1.);
	vec3 sky=mix(vec3(.26,.237,.352),vec3(.086,.11,.236),night);
	vec3 bounce=mix(vec3(.037,.028,.051),vec3(.011,.024,.055),night);
	vec3 direct=mix(vec3(2.71,1.674,.985),vec3(1.549,.621,.55),night);
	vec3 radiance=color*(sky*(.43+.57*top)+light*direct)+bounce*(.45+.31*top);
	// A thin front of airborne sand travels above the lee of each mesa.
	float mist=texture(grit,(p.xz+wind*vec2(22.,-8.))*.00039+spots*.117).r;
	float foot=exp(-max(.0,p.y-238.)*.00265);
	float haze=1.-exp(-range*(.000046+.000039*foot));
	haze+=.09*foot*smoothstep(.47,.85,mist)*smoothstep(150.,2200.,range);
	float outer=smoothstep(18000.,25700.,length(p.xz));
	haze=max(haze,outer);
	float distance_tint=smoothstep(7300.,20500.,range);
	vec3 dust=mix(vec3(.57,.184,.067),vec3(.163,.041,.079),night);
	vec3 air=mix(dust,atmos(v),max(outer,distance_tint*.83+.17));
	ALBEDO=display_color(mix(radiance,air,min(1.,haze)));
}
