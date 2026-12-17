shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float clock;
uniform float night;
uniform float strike;
uniform float life;
uniform float burst;
uniform float perfect;
varying vec2 point;
varying float fade;

void vertex(){
	point=VERTEX.xy;
	VERTEX.z=-21.;
	fade=smoothstep(60.,208.,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
}
float band(float d,float w,float aa){
	return (1.-smoothstep(w-aa,w+aa,abs(d)))*min(1.,w/aa+.06);
}
float tick(float t){
	return abs(fract(t)-.5);
}

void fragment(){
	vec2 p=point;
	float t=clock;
	float r=length(p);
	float a=atan(p.y,p.x+.0001);
	float h=a*.15915494;
	float unit=max(.24,fwidth(r)*.57);
	float disk=1.-smoothstep(473.-unit,476.+unit,r);
	float swirl=cos(8.*a-r*.012+t*.87);
	float pulse=.5+.5*sin(t*2.7-6.*a);
	float arc1=r-403.+swirl*9.;
	float arc2=r-403.-swirl*9.;
	float resonance=band(r-136.,2.3,unit)+band(r-152.,1.65,unit)+band(r-356.,1.9,unit);
	float rim=band(r-456.,3.1,unit)+band(r-477.,4.3,unit)+band(r-499.,1.94,unit);
	float thread=band(arc1,2.2,unit)+band(arc2,2.2,unit);
	float wheel=band(r-264.,1.4,unit)+band(r-299.,1.4,unit);
	float rays=pow(max(.0,cos(a*32.+t*.13)),12.);
	float fan=band(r-288.,119.,unit)*(.21+.22*cos(a*32.+t*.13))*.43;
	float bars=band(tick(h*96.-t*1.2)*28.8,1.38,unit)*band(r-466.,8.8,unit);
	float spoke=band(tick(h*24.+t*.6)*77.,1.62,unit)*band(r-281.,19.,unit);
	float seam=band(tick(h*12.+t*.13)*134.,1.2,unit)*band(r-211.,54.,unit);
	float needles=band(tick(h*84.-t*1.05)*23.,1.2,unit)*band(r-279.,6.1,unit);
	float corona=exp(-abs(r-475.)*.035)+.5*exp(-abs(arc1)*.019)+exp(-abs(r-105.)*.019);
	float glass=.23*disk+.19*band(r-391.,91.,unit)+.29*band(r-465.,17.,unit)+.21*band(r-138.,13.,unit);
	float filigree=rim+bars*.82+thread*.86+resonance*.67+wheel*.53+needles*.43+spoke*.84+seam*.37;
	float phase=cos(12.*a+t*.15+r*.005);
	float w=exp(-abs(r-221.)*.010)*rays*.34;
	float shock=exp(-abs(r-(1.-strike)*721.)*.016)*step(.01,strike);
	vec3 tint=mix(vec3(.97,.088,.008),vec3(.098,.19,.98),night);
	vec3 base=mix(vec3(.14,.012,.016),vec3(.006,.019,.13),night);
	vec3 gleam=mix(vec3(1.,.68,.16),vec3(.31,.87,1.),night);
	vec3 shine=mix(gleam,vec3(1.,.97,.79),.39+.28*phase);
	float wash=corona*.35+w+fan;
	float beam=clamp(filigree,0.,1.);
	float alpha=glass+beam+wash+.82*shock;
	vec3 color=mix(base,tint,(.28+.16*pulse)+wash*.59);
	color=mix(color,shine*1.44,beam);
	color+=.69*gleam*corona+gleam*shock*1.8;
	// Radial cracks propagate from the core as its health drops.
	float step_angle=h*15.+.033*sin(r*.046+4.*a)+.014*cos(12.*a-r*.134);
	float sector=floor(step_angle);
	float split=band(fract(step_angle)*86.,2.1,unit);
	split*=1.-smoothstep(18.,132.,r-((1.-life)*541.-91.+sin(sector*24.)*122.));
	split*=smoothstep(.01,.26,1.-life)*disk;
	color+=shine*split;
	alpha+=split*.97;
	// Expanding shock, drifting sparks, and a second ring on a clean counter.
	float travel=1.-exp(-2.94*burst);
	float radius=49.+travel*813.;
	float df=r-radius;
	float spark=exp(-abs(df)*.056)+band(df,6.,unit);
	spark+=perfect*exp(-abs(r-radius*.79)*.031)*1.53;
	float dust=pow(max(.0,cos(a*84.+r*.03)),17.)*band(df+45.,61.,unit);
	float wave=(spark+dust)*smoothstep(.0,.1,burst)*(1.-smoothstep(.53,1.16,burst));
	float vanish=1.-smoothstep(.0,.45,burst-r*.00029);
	color+=wave*mix(gleam,vec3(.46,1.,.94),perfect*.68)*1.90;
	alpha=alpha*vanish+wave;
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(color,vec3(.0))):color;
	ALPHA=clamp(alpha,.0,1.)*fade;
}
