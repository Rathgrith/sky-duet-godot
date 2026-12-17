shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform sampler2D basalt : filter_linear_mipmap, repeat_enable;
uniform sampler2D ocean : filter_linear_mipmap, repeat_enable;
uniform vec3 sun;
uniform float wind;

varying vec3 p;
varying vec3 slope;
void vertex(){
	p=VERTEX;
	slope=NORMAL;
}
void fragment(){
	vec3 eye=CAMERA_POSITION_WORLD-p;
	float dist=length(eye);
	vec3 v=normalize(eye);
	vec3 N=normalize(cross(dFdx(p),dFdy(p)));
	// CCW on one bank and CW on the opposite bank. Orient both towards
	// the viewer to keep the glint on the outward faces of the ice blocks.
	N*=sign(dot(N,v));
	float berg=UV.x;
	float peak=UV.y*(1.-berg);
	N=normalize(mix(N,slope,(.37+.47*peak)*(1.-berg)));
	vec2 uv=p.xz+vec2(.16,.54)*p.y;
	float fault=texture(rock,uv*.00081).r;
	float dust=texture(rock,uv*.0086).r;
	float grain=texture(rock,uv*.057).r;
	vec3 w=pow(abs(N),vec3(4.));
	w/=max(.0001,w.x+w.y+w.z);
	vec3 strata=p+vec3(.0,p.x*.08-p.z*.11+43.*fault,.0);
	vec3 q=strata*vec3(.0057,.0037,.0054);
	vec4 a=texture(basalt,q.zy);
	vec4 b=texture(basalt,q.xz);
	vec4 c=texture(basalt,q.xy);
	float ledge=a.b*w.x+b.b*w.y+c.b*w.z;
	vec3 bumps=vec3(.0,a.g-.5,a.r-.5)*w.x+vec3(b.r-.5,.0,b.g-.5)*w.y+vec3(c.rg-.5,.0)*w.z;
	vec3 normal=normalize(N+bumps*(.23+1.73*peak));
	// Blue glacial cores show through steep faces and dark crevasses.
	float crack=texture(rock,vec2(p.x*.011-.013*p.z,p.y*.005+.08*dust)).r;
	float seam=texture(rock,vec2((p.x+p.z)*.004,strata.y*.033+.12*crack)).r;
	float shelf=smoothstep(.17,.87,normal.y+fault*.3+bumps.y*.6);
	float snow=smoothstep(.41,.79,shelf+.24*dust+.16*ledge-.33*peak-.19*berg);
	float moraine=smoothstep(.33,.91,peak+fault*.19);
	float lit=max(.0,dot(normal,sun));
	float bounce=max(.0,dot(normal,normalize(vec3(-.53,.61,.31))));
	float rim=pow(1.-abs(dot(v,normal)),3.);
	vec3 blue=vec3(.014,.077,.139)*(.25+.33*crack+.68*seam);
	blue+=vec3(.0,.105,.146)*smoothstep(.48,.73,crack)*(.35+.65*ledge);
	vec3 stone=vec3(.005,.012,.037)*(.33+ledge*.98);
	vec3 wall=mix(blue,stone,moraine);
	vec3 cap=vec3(.066,.123,.218)*(.26+.63*fault+.37*dust+.29*grain+.26*ledge);
	vec3 ice=mix(wall,cap,snow);
	ice*=vec3(.36,.41,.53)+vec3(.82,1.24,1.55)*lit+vec3(.23,.52,.43)*bounce;
	ice*=1.-.39*berg*(1.-UV.y);
	ice+=vec3(.012,.067,.083)*(1.-moraine)*(.68+.26*crack);
	ice+=vec3(.023,.05,.09)*rim*(.33+snow);
	float glint=pow(max(.0,dot(reflect(-v,normal),sun)),43.);
	ice+=vec3(.21,.33,.42)*glint*(.41+.54*grain);
	float wash=texture(ocean,p.xz*.0037+wind*vec2(.001,-.003)).r;
	ice+=vec3(.013,.121,.174)*exp(-max(0.,p.y)*.049)*(.31+wash);
	float edge=smoothstep(.05,1.,1.-p.y*.24+.65*wash);
	ice+=vec3(.091,.163,.19)*edge*wash;
	float base=exp(-max(.0,p.y)*.0024);
	float haze=1.-exp(-dist*(.000073+.000036*base));
	vec3 fog=vec3(.017,.041,.097)+vec3(.013,.024,.035)*base;
	ALBEDO=mix(ice,fog,haze);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO=pow(max(vec3(0.),ALBEDO),vec3(1./2.2));
	#endif
}
