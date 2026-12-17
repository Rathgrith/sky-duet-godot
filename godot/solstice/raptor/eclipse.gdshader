shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float moment;
uniform float energy;
uniform float opacity;
uniform float quiet;

float hash(vec2 p){
	vec3 x=fract(p.xyx*vec3(.1031,.11369,.13787));
	x+=dot(x,x.yzx+19.19);
	return fract((x.x+x.y)*x.z);
}
float n(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void fragment(){
	vec2 p=2.*UV-1.;
	float r=length(p);
	if(r>.995)discard;
	float t=moment;
	float angle=atan(p.y,p.x+.00001);
	vec2 d=p/max(.001,r);
	// A magnetic arch breaks into turbulence as it leaves the limb.
	vec2 flow=d*(4.1+6.*r-t*1.45);
	float heat=.55*n(flow)+.27*n(flow*3.1-t)+.18*n(flow*7.3+t*.51);
	vec2 brush=d*52.+flow*heat*2.+vec2(.18,-.21)*t;
	float streak=.6*n(brush)+.4*n(brush*2.21);
	float plume=pow(.5+.5*sin(angle*11.+heat*4.-t*1.7),3.);
	float rays=(.38+.64*streak)*(.25+.79*heat)+.35*plume;
	float edge=r-.449;
	float tail=max(.0,edge);
	float body=exp(-abs(edge)*31.);
	float hair=exp(-abs(edge)*155.);
	float flare=exp(-tail*(6.1+6.*(1.-rays)))*rays;
	float filaments=exp(-abs(edge-.042-.077*heat-.085*plume)*74.)*heat*heat;
	float dust=exp(-abs(edge-.246)*210.)*step(.35,fract(angle*7.63944+.27*t));
	float bead=exp(-abs(edge-.233)*106.)*pow(.5+.5*cos(angle*12.+t),6.);
	vec3 lava=mix(vec3(1.34,.085,.008),vec3(1.98,.82,.071),heat*heat);
	vec3 radiance=lava*(body*.88+1.39*flare+.78*filaments)*(.71+.4*energy)
		+hair*vec3(2.68,2.,1.26)+vec3(1.97,.69,.082)*(dust*.66+bead);
	float disc=1.-smoothstep(-.001,.005,edge);
	vec3 shadow=vec3(.008,.007,.016)+vec3(.24,.033,.009)*pow(r/.45,5.)*disc;
	vec3 ring=shadow+vec3(1.66,.39,.057)*(body*.51+hair);
	ALBEDO=mix(radiance,ring,disc);
	float outside=clamp(body+flare*2.78+.67*filaments+dust+.92*bead,.0,1.);
	ALPHA=opacity*mix(outside*quiet,.94,disc)*(1.-smoothstep(.815,.99,r));
}
