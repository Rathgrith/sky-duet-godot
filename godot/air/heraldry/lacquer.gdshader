shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// The two formation meshes use the same local coordinates at both LODs.
uniform int family;
uniform int station;
uniform bool swept;
uniform vec3 hue : source_color;
uniform sampler2D numbers : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float charge;
uniform float exposed;
uniform float clock;
varying vec3 pt;

void vertex(){ pt=VERTEX; }
float pen(float x,float w){
	float a=max(.0008,.54*fwidth(x));
	return (1.-smoothstep(max(.0,w-a),w+a,abs(x)))*min(1.,w*1.74/a);
}
float stroke(vec2 p,vec2 a,vec2 b,float width){
	vec2 d=b-a;
	vec2 delta=p-a;
	return pen(length(delta-d*clamp(dot(d,delta)/dot(d,d),0.,1.)),width);
}
// Matched fin and wing markings. Wings, moons, eye and portcullis.
float crest(vec2 p){
	vec2 v=vec2(abs(p.x),p.y);
	if(family==0){
		float f=stroke(v,vec2(.0,-.48),vec2(.72,.47),.066);
		f=max(f,stroke(v,vec2(.26,-.35),vec2(.79,.22),.044));
		return max(f,stroke(v,vec2(.42,-.38),vec2(.78,-.07),.038));
	}
	if(family==1){
		float moon=pen(length(p)-.55,.083)*smoothstep(-.08,.35,-p.x);
		return max(moon,stroke(v,vec2(.0,-.57),vec2(.245,.0),.047));
	}
	if(family==2){
		float almond=abs(p.y)+.58*p.x*p.x;
		return max(pen(almond-.36,.054),pen(length(p)-.14,.073));
	}
	float bars=pen(abs(v.x-.28)-.22,.066)*(1.-smoothstep(.28,.42,v.y));
	return max(bars*(1.-smoothstep(.5,.55,-p.y)),stroke(v,vec2(.0,.55),vec2(.62,.16),.085));
}
void fragment(){
	float x=abs(pt.x);
	float y=pt.y;
	float z=pt.z;
	float outer=swept?7.46:6.72;
	float ax=x/outer;
	vec2 grain=vec2(x*1.28,(z-.86*x)*.99);
	float patch=sin(dot(floor(grain),vec2(1.3,7.61)));
	float detail=1.-smoothstep(.052,.46,max(length(dFdx(pt)),length(dFdy(pt))));
	vec2 tile=grain;
	tile.y+=.36*mod(floor(tile.x),2.);
	vec2 gap=abs(fract(tile+.5)-.5);
	float seam=max(pen(gap.x,.011),pen(gap.y,.012))*detail;
	float lip=max(pen(gap.x-.023,.006),pen(gap.y-.019,.006))*detail;
	float pins=pen(gap.x-.065,.014)*pen(fract(tile.y*6.)-.5,.072)*detail;
	vec3 graphite=vec3(.008,.016,.032);
	vec3 chrome=vec3(.64,.72,.79);
	vec3 gold=vec3(.88,.47,.096);
	vec3 lacquer;
	vec3 trim=mix(hue,chrome,.12);
	float lane=z-x*.85;
	float stripe=.0;
	float border=.0;
	float blaze=.0;
	float wing=smoothstep(1.54,2.65,x);
	if(family==0){
		// Pearl upper surface over a midnight undercoat. Three stepped
		// chevrons meet the three mechanical quills at the hinge line.
		float barb=lane+.83+.48*abs(x-3.6);
		float notch=max(pen(barb,.23),pen(barb-.68,.127));
		lacquer=mix(chrome*.94,graphite,.97*smoothstep(-.31,.21,barb)*wing);
		lacquer=mix(lacquer,graphite,smoothstep(.825,.86,ax));
		stripe=max(wing*notch,pen(ax-.855,.036));
		border=max(wing*pen(barb+.35,.045),pen(ax-.906,.009));
		blaze=pen(barb+.64,.027)*wing;
	}else if(family==1){
		float q=length(vec2((x-3.)*.82,z-3.76))+.43*x;
		float tileMark=mod(floor(2.*grain.x)+floor(2.*grain.y),2.);
		lacquer=mix(graphite,hue,.086+.136*smoothstep(.46,.65,ax));
		lacquer+=vec3(.088)*tileMark*pen(q-4.72,.69)*detail*wing;
		stripe=max(wing*pen(q-4.05,.215),pen(ax-.936,.038));
		border=max(wing*pen(q-4.46,.052),pen(ax-.885,.01));
		blaze=wing*pen(q-5.38,.061);
	}else if(family==2){
		float brow=lane+1.23-.7*abs(x-3.54);
		lacquer=mix(vec3(.008,.063,.078),chrome*.71,wing*smoothstep(.48,.56,brow));
		lacquer=mix(lacquer,graphite,smoothstep(.806,.824,ax));
		stripe=max(wing*pen(brow,.24),pen(ax-.87,.027));
		border=max(pen(ax-.921,.016),wing*pen(brow-.35,.035));
		blaze=pen(brow+.44,.044)*wing;
	}else{
		float fold=lane+1.84+.94*abs(x-3.96);
		lacquer=mix(vec3(.315,.011,.029),graphite,smoothstep(.1,.68,fold)*wing);
		lacquer=mix(lacquer,chrome*.92,pen(ax-.767,.14));
		stripe=max(wing*pen(fold,.24),pen(ax-.852,.051));
		border=max(wing*pen(fold+.32,.054),pen(ax-.93,.019));
		blaze=wing*pen(fold-.47,.05);
	}
	lacquer=mix(lacquer,trim,stripe);
	lacquer=mix(lacquer,gold,border);
	// Thin stencil on both fins, with its unique silhouette repeated on
	// the upper wing. Keep copper edge bands distinct from the light strips.
	float rise=y-(swept?1.46:1.52);
	float cap=(swept?2.54:2.84)-y;
	bool tail=y>(swept?.75:.44)&&z>3.3&&x>1.42;
	float signet=0.;
	if(tail){
		float mid=swept?6.97+rise*.307:5.54-rise*.007;
		signet=crest(vec2(mid-z,rise*1.08)*(swept?1.17:.94));
		lacquer=mix(graphite,hue,.049);
		lacquer=mix(lacquer,trim,pen(cap-.1,.1));
		lacquer=mix(lacquer,gold,pen(cap-.263,.026));
		blaze=pen(cap-.309,.019);
	}else{
		vec2 icon=vec2((x-4.11)*1.16,z-3.52-.17*(x-4.11));
		signet=crest(icon)*wing;
		lacquer=mix(lacquer,graphite,pen(length(icon),.91)*.95*wing);
		lacquer=mix(lacquer,gold,pen(length(icon)-.92,.028)*wing);
	}
	lacquer=mix(lacquer,trim,signet);
	lacquer*=1.+patch*.058-.67*seam;
	lacquer+=vec3(.084*lip+.13*pins);
	float along=(z+(swept?5.86:5.12))/(swept?1.38:1.67);
	float sill=(swept?1.018:.58)+.073*along;
	float rim=max(length(vec2(x/.46,along))-1.,(sill-y)*2.7);
	float glass=(1.-smoothstep(-.14,-.045,rim))*(1.-pen(along+.425,.032));
	lacquer=mix(lacquer,graphite,1.-smoothstep(-.035,.012,rim));
	lacquer=mix(lacquer,gold,pen(rim+.046,.03));
	vec3 face=cross(dFdx(pt),dFdy(pt));
	face*=sign(dot(mat3(VIEW_MATRIX*MODEL_MATRIX)*face,VIEW));
	vec2 code=vec2(-sign(face.x)*(z+5.37),.31-y)/vec2(1.48,.74);
	float rank=float(min(station,2));
	vec2 sheet=(code+.5+vec2(mod(rank,2.),step(1.5,rank)))*.5;
	vec4 number=texture(numbers,sheet);
	if(max(abs(code.x),abs(code.y))<.49&&station<=2){
		lacquer=mix(lacquer,number.rgb,number.a*detail);
	}
	vec3 view=normalize(VIEW);
	vec3 n=normalize(NORMAL);
	float edge=pow(1.-abs(dot(view,n)),3.);
	float sky=reflect(-view,n).y;
	vec3 mirror=mix(vec3(.011,.035,.067),mix(gold,hue,.25),smoothstep(-.05,.16,sky));
	mirror=mix(mirror,vec3(.085,.145,.22),smoothstep(.17,.74,sky));
	mirror+=vec3(1.1,.72,.42)*(.82*exp(-abs(sky-.078)*19.)+.38*edge);
	lacquer=mix(lacquer,mirror,glass);
	float ray=.53+.47*cos(z*1.61-clock*7.);
	float drive=(.32+1.86*charge)*(.82+.18*ray)*(1.-exposed);
	float sheen=clamp(stripe+border+signet,0.,1.);
	vec3 radiance=mirror*.32*glass+vec3(.22,.34,.51)*edge*.19;
	radiance+=hue*(blaze*drive+(.25*signet+.116*stripe)*drive);
	radiance+=min(lacquer,vec3(.21))*.21;
	lacquer=mix(lacquer,graphite,.46*exposed*(1.-glass));
	if(y<-.34)lacquer*=.66;
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(lacquer,vec3(.0))):lacquer;
	EMISSION=radiance;
	ROUGHNESS=mix(.413+.061*patch+.11*seam-.12*sheen,.165,glass);
	METALLIC=mix(.36+.48*sheen,.68,glass);
}
