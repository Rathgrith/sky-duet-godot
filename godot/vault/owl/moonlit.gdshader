shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 deck_fill=vec3(0.);
uniform float glow=.44;
varying vec3 v;
void vertex(){v=VERTEX;}
float stroke(float d,float w){
	float a=clamp(fwidth(d)*.54,.004,.28);
	return (1.-smoothstep(w-a,w+a,abs(d)))*min(1.,1.82*w/a);
}
void fragment(){
	float x=abs(v.x);
	float z=v.z;
	vec3 night=vec3(.017,.019,.074);
	vec3 violet=vec3(.092,.069,.236);
	vec3 pale=vec3(.51,.68,.83);
	vec3 moon=vec3(1.02,.54,.085);
	float delta=z-x*.81;
	vec2 uv=vec2(x*1.28,delta);
	float panel=max(stroke(fract(uv.x)-.5,.014),stroke(fract(uv.y)-.5,.015));
	float mottled=.5+.5*sin(dot(floor(uv),vec2(7.19,13.41)));
	float cape=smoothstep(-4.8,-2.71,delta)*smoothstep(1.18,1.33,x);
	float bar=cos(.98*x+.5);
	float high=delta+.94+bar;
	vec3 coat=mix(night,vec3(.25,.38,.56),smoothstep(-3.,1.1,delta)*.68);
	coat=mix(coat,violet,cape);
	coat=mix(coat,pale,cape*stroke(high,.91));
	coat=mix(coat,night,cape*stroke(high,.62));
	coat=mix(coat,pale,stroke(x-6.11,.14));
	float edge=stroke(high+.86,.043)*cape+stroke(x-.974-.045*z,.043);
	vec2 q=vec2((x-4.54)*.84,(z-3.24)-.34*(x-4.54));
	if(v.y>.65 && z>3.54 && x>1.64){
		float h=v.y-1.63;
		q=vec2((z-7.03-.38*h)*1.22,h*1.62);
		coat=mix(night,pale,smoothstep(2.34,2.4,v.y));
		edge=stroke(v.y-2.62,.068);
	}
	float r=length(q);
	coat=mix(coat,night,stroke(r,.89));
	float eye=stroke(r-.85,.035)+stroke(r-.52,.13);
	float iris=stroke(length(q-vec2(.14,-.14)),.14);
	coat=mix(coat,pale,iris);
	coat=mix(coat,moon,clamp(eye+edge,.0,1.));
	coat*=.91+mottled*.11-.37*panel;
	float dome=max(length(vec2(x/.49,(z+5.87)/1.4))-1.,(.97-v.y)*2.1);
	float glass=1.-smoothstep(-.072,.027,dome);
	float horizon=reflect(-VIEW,NORMAL).y;
	coat=mix(coat,mix(night,vec3(.44,.55,.9),smoothstep(-.1,.41,horizon)),glass);
	ALBEDO=OUTPUT_IS_SRGB?sqrt(coat):coat;
	EMISSION=coat*(.105+deck_fill)+moon*(edge*.31+eye*glow*.79)+iris*pale*.73;
	ROUGHNESS=.41-.24*glass;
	METALLIC=.38+.24*glass;
}
