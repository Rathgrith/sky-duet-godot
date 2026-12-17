shader_type spatial;
render_mode cull_disabled;
uniform float windows;
varying vec3 hull;
varying vec3 axes;

void vertex(){
	hull=VERTEX;
	axes=abs(NORMAL);
}
void fragment(){
	vec2 deck=axes.y>max(axes.x,axes.z)?hull.xz:(axes.x>axes.z?hull.zy:hull.xy);
	deck.x=abs(deck.x);
	vec2 grid=vec2(12.,5.4);
	vec2 uv=deck/grid;
	float footprint=max(.055,max(length(dFdx(deck)),length(dFdy(deck))));
	uv.x+=.5*mod(floor(uv.y),2.);
	vec3 q=fract(floor(uv).xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	float alloy=fract((q.x+q.y)*q.z);
	vec2 tile=fract(uv)*grid;
	vec2 edge=min(tile,grid-tile);
	float seam=1.-smoothstep(.0,.14+footprint*.56,min(edge.x,edge.y));
	float fade=1.-smoothstep(.85,4.,footprint);
	vec3 paint=COLOR.rgb*COLOR.rgb;
	ALBEDO=paint*mix(1.,(.79+alloy*.41)*(1.-.58*seam),fade);
	METALLIC=.47;
	ROUGHNESS=.44+fade*(.21*(alloy-.62)+.13*seam);
	if(COLOR.a>.5){
		ALBEDO=vec3(.0);
		EMISSION=paint*6.8*windows;
	}
}
