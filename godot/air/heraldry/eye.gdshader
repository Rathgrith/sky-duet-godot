shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix, fog_disabled;
uniform float clock;
uniform float progress;
uniform float strength;
uniform float blade; // 0 = observe, 1 = return
varying vec2 q;
void vertex(){q=VERTEX.xy;}
float ink(float d,float w,float a){return 1.-smoothstep(w,w+a,abs(d));}
void fragment(){
	float r=length(q);
	if(r>1.)discard;
	float aa=max(.004,fwidth(r));
	float a=atan(q.y,q.x+.000001);
	float half_open=max(.03,.68*progress);
	float rim=abs(q.y)+half_open*pow(abs(q.x)/.96,1.79)-half_open;
	float lid=ink(rim,.011,aa);
	float radius=.5*progress;
	float stop=1.-smoothstep(.0,.012,rim);
	float pupil=length(vec2(q.x*3.72,q.y));
	float teeth=.38+.62*smoothstep(-.36,.42,cos(16.*a+clock*1.63));
	float ring=ink(r-radius,.024,aa);
	float inner=ink(r-radius*.79,.017,aa)*teeth;
	float pin=ink(pupil-radius*.63,.023,aa);
	float orbit=ink(r-.83,.009,aa)*(.24+.76*smoothstep(.0,.24,cos(12.*a-clock*1.72)));
	float haze=.37*exp(-abs(rim)*18.)+.23*exp(-abs(r-radius)*14.);
	float line=max(lid,max(pin,inner+ring)*stop);
	float fill=.13*stop+.27*stop*(1.-smoothstep(.0,.42,pupil));
	if(blade>.5) {
		float slice=smoothstep(.45,.86,cos(8.*a+clock*5.3+5.8*r));
		line=max(ink(r-.43,.014,aa),ink(r-.45-progress*.42,.018,aa)*teeth);
		haze=.37*exp(-abs(r-.43)*13.);
		fill=.25*slice*smoothstep(.08,.54,r)*(1.-smoothstep(.56,.87,r));
	}
	vec3 color=mix(vec3(.012,1.2,.61),vec3(1.92,.083,.24),blade);
	ALBEDO=color*(.37+.8*line)+vec3(.76,.94,1.)*line*line;
	ALPHA=strength*clamp(line+fill+haze+.62*orbit,.0,1.);
}
