shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
uniform bool amber;
uniform vec2 cue;
uniform int layer;

float band(float x,float width,float aa){
	return 1.-smoothstep(width,width+aa,abs(x));
}
void fragment(){
	vec2 p=UV*2.-1.;
	float aa=clamp(length(fwidth(p))*.69,.002,.20);
	float r=length(p);
	float a=atan(p.y,p.x);
	float f=cue.y;
	vec3 ink=amber ? vec3(1.,.40,.03) : vec3(.92,.04,.195);
	vec3 rim=amber ? vec3(1.,.83,.43) : vec3(1.,.44,.64);
	float coverage;
	vec3 col;
	if(layer==0){
		float count=amber?6.:4.;
		float rib=sin(a*count);
		float edge=.72+.12*cos(a*count);
		float leaves=band((r-edge)*.8,.013,aa)*smoothstep(.46,.82,r);
		float rimline=band(r-.89,.008,aa)*smoothstep(.35,.42,abs(rib));
		float petal=band(abs(r-.84)+.32*abs(rib)-.10,.014,aa);
		float glow=exp(-23.*abs(r-.79))*(.11+.18*f);
		float spots=smoothstep(.96,.984,cos(a*count*3.))*band(r-.72,.028,aa);
		coverage=clamp(leaves+rimline+petal+glow+spots,0.,1.)*(.5+.35*f);
		col=mix(ink,rim,clamp(spots+petal+.25*rimline,.0,1.));
	}else{
		float spokes=abs(sin((amber?6.:4.)*a));
		float ring=band(r-.63,.018,aa)+band(r-.80,.012,aa);
		float petal=band(abs(r-.57)+spokes*.28-.275,.025,aa);
		float ball=1.-smoothstep(.04,.26,r);
		float flare=exp(-5.*r)+ball+.37*exp(-13.*abs(r-.29));
		coverage=clamp(.8*ring+.6*petal+flare,0.,1.)*smoothstep(.03,.55,f);
		col=mix(ink,rim,clamp(.55*petal+.42*ring,.0,1.));
		col=mix(col,vec3(1.,.9,.7),clamp(flare,.0,1.));
	}
	ALBEDO=OUTPUT_IS_SRGB?sqrt(col):col;
	ALPHA=coverage;
}
