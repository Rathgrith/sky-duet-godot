shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float radius;
uniform float halfBand;
uniform float slope;
uniform float pitch;
uniform float opacity;
uniform float age;
uniform float charge;
uniform float fire;
varying vec3 local;
varying vec3 eye;

void vertex(){
	local=vec3(VERTEX.x*radius,VERTEX.y*halfBand*1.67,VERTEX.z);
	VERTEX=vec3(local.x,local.y+slope*local.x+pitch*local.z,0.);
	eye=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	float x=local.x,d=abs(local.y),v=d/halfBand;
	float aa=clamp(fwidth(local.y),.42,4.);
	float edge=1.-smoothstep(.65,1.8+aa,abs(d-halfBand));
	float inside=1.-smoothstep(halfBand-aa,halfBand+aa,d);
	// Charge travels in from both ends before the sheet detaches.
	float k=abs(x)/radius;
	float flow=abs(x)*.038+age*7.+local.z*1.9;
	float swell=.5+.5*sin(flow+.73*sin(flow*1.79));
	float surge=smoothstep(.93,1.08,k+charge);
	float delay=(local.z+1.)*.18;
	float pulse=smoothstep(delay,delay+.64,fire);
	float heat=.25+.45*charge+.27*surge+.41*pulse;
	float breadth=(.048+.064*surge+.104*pulse)*halfBand;
	float core=1.-smoothstep(breadth*.33,breadth+aa,d);
	float corona=exp(-v*(5.7-2.*pulse));
	float gleam=exp(-abs(v-.95)*7.);
	float ripple=sin(flow*.75+v*4.+sin(flow*.62));
	float filament=1.-smoothstep(.36,1.14+aa,abs(d-halfBand*(.47+.15*ripple)));
	float gleaming=filament*(.18+.37*swell);
	float film=.5+.5*sin(x*.009+age*.84+local.y*.09);
	vec3 purple=mix(vec3(.048,.05,1.7),vec3(.76,.028,1.56),film);
	vec3 light=purple*(.14+.27*corona+gleaming+.36*gleam);
	light+=vec3(.016,.28,2.72)*corona*heat;
	light+=vec3(.22,.92,1.84)*gleaming;
	light+=vec3(.94,.56,2.8)*edge;
	light+=vec3(2.36,3.37,3.8)*core*heat;
	float density=(.16+.13*charge+.12*pulse)*inside+.62*gleam+.76*corona+edge+gleaming;
	// Keep the aiming point readable against the white filament.
	float focus=smoothstep(.028,.23,length(eye.xy)/max(.1,-eye.z));
	float alpha=min(1.,density)*opacity*(.47+.53*focus)*smoothstep(28.,195.,-eye.z);
	ALBEDO=light;
	ALPHA=alpha;
}
