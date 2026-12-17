shader_type spatial;
render_mode unshaded;
uniform sampler2D asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;
void vertex(){
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float line(float d, float radius, float aa){
	return 1.-smoothstep(radius-aa,radius+aa,abs(d));
}
float box(vec2 q,vec2 half_size,float aa){
	vec2 e = abs(q)-half_size;
	return 1.-smoothstep(-aa,aa,max(e.x,e.y));
}
void fragment(){
	vec2 p = vec2(pos.x,6200.-pos.z);
	vec2 a = abs(p-vec2(0.,980.));
	float aa = min(.95,max(.018,length(fwidth(p))*.36));
	vec2 q = vec2(a.x,980.-a.y);
	vec4 grain = texture(asphalt,p*.013);
	vec4 roughness = texture(asphalt,p*.17);
	vec4 gravel = texture(asphalt,p*.92);
	float patches = (grain.g-.5)*.13+(roughness.b-.5)*.16+(gravel.r-.5)*.27;
	float pavement = box(a,vec2(45.,973.),aa);
	float shoulder = box(a,vec2(57.,979.),aa);
	float apron = box(vec2(a.x-145.,a.y),vec2(54.,890.),aa);
	float lane = abs(mod(p.y+158.,420.)-210.);
	float taxi = max(box(vec2(a.x-89.,lane),vec2(60.,16.),aa),apron);
	float rug = clamp(shoulder+taxi,0.,1.);
	float surface = mix(.165,.074,pavement);
	vec2 joints = abs(mod(p,9.)-4.5);
	surface *= .95+patches - .115*max(line(joints.x,.024,aa),line(joints.y,.024,aa));
	float wear = exp(-abs(q.x-3.)*.38)*smoothstep(.59,.83,grain.a+.16*roughness.g);
	surface *= 1.-wear*.46;
	vec3 tarmac = vec3(.91,.99,1.07)*surface;
	vec3 grass = mix(vec3(.042,.083,.027),vec3(.218,.192,.092),.5+patches+grain.a*.14);
	vec3 color = mix(grass,tarmac,rug);
	float stripe = line(a.x-41.,.55,aa);
	stripe += line(p.x,.58,aa)*line(mod(p.y-26.,59.)-29.5,17.,aa)*step(149.,q.y);
	stripe += box(q-vec2(26.,350.),vec2(5.,27.),aa);
	float touchdown = line(mod(q.y+30.,160.)-80.,12.,aa)*step(161.,q.y)*step(q.y,760.);
	stripe += touchdown*box(vec2(a.x-24.,0.),vec2(5.,1.),aa)*line(mod(a.x,3.6)-1.8,1.16,aa);
	float piano = line(mod(a.x+1.,5.3)-2.65,1.63,aa)*step(3.,a.x)*step(a.x,39.);
	stripe += line(q.y-39.,19.,aa)*piano+line(q.y-14.,.78,aa)*step(a.x,41.);
	// 36 at the northbound threshold, 18 from the opposite approach.
	vec2 number = vec2(p.x*sign(980.-p.y),q.y-102.);
	float bars = line(mod(number.y+9.,18.)-9.,2.,aa)*step(abs(number.y),20.);
	if (p.y<980.) {
		stripe += bars*line(a.x-13.,8.,aa);
		stripe += box(number+vec2(19.,0.),vec2(2.,18.),aa);
		stripe += box(number-vec2(7.,0.),vec2(2.,18.),aa);
		stripe += box(number-vec2(19.,-9.),vec2(2.,9.),aa);
	} else {
		stripe += box(number+vec2(12.,0.),vec2(2.,20.),aa);
		stripe += line(abs(number.x-13.)-6.,2.,aa)*step(abs(number.y),18.);
		stripe += bars*line(number.x-13.,8.,aa);
	}
	color = mix(color,vec3(.73,.76,.74),clamp(stripe,0.,1.)*(.85+patches));
	float taxiway = max(line(lane,.28,aa)*step(42.,a.x)*step(a.x,148.),line(a.x-148.,.32,aa)*apron);
	color = mix(color,vec3(.94,.47,.043),taxiway);
	ALBEDO = color;
}
