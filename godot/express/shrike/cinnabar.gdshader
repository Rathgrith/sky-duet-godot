shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 deck_fill = vec3(0.);
uniform float chant = .18;
varying vec3 v;
void vertex(){ v=VERTEX; }
float rim(float d,float w){
	float px=clamp(fwidth(d),.003,.36);
	return (1.-smoothstep(w-px,w+px,abs(d)))*min(1.,w/px*1.9);
}
float vane(vec2 q){
	// A split quill with a continuous central rib.
	float flap=max(abs(q.x)+.29*abs(q.y),abs(q.y)*.63);
	float tip=1.-smoothstep(.51,.535,flap);
	float cuts=abs(fract(q.y*4.6-abs(q.x)*3.7)-.5);
	return max(rim(q.x,.034)*rim(q.y,.95),tip*smoothstep(.035,.12,cuts));
}
void fragment(){
	vec3 ruby=vec3(.73,.015,.042);
	vec3 bronze=vec3(.95,.49,.128);
	vec3 snow=vec3(.86,.793,.67);
	vec3 soot=vec3(.018,.012,.035);
	float x=abs(v.x);
	float arch=v.z-.83*x;
	vec2 tile=vec2(x*1.22,arch*.91);
	tile.y+=floor(tile.x)*.37;
	float joint=max(rim(fract(tile.x)-.5,.009),rim(fract(tile.y)-.5,.011));
	float plate=.56+.44*sin(dot(floor(tile),vec2(11.73,47.3)));
	float red=smoothstep(.0,.04,x-.84-.09*v.z)*smoothstep(-4.8,-1.7,arch);
	vec3 paint=mix(soot+.018*plate,ruby*(.62+.18*plate),red);
	float border=rim(x-.77-.09*v.z,.033)*smoothstep(-5.,-.8,v.z);
	float bars=rim(arch+1.78,.13)+rim(arch+2.16,.031);
	float wing=smoothstep(2.9,3.1,x);
	vec2 emblem=vec2(arch+.14,x-4.68);
	emblem.x+=emblem.y*.33;
	float plumage=vane(emblem*vec2(.92,.61))*wing;
	paint=mix(paint,snow,max(plumage,bars*wing));
	paint=mix(paint,soot,smoothstep(6.18,6.23,x));
	float glint=max(rim(x-6.4,.073),rim(x-6.7,.036));
	glint=max(glint,border+rim(emblem.x,.035)*wing*rim(emblem.y,1.72));
	if(v.y>.78 && x>1.64 && v.z>3.45){
		float h=v.y-1.54;
		vec2 pennant=vec2((v.z-7.-.46*h)*1.84,h*1.32);
		float crest=vane(pennant);
		paint=mix(soot,ruby,step(.45,h));
		paint=mix(paint,snow,crest);
		glint=max(rim(h-.51,.063),rim(h-.87,.049));
	}
	paint=mix(paint,bronze,min(1.,glint));
	paint*=1.-joint*.58;
	float windshield=max(length(vec2(x/.485,(v.z+5.87)/1.35))-1.,(1.02-v.y)*3.);
	float glass=smoothstep(.0,.06,-windshield);
	float horizon=reflect(-normalize(VIEW),normalize(NORMAL)).y;
	vec3 reflection=mix(vec3(.07,.014,.054),vec3(.93,.445,.13),smoothstep(-.09,.13,horizon));
	reflection+=vec3(.48,.285,.105)*exp(-abs(horizon-.09)*16.);
	paint=mix(paint,bronze,rim(windshield,.06));
	paint=mix(paint,reflection,glass);
	ALBEDO=OUTPUT_IS_SRGB?sqrt(paint):paint;
	EMISSION=glint*bronze*(.087+.41*chant)+plumage*ruby*.29*chant+glass*reflection*.37+deck_fill*.09;
	ROUGHNESS=mix(.41-.11*plate,.18,glass);
	METALLIC=.34+.24*glass;
}
