shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec4 state;
uniform bool reversed;

float line(float n,float w){
	return 1.-smoothstep(w,w+max(.003,fwidth(n)),abs(n));
}

void fragment(){
	vec2 v=(UV-.5)*vec2(804.,568.);
	vec2 q=v/vec2(330.,235.);
	float t=state.x;
	float radius=length(q);
	float r=length(v)/235.;
	float a=atan(q.y,q.x+.000001);
	float b=atan(v.y,v.x+.000001);
	float lock=smoothstep(0.,1.,state.y);
	float f=state.w;
	float rim=line(radius-1.,.0085)+.64*line(radius-.965,.002);
	float pins=smoothstep(.76,.9,cos(48.*a))*smoothstep(.932,.946,radius)*(1.-smoothstep(1.,1.006,radius));
	float halo=exp(-abs(radius-.99)*20.)*.41;
	float iris=.18+(1.-lock)*.57;
	float teeth=smoothstep(-.43,-.38,cos(8.*b+1.6*t));
	float dial=line(r-iris,.005)*teeth+.64*line(r-iris*.95,.002);
	float ray=pow(.5+.5*cos(b*8.-.76*t),8.);
	float gap=length(v*vec2(.008,.16));
	float corona=exp(-r*7.)+ray*exp(-r*4.3)*1.45+exp(-gap)*1.14;
	float petals=line(r-.114-.027*cos(6.*b-1.4*t),.006);
	float ring=line(r-.28,.006)*smoothstep(.3,.34,cos(12.*b-t));
	float cross=abs(v.x)/56.+abs(v.y)/76.;
	float shard=line(cross-.89,.019)+.55*line(cross-.72,.006);
	float center=1.-smoothstep(.13,.32,cross);
	float sheen=.77+.23*cos(a*6.-t*2.);
	float charge=reversed?1.:state.z;
	vec3 tone=mix(vec3(1.5,.25,.033),vec3(.038,1.,1.42),charge);
	vec3 white=mix(vec3(1.34,.98,.57),vec3(.43,.88,1.28),charge);
	vec3 ornament=tone*(halo+(rim+pins)*sheen+corona*.82)+white*(petals+shard+ring+dial+center);
	ALBEDO=ornament;
	float near=smoothstep(23.,215.,length(VERTEX));
	ALPHA=(1.-smoothstep(1.03,1.19,radius))*near*smoothstep(0.,.2,t+.07)*(1.-smoothstep(.0,.59,f));
}
