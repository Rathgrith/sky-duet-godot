shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never;
uniform float ember;
uniform float heat;
uniform float phase;
uniform float index;
uniform float blast;
varying float distance_;
void vertex(){distance_=length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);}

void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	if(r<.334 || r>1.)discard;
	float d=r-.572;
	float a=atan(p.y,p.x);
	float motion=phase*.91+index;
	float silk=sin(a*15.+motion+8.*d)+sin(2.*motion+a*9.+d*18.);
	float streak=pow(.5+.5*cos(a*12.-motion*.43),8.)*.27+.57;
	float fog=exp(-abs(d+.016*silk)*12.)*streak;
	float filament=exp(-abs(d+.008*silk)*153.);
	float outer=exp(-abs(d-.114+.019*sin(a*8.+motion))*63.);
	float petals=pow(max(.0,cos(a*4.)),7.);
	float glow=fog*(.17+ember*.29+blast)+filament*(.14+heat*.37+blast*.86)+outer*(.04+.21*ember);
	glow*=smoothstep(.338,.498,r)*(1.-smoothstep(.841,1.,r))*(.18+.94*ember+blast);
	glow+=petals*exp(-abs(r-.778)*14.)*ember*.16;
	vec3 tint=mix(vec3(1.44,.515,.047),vec3(2.14,.014,.001),ember);
	tint+=blast*vec3(.18,.16,.11);
	float att=smoothstep(120.,740.,distance_)*(1.-smoothstep(14200.,22200.,distance_));
	if(OUTPUT_IS_SRGB){tint=pow(tint,vec3(.79));glow=pow(max(.0,glow),.7);}
	ALBEDO=tint;
	ALPHA=glow*att;
}
