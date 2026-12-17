shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float phase=0.;
uniform float opened=0.;
void fragment(){
	vec2 v=UV*2.-1.;
	float r=length(v);
	float a=atan(v.y,v.x);
	float pin=.5+.5*cos(12.*a+phase*2.);
	float rim=abs(r-.69);
	float fil=.5+.5*cos(84.*r+phase*5.-sin(a*4.-phase));
	float core=(1.-smoothstep(0.,.68,r))*(1.-opened);
	float rays=pow(pin,9.)*(1.-smoothstep(0.,.39,rim));
	float halo=.52*exp(-rim*13.)+1.18*exp(-rim*210.);
	float ring=1.-smoothstep(.003,.011,abs(r-.51-.032*cos(3.*a+phase)));
	vec3 tint=mix(vec3(1.,.19,.055),vec3(.07,.75,1.),opened);
	ALBEDO=tint*(1.2+.8*pin);
	ALPHA=clamp(halo+core*(.61+.39*fil)+.39*rays+ring*.59,0.,1.);
}
