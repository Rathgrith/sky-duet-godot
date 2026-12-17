shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, fog_disabled, depth_draw_never;
uniform vec3 tint;
uniform float travel;
uniform float dissolve;
uniform float strength;
uniform float original;
varying vec3 local;
void vertex(){
	local=VERTEX;
	float shard=floor((local.x+local.z*.23)*1.83);
	float slide=sin(shard*16.13);
	VERTEX.x+=dissolve*(local.x*1.73+3.*slide);
	VERTEX.y+=dissolve*8.*slide;
	VERTEX.z+=dissolve*3.*cos(shard*26.7);
}
void fragment(){
	float rim=pow(1.-abs(dot(normalize(NORMAL),VIEW)),1.82);
	float panel=.5+.5*sin(local.z*.94-abs(local.x)*1.64+travel*2.3);
	vec2 facet=vec2(local.x*.45,local.z*.24);
	facet.y+=facet.x*.53;
	vec2 d=abs(fract(facet+.5)-.5);
	vec2 feather=min(fwidth(facet),vec2(.17));
	float wire=1.-min(smoothstep(.003,.013+feather.x,d.x),smoothstep(.003,.02+feather.y,d.y));
	float beam=pow(.5+.5*sin(.8*local.z+travel*5.7),9.);
	float code=pow(.5+.5*sin(abs(local.x)*8.3+local.z*.9+travel*8.),6.);
	vec3 ink=vec3(.005,.034,.109)+tint*(.104+.16*panel+.18*wire);
	vec3 glow=tint*(1.+beam)+vec3(1.14,1.54,1.71)*beam*beam;
	ALBEDO=mix(ink,glow,clamp(.23*beam+rim*.8+.24*code+.57*dissolve,0.,1.));
	ALPHA=clamp(strength*(.73+.22*rim+.11*wire-original*.18+.09*code),.0,1.);
}
