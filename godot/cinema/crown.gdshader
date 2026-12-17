shader_type spatial;
render_mode cull_disabled;

// Model-space projection from elite.js, with the original three section codes.
// The tail artwork and numbers follow each mesh, never a billboard.
uniform sampler2D tailArt : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D crownCodes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int crownNo;
const vec4 fin = vec4(6.97,1.46,1.57,2.54);
varying vec3 local_pos;
void vertex(){ local_pos=VERTEX; }

float stripe(float offset,float width,float footprint){
	float aa=max(.001,footprint*.58);
	return (1.-smoothstep(max(.0,width-aa),width+aa,abs(offset)))*min(1.,width*1.75/aa);
}
void fragment(){
	vec3 glow=vec3(0.);
	vec3 pt=local_pos;
	float edge=abs(pt.x);
	vec3 black=vec3(.006,.008,.016);
	vec3 gold=vec3(.97,.56,.145);
	vec3 red=vec3(.57,.016,.024);
	float band=pt.z-.91*edge;
	vec2 st=vec2(edge,pt.z-.83*edge);
	float fine=1.-smoothstep(.053,.38,max(length(dFdx(pt)),length(dFdy(pt))));
	float panels=sin(floor(st.y*.92)*7.+floor(edge*1.27)*.42);
	float facets=sin(floor(edge*1.34+.335*pt.z)*2.32+floor(st.y*1.54)*2.7);
	float chevron=smoothstep(-.5,.45,cos(3.*st.y+1.3*pt.x))*step(.64,facets);
	vec3 paint=mix(vec3(.015,.020,.035),vec3(.094,.113,.149),.23+.24*chevron+.09*panels);
	// Deep-blue satin under the lacquer. Stagger fine panel joins so the
	// long tracking shot reads as metal rather than a checked pattern.
	vec2 tile=st*vec2(.82,1.058);
	tile.y+=.35*mod(floor(tile.x),2.);
	vec2 delta=fract(tile+.5)-.5;
	vec2 seams=abs(delta)/vec2(.82,1.058);
	vec2 aa2=max(vec2(.001),fwidth(st));
	float seam=max(stripe(seams.x,.0105,aa2.x),stripe(seams.y,.009,aa2.y))*fine;
	float glint=max(stripe(delta.x+.019,.006,aa2.x),stripe(delta.y+.021,.004,aa2.y))*fine;
	float pins=stripe(seams.x-.058,.012,aa2.x)*stripe(fract(st.y*6.)-.5,.075,aa2.y*6.)*fine;
	paint*=1.-.82*seam;
	paint+=vec3(.13,.17,.21)*(.24*glint+.52*pins);
	float pix=max(.001,fwidth(edge));
	paint=mix(paint,black,smoothstep(4.69-pix,4.69+pix,edge));
	paint=mix(paint,red,stripe(edge-4.985,.145,pix));
	float piping=max(stripe(edge-4.57,.074,pix),stripe(edge-5.22,.047,pix));
	piping=max(piping,stripe(band+2.4,.043,fwidth(band)));
	float border=stripe(band+2.16,.012,fwidth(band))*smoothstep(.2,1.,edge);
	piping=max(piping,border*.76);
	float plume=max(.0,1.-abs(edge-3.78)*.73);
	float scallop=st.y+1.84-.52*abs(edge-3.45);
	float plumeMark=stripe(scallop,.11*plume,fwidth(scallop));
	plumeMark=max(plumeMark,stripe(scallop-.31,.045*plume,fwidth(scallop)));
	paint=mix(paint,gold*.53,plumeMark);
	paint=mix(paint,gold,piping);
	// A visible grazing reflection traces the silhouette as the squadron
	// turns from the gold horizon into the darker portion of the cloud bank.
	vec3 eyeDir=VIEW;
	vec3 coatNormal=normalize(NORMAL);
	float facing=abs(dot(coatNormal,eyeDir));
	float grazing=pow(max(0.,1.-facing),3.);
	float shimmer=reflect(-eyeDir,coatNormal).y;
	vec3 gloss=mix(vec3(.16,.265,.49),vec3(.98,.568,.186),smoothstep(-.11,.041,shimmer));
	glow+=gloss*(.24*grazing+.036)*(.17+.83*exp(-abs(shimmer)*4.6));
	// Positive y maps to the top of the flipped canvas. The raven faces
	// forward on both sides of each fin. Correct the height for cant.
	float swept=1.;
	if(pt.y>mix(.44,.75,swept)&&pt.z>3.3&&edge>1.42){
		float rise=pt.y-fin.y;
		float centre=fin.x+rise*mix(-.007,.307,swept);
		vec2 mark=vec2(centre-pt.z,rise*mix(1.13,1.09,swept))/fin.z+vec2(.5,.467);
		vec4 crest=texture(tailArt,vec2(mark.x,1.-mark.y));
		float cap=fin.w-pt.y;
		paint=black;
		if(cap<.118)paint=gold;
		if(cap>.173&&cap<.239)paint=red;
		if(rise<-.405*fin.z&&rise>-.425*fin.z)paint=gold;
		paint=mix(paint,crest.rgb,crest.a);
		glow+=paint*.31;
	}
	if(crownNo>0){
		float rank=float(crownNo);
		vec3 accent=crownNo==1?vec3(1.,.584,.107):crownNo==2?vec3(1.,.086,.055):vec3(.223,.687,.888);
		vec3 face=transpose(mat3(VIEW_MATRIX*MODEL_MATRIX))*VIEW;
		float lane=edge-5.97-.146*(pt.z-3.5);
		float foot=max(.001,fwidth(lane));
		float gate=1.-smoothstep(5.7,6.51,pt.z);
		float bands=crownNo==1?stripe(lane,.367,foot):
		crownNo==2?stripe(abs(lane)-.278,.17,foot):
		max(stripe(lane,.11,foot),stripe(abs(lane)-.389,.108,foot));
		// Pinstripes close the swept bar ends and echo the original gilt piping.
		float keyline=stripe(abs(lane)-.594,.031,foot)*gate;
		float tip=stripe(edge-7.18,.162,pix)*gate;
		float coat=max(gate*bands,tip);
		float cap=fin.w-pt.y;
		float seamWidth=fwidth(cap);
		if(pt.y>.75&&pt.z>3.3&&edge>1.42){
			coat=stripe(cap-.108,.098,seamWidth);
			keyline=stripe(cap-.228,.018,seamWidth);
		}
		paint=mix(paint,accent,coat);
		paint=mix(paint,gold,keyline);
		piping=max(piping,max(keyline,coat*.64));
		glow+=accent*coat*.18+gold*keyline*.1;
		// Transform VIEW to local coordinates to consistently read each
		// double-sided triangle. Lettering stays upright on either flank.
		bool nose=pt.z<0.;
		bool finCode=pt.y>.75&&pt.z>5.&&edge>2.75;
		vec2 uvCode;
		if(nose)uvCode=vec2(-sign(face.x)*(pt.z+5.39),.302-pt.y)/vec2(1.34,.67);
		else if(finCode)uvCode=vec2(-sign(face.x)*(pt.z-7.66),1.037-pt.y)/vec2(.692,.346);
		else uvCode=vec2(sign(face.y)*(pt.x-sign(pt.x)*3.647),pt.z-3.62-.119*(edge-3.647))/vec2(1.984,.992);
		vec2 tileCode=vec2(mod(rank-1.,2.),step(2.5,rank));
		vec2 uvSheet=(uvCode+.5+tileCode)*.5;
		vec2 dxCode=dFdx(uvSheet),dyCode=dFdy(uvSheet);
		if(max(abs(uvCode.x),abs(uvCode.y))<.49){
			vec4 glyph=textureGrad(crownCodes,uvSheet,dxCode,dyCode);
			float ink=glyph.a*(1.-smoothstep(.064,.25,max(length(dxCode),length(dyCode))));
			paint=mix(paint,glyph.rgb,ink);
			glow+=glyph.rgb*ink*.27;
		}
	}
	// Each canopy has its own sill and taper. The low amber horizon
	// reflected in the glass moves with the camera, while the frame and
	// the forward windscreen seam stay attached to the airframe.
	float along=(pt.z+mix(5.12,5.86,swept))/mix(1.67,1.38,swept);
	float sill=mix(.58,1.018,swept)+.073*along;
	float rim=max(length(vec2(edge/.46,along))-1.,(sill-pt.y)*2.7);
	float aa=clamp(.57*fwidth(rim),.001,.55);
	float glass=(1.-smoothstep(-.09-aa,-.09+aa,rim))*
	(1.-stripe(along+.425,.032,fwidth(along)));
	float outline=1.-smoothstep(-aa,aa,rim);
	paint=mix(paint,black,outline);
	paint=mix(paint,vec3(.81,.52,.19),stripe(rim+.045,.029,aa));
	if(glass>.001){
		vec3 view=VIEW;
		vec3 n=normalize(NORMAL);
		float sky=reflect(-view,n).y;
		float fresnel=1.-clamp(abs(dot(n,view)),.0,1.);
		vec3 reflection=mix(vec3(.033,.063,.098),vec3(.74,.336,.061),smoothstep(-.03,.12,sky));
		reflection=mix(reflection,vec3(.21,.138,.106),smoothstep(.18,.86,sky));
		reflection+=vec3(1.,.77,.48)*(.82*exp(-abs(sky-.082)*22.)+.31*pow(fresnel,4.));
		paint=mix(paint,reflection,glass);
		glow+=reflection*(.39*glass);
	}
	if(pt.y<-.33)paint*=.62;
	ALBEDO=paint;
	EMISSION=glow;
	ROUGHNESS=mix(.385+.061*panels+.14*seam-.11*piping,.17,glass);
	METALLIC=mix(.46+.35*piping,.69,glass);
}
