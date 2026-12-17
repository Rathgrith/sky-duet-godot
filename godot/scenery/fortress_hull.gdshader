// The original flying shrine keeps its hull coordinates for the armor
// seams, reflected gate light, lacquered roofs and individual lanterns.
shader_type spatial;
render_mode cull_disabled;
uniform float spin;
uniform bool silk = false;
varying vec3 hull;
varying vec3 axes;
varying float flutter;

float hash_tile(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void vertex(){
	hull=VERTEX;
	axes=NORMAL;
	flutter=1.;
	if(silk){
		float wave=TIME*3.9-UV.y*8.+COLOR.g*6.283185;
		float r=UV.y*COLOR.r*255.;
		VERTEX.x+=r*(.074*sin(wave)+.067*sin(.53*wave));
		VERTEX.y+=r*(.11*cos(wave)+.04*sin(wave*1.86));
		VERTEX.z+=r*(.09*cos(wave+.8)+.034*(UV.x-.5));
		flutter=.75+.21*cos(wave+UV.x*4.);
	}
	if(spin!=0.){
		float a=TIME*spin;
		mat2 roll=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy=roll*VERTEX.xy;
		NORMAL.xy=roll*NORMAL.xy;
	}
}
void fragment(){
	vec3 paint=COLOR.rgb*COLOR.rgb;
	vec3 armor=abs(axes);
	vec2 deck=armor.y>max(armor.x,armor.z) ? hull.xz : (armor.x>armor.z ? hull.zy : hull.xy);
	deck.x=abs(deck.x);
	vec2 grid=vec2(12.,5.4);
	vec2 uv=deck/grid;
	float footprint=max(.055,max(length(dFdx(deck)),length(dFdy(deck))));
	uv.x+=.5*mod(floor(uv.y),2.);
	float alloy=hash_tile(floor(uv));
	vec2 tile=fract(uv)*grid;
	vec2 edge=min(tile,grid-tile);
	float d=min(edge.x,edge.y);
	float seam=1.-smoothstep(.0,.14+footprint*.56,d);
	float fade=1.-smoothstep(.85,4.,footprint);
	float lip=(1.-smoothstep(.0,.12+footprint*.44,abs(d-.24)))*step(tile.y,2.7);
	float stud=1.-smoothstep(.04,.18+footprint*.28,length(edge-vec2(.94,.52)));
	float mottling=hash_tile(floor(deck*vec2(1.,8.)));
	float roof=step(86.,hull.y)*step(hull.z,-8.)*step(.45,armor.y);
	float ridge=1.-smoothstep(.04,.14+footprint*.5,abs(fract(deck.x/2.4)-.5)*2.4);
	float patina=(.79+alloy*.41+(.5-mottling)*.16)*(.96-.58*seam+.22*lip+.43*stud-.44*ridge*roof);
	vec3 base=paint*mix(1.,patina,fade)+vec3(fade*(lip*.023+stud*.045));
	vec3 p=vec3(abs(hull.x),hull.yz);
	float well=length(vec2(p.x,p.y-28.));
	float core=exp(-abs(well-82.)*.059)*smoothstep(138.,204.,p.z);
	vec2 port=p.x>201.?vec2(274.,19.):vec2(119.,94.);
	float arc=exp(-abs(length(p.xy-port)-55.)*.087)*smoothstep(52.,138.,p.z);
	float sweep=pow(.5+.5*cos(TIME*2.5-p.x*.06+p.y*.09),5.);
	float lantern=exp(-abs(fract((p.y-89.)/54.72+.5)-.5)*7.)*
		smoothstep(75.,97.,p.y)*(1.-smoothstep(47.,90.,p.x))*(1.-smoothstep(56.,103.,abs(p.z+76.)));
	float keel=(1.-smoothstep(-26.,12.,p.y))*smoothstep(54.,149.,p.z);
	vec3 spill=vec3(1.,.095,.017)*(.16+.25*sweep)*(arc+core)
		+vec3(1.,.31,.088)*lantern*.29+vec3(.035,.096,.16)*keel*(.6+.4*sweep);
	ALBEDO=base;
	METALLIC=.47;
	ROUGHNESS=.44+fade*(.21*(alloy-.62)+.13*seam);
	EMISSION=spill;
	if(silk){
		float gold=step(.45,abs(UV.x-.5))+step(.92,UV.y);
		ALBEDO=vec3(.18,.009,.014);
		EMISSION=flutter*mix(vec3(.31,.009,.02),vec3(.96,.49,.061),clamp(gold,0.,1.));
	}else if(COLOR.a>.5){
		ALBEDO=vec3(.0);
		EMISSION=paint*6.8;
	}
}
