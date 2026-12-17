shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The same sun on the fin, shoulder and casting circle.
uniform float heat = 0.;
varying vec3 p;
void vertex(){p=VERTEX;}
float rule(float d,float width){
	float aa=max(.001,.6*fwidth(d));
	return (1.-smoothstep(width-aa,width+aa,abs(d)))*min(1.,width/aa);
}
float badge(vec2 uv){
	float r=length(uv), angle=atan(uv.y,uv.x+.0001);
	float tooth=.69+.32*pow(.5+.5*cos(angle*12.),2.);
	float ray=smoothstep(.53,.56,r)*(1.-smoothstep(tooth-.04,tooth+.01,r));
	return max(ray,1.-smoothstep(.375,.431,r));
}
void fragment(){
	float x=abs(p.x), z=p.z-.87*x;
	vec2 cell=vec2(x*1.31,z*1.09+.47*mod(floor(x*1.31),2.));
	vec2 seam=fract(cell+.5)-.5;
	float joint=max(rule(seam.x,.011),rule(seam.y,.009));
	float gleam=rule(seam.x-.02,.006);
	vec3 wine=vec3(.146,.004,.013);
	vec3 coal=vec3(.014,.021,.047);
	vec3 gold=vec3(.99,.53,.107);
	vec3 vermilion=vec3(.79,.024,.011);
	float noise=.5+.5*sin(floor(cell.x)*2.16+floor(cell.y)*4.02);
	float field=1.-smoothstep(.56,.67,abs(z+1.96+.45*sin(x*2.3)));
	vec3 lacquer=mix(wine,vermilion,.38+.21*noise+.35*field);
	float stripe=abs(x-4.66-.104*p.z);
	float inlay=max(rule(stripe-.657,.075),rule(stripe-.85,.027));
	inlay=max(inlay,rule(z+2.21,.043));
	float sun=badge(vec2(x-3.7,p.z-2.42)*1.17);
	vec3 paint=mix(lacquer,coal,1.-smoothstep(.54,.71,stripe));
	if(p.y>.72&&p.z>3.3&&x>1.41){
		float d=2.83-p.y;
		paint=mix(coal,vermilion,rule(d,.47));
		sun=badge(vec2(p.z-5.53,p.y-1.46)*1.82);
		inlay=max(rule(d-.14,.094),rule(d-.33,.037));
	}
	float engraving=max(sun,inlay);
	paint=mix(paint,gold,engraving)*(.98-.64*joint)+vec3(.06*gleam);
	float along=(p.z+5.12)/1.67;
	float edge=max(length(vec2(x/.46,along))-1.,(.58+.073*along-p.y)*2.7);
	float glass=(1.-smoothstep(-.10,.015,edge))*(1.-rule(along+.42,.033));
	float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	vec3 mirror=mix(vec3(.011,.025,.077),vec3(.88,.29,.068),smoothstep(-.023,.11,reflect(-VIEW,NORMAL).y));
	paint=mix(paint,gold,rule(edge+.032,.055));
	paint=mix(paint,mirror,glass);
	ALBEDO=paint;
	ROUGHNESS=mix(.352+.13*joint-.086*inlay,.124,glass);
	METALLIC=.34+.37*engraving;
	EMISSION=paint*(.09+.29*rim+.27*glass)+engraving*gold*(.109+heat*1.09)+vec3(.16,.017,.002)*rim*heat;
}
