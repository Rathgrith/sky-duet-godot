shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform float night;
varying vec3 p;
varying vec3 n;
varying vec3 relative;
varying float shine;

void vertex(){
	p=VERTEX;
	n=NORMAL;
	shine=CUSTOM0.x;
	float r=length(p.xz);
	vec2 q=CAMERA_POSITION_WORLD.xz/3700.;
	vec2 offset=-2550.*q*inversesqrt(1.+dot(q,q));
	offset*=smoothstep(0.,6450.,min(r-12000.,34000.-r));
	relative=vec3(p.x,p.y-CAMERA_POSITION_WORLD.y,p.z);
	relative.xz+=offset;
	VERTEX=vec3(relative.x+CAMERA_POSITION_WORLD.x,p.y,relative.z+CAMERA_POSITION_WORLD.z);
}

void fragment(){
	float y=p.y;
	vec3 sun=vec3(.381,.247,-.892);
	vec3 ray=normalize(relative);
	float d=length(relative),sunward=max(.0,dot(ray,sun));
	float bank=texture(rock,(p.xz+TIME*vec2(18.,6.))/12300.).r;
	float wisps=texture(rock,(p.xz+TIME*vec2(3.,11.))/4880.+bank*.17).r;
	float swell=bank*.64+wisps*.36-.48;
	float lower=smoothstep(5.,760.,y+swell*970.);
	float upper=1.-smoothstep(4550.,7150.,CAMERA_POSITION_WORLD.y);
	float edge=1.-smoothstep(30700.,33500.,d);
	float a=lower*upper*edge;
	if(a<.003)discard;
	vec3 N=normalize(n);
	vec3 face=normalize(cross(dFdx(p),dFdy(p)));
	N=normalize(mix(N,face*sign(face.y),.27));
	vec2 stone=p.xz+vec2(.623,-.342)*y;
	float layer=texture(rock,stone/3590.).r;
	float crag=texture(rock,(stone+layer*350.)/1597.).r;
	float fine=texture(rock,(stone+crag*78.)/520.).r;
	vec2 g=vec2(p.x+p.z*.53,y*.92-p.z*.08+p.x*.21);
	float lines=texture(rock,(g+layer*148.)*vec2(.00089,.00137)).r;
	vec3 L=normalize(N+vec3(crag-.5,fine-.5,lines-.5)*1.23);
	float morning=clamp(dot(L,sun)*1.1+.086,0.,1.);
	float rough=.4*layer+.31*crag+.19*fine+.1*lines;
	// Striated snow melts first on sun-facing cliffs. Retain narrow ice
	// tongues in steep gullies below the main snow line.
	float height=y+960.*(L.y-.64)+3100.*(rough-.48)-356.*morning;
	float ice=smoothstep(2600.,3410.,height)*smoothstep(.03,.64,L.y+.48*(crag-.5));
	float scatter=smoothstep(1700.,2700.,height)*smoothstep(.545,.66,rough);
	ice=max(ice,.53*scatter);
	float rim=pow(1.-clamp(dot(N,-ray),0.,1.),3.);
	vec3 cliff=mix(vec3(.016,.018,.044),vec3(.088,.054,.077),smoothstep(.22,.7,rough));
	vec3 col=mix(cliff,vec3(.185,.218,.402),ice)*(.58+.48*N.y);
	col*=clamp(.95+1.85*(rough-.47),.51,1.37);
	col+=vec3(1.38,.47,.264)*(.152+.9*ice)*morning*(.58+.88*lines);
	col+=vec3(.95,.318,.157)*(.07+.81*ice)*rim*pow(sunward,7.);
	float horizon_depth=smoothstep(13200.,31900.,d);
	float low=1.-smoothstep(730.,3180.,y+swell*3200.);
	vec3 tilt=vec3(.124,.068,.154)+vec3(.358,.136,.092)*pow(sunward,4.);
	vec3 air=mix(tilt,vec3(.246,.117,.212),low*.5);
	float foothill=1.-smoothstep(15200.,18500.,d);
	float footMist=1.-smoothstep(890.,1820.,y+swell*1620.);
	vec3 inversion=vec3(.386,.188,.259)+vec3(.311,.15,.087)*pow(sunward,5.);
	vec3 bottom=mix(vec3(.028,.047,.097),vec3(.182,.084,.107),clamp(morning+rough*.2,.0,1.));
	float haze=clamp(.114+horizon_depth*.51+low*.43,.0,.93);
	col=mix(col*shine,air,haze);
	col=mix(col,bottom*shine,foothill*.76);
	float mist=mix(1.-smoothstep(1200.,2810.,y+swell*2140.),footMist,foothill);
	col=mix(col,inversion,mist*(.45+.31*foothill));
	a*=.981-.26*low-.13*horizon_depth+.158*foothill;
	a=clamp(a,0.,1.);

	if(night>.5)col=col*vec3(.137,.142,.267)+vec3(.004,.002,.012);
	// The cloud pass reads solid depth so the mountain faces can eclipse a cloud.
	vec3 under=mix(vec3(.213,.119,.174),vec3(.028,.025,.077),night);
	ALBEDO=mix(under,col,min(1.,a+.16));
	ALBEDO=valley_paint(ALBEDO);
}
