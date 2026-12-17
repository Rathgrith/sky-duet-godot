shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float kind;
uniform float radius;
uniform float halfBand;
uniform float height;
uniform float shift;
uniform float hand;
uniform float age;
uniform float opacity;
uniform float release;
uniform float span;
varying vec2 xy;
varying float depth;

void vertex(){
	xy=VERTEX.xy*span;
	depth=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
}

float stripe(float v,float w,float aa){
	return 1.-smoothstep(w,w+aa,abs(v));
}

void fragment(){
	vec2 uv=xy;
	float s,filigree,arc,centre,guide=0.;
	float aa=clamp(fwidth(uv.x)+fwidth(uv.y),.9,12.);
	if(kind<.5){
	  // Two brocade sashes. Moving threads run along the cut, never
	  // across the open gaps that the player has been shown.
	  vec2 crossed=vec2(uv.x+uv.y,uv.x-uv.y)*.70710678;
	  float r=length(uv);
	  float d=min(abs(crossed.x),abs(crossed.y));
	  s=max(d-halfBand,r-radius);
	  arc=max(abs(crossed.x),abs(crossed.y));
	  float ribbon=abs(mod(arc+age*80.,93.)-46.5);
	  filigree=stripe(ribbon+d*.87-36.,1.35,aa)*.76+
	           stripe(d-halfBand*.74,.88,aa)*.72;
	  centre=stripe(d,1.5,aa);
	  guide=stripe(s-13.,1.25,aa)*(1.-smoothstep(145.,280.,r))*
	        smoothstep(85.,123.,r);
	}else if(kind<1.5){
	  // A lunar calendar with two independent sets of orbiting ticks.
	  uv.y-=shift;
	  float r=length(uv),angle=atan(uv.y,uv.x+.0001)*hand;
	  s=max(halfBand-r,r-radius);
	  arc=r-age*45.;
	  float glyph=sin(12.*angle+1.7*age);
	  float petal=stripe(r-313.-glyph*87.,1.5,aa);
	  float tick=1.-smoothstep(.05,.22,abs(sin(48.*angle-3.8*age)));
	  filigree=petal+.6*stripe(r-313.+glyph*87.,1.,aa)+
	           tick*stripe(s+43.,16.,aa)*.9;
	  centre=stripe(r-162.,1.75,aa)+stripe(r-478.,1.5,aa);
	  guide=stripe(r-halfBand+14.,1.52,aa);
	}else{
	  // The two currents share the same sinusoid as tideY() in
	  // patterns.js. Only the interior decorative crests flow.
	  float centreY=shift*(1.+.53*sin(uv.x*.0064*hand));
	  float v=uv.y-centreY,d=abs(v);
	  s=max(halfBand-d,max(abs(uv.x)-radius,abs(uv.y)-height));
	  arc=uv.x*sign(v)+age*76.;
	  float wash=mod(d+sin(arc*.023)*17.+age*32.,75.)-37.5;
	  filigree=stripe(wash,1.1,aa)*.79+
	           stripe(wash+8.,.65,aa)*.49;
	  centre=stripe(d-halfBand-32.,1.15,aa);
	  guide=stripe(d-halfBand+14.,1.8,aa)*(1.-smoothstep(radius-80.,radius,abs(uv.x)));
	}
	if(s>44.&&guide<.01)discard;
	float inside=1.-smoothstep(-aa,aa,s);
	float border=stripe(s,2.1,aa);
	float rim=exp(-.094*abs(s));
	float weave=.5+.5*sin(arc*.035-6.1*age);
	vec3 accent=mix(vec3(1.85,.032,.088),vec3(.645,.018,1.28),.31+.28*sin(arc*.011+age));
	if(kind>1.5)accent=mix(vec3(1.66,.01,.17),vec3(.71,.038,1.63),step(0.,uv.y-shift));
	float strength=inside*(.23+.05*weave+.11*release)+rim*.48;
	vec3 ink=mix(vec3(.097,.001,.07),accent,.16+.12*release+rim*.45);
	float detail=clamp(filigree*.63+centre,0.,1.)*inside;
	vec3 color=mix(ink,accent*1.6,detail)+border*vec3(1.75,.32,.18);
	float alpha=strength+detail*.47+border*.66;
	color=mix(color,vec3(.045,2.48,2.34),guide);
	float distanceFade=smoothstep(15.,148.,depth);
	ALBEDO=color;
	ALPHA=min(1.,alpha+guide*.95)*opacity*distanceFade;
}
