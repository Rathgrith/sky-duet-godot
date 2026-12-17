shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// The two chain ridges and the eroded crater are one draw, beyond the
// navigable islands. Parallax saturates on the same radius as the photo lens.
uniform sampler3D noiseMap:repeat_enable,filter_linear;
uniform float moonlight;
uniform float clock;
uniform vec3 sun;
varying vec3 p;
varying vec3 n;
varying vec3 relative;
varying vec2 terrain;
void vertex(){
	p=VERTEX;
	n=NORMAL;
	terrain=UV;
	vec2 q=CAMERA_POSITION_WORLD.xz/5750.;
	float factor=1.-smoothstep(15500.,23400.,length(p.xz));
	vec2 offset=q*inversesqrt(1.+dot(q,q))*(1670.+1360.*factor);
	relative=p-vec3(offset.x,CAMERA_POSITION_WORLD.y,offset.y);
	// Resolve the original 950 m transition on the foreground side of
	// the far divide. The screen projection stays fixed as the geometric
	// depth approaches the centre of the reference smoothstep.
	float feather=(1.-terrain.y)*(1.-smoothstep(750.,1420.,p.y));
	vec3 bounded=relative*(1.-390.*feather/max(9000.,length(relative)));
	POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*bounded,1.);
}
void fragment(){
   vec3 ray=normalize(relative);
   vec3 N=normalize(n);
   vec3 face=normalize(cross(dFdx(p),dFdy(p)));
   N=normalize(mix(N,face*sign(dot(face,N)),.16));
   float mountain=terrain.y;
   float rib=terrain.x;
   float y=p.y;
   float nearRange=1.-smoothstep(13200.,22400.,length(relative));
   vec3 grain=texture(noiseMap,p*vec3(.00021,.00016,.00027)).rgb;
   vec3 grit=texture(noiseMap,p*.00123+grain*.072).rgb;
   float px=max(length(dFdx(relative)),length(dFdy(relative)));
   float sharp=1.-smoothstep(34.,97.,px);
   // Project onto the elliptical cone before tracing running snow.
   // A common warped azimuth ties high gullies to the lower scree.
   vec2 cone=p.xz-vec2(-4979.870,-20349.531);
   cone=vec2(dot(cone,vec2(0.9713379748520297,-0.23770262642713458)),
             dot(cone,vec2(-0.23770262642713458,-0.9713379748520297))/.508);
   vec2 az=cone/max(520.,length(cone));
   vec3 cuts=texture(noiseMap,vec3(az*4.12,y*.000456)+grain*.153).rgb;
   vec3 split=texture(noiseMap,vec3(az*10.3,y*.00133)+cuts*.127+grit*.051).rgb;
   vec3 fine=texture(noiseMap,p*.00307+grit*.076).rgb;
   float wash=mix(grain.g,cuts.g,mountain);
   float ravine=(wash-.48)*.83+sharp*((split.r-.5)*.28+(fine.b-.5)*.19);
   float strata=.49*grain.r+.28*grit.g+.23*grain.b;
   float ledge=grit.r*.57+.43*grit.b+sharp*(fine.g-.5)*.65;
   vec3 L=normalize(N+vec3(.33,.22,.31)*(grit-.5)+(grain-.5)*.21+
             sharp*(fine-.5)*.21+(split-.5)*vec3(.28,.14,.21)*mountain);
   float rim=pow(1.-clamp(dot(-ray,N),0.,1.),3.3);
   float glow=pow(max(.0,dot(ray,sun)),6.);
   // The far slopes face away from the sun. The broken east rim catches
   // first light, with a softer sky fill on the west face.
   float east=.52*L.x+.48*az.x;
   float shoulder=dot(L,sun)+mountain*(.18+.21*east);
   float morning=smoothstep(-.205,.56,shoulder);
   float rock=smoothstep(.06,.53,.84*(.67-L.y)+.62*(ledge-.44)+.21*rib);
   float melt=y-545.*rib+1320.*(strata-.47)+1620.*ravine+
              1020.*(L.y-.54)+sharp*630.*(fine.g-.54);
   float snowline=mix(2390.,3330.,mountain);
   float mantle=smoothstep(snowline-345.,snowline+412.,melt);
   float ice=mantle*(1.-rock*.95);
   ice=max(ice,smoothstep(4530.,5860.,melt)*(.91-.45*rock));
   vec3 basalt=mix(vec3(.014,.033,.065),vec3(.142,.137,.175),smoothstep(.18,.88,strata+.17*ledge));
   vec3 shade=mix(basalt,vec3(.291,.409,.613),ice);
   float erosion=clamp(.85+.211*rib+.36*(strata-.41)-.31*ravine+.27*sharp*(fine.r-.5),.48,1.36);
   shade*=erosion*clamp(.91+.23*L.y+.19*L.x,.57,1.28);
   vec3 light=vec3(1.26,.822,.522)*(.128+.96*ice)*morning*(.81+.37*erosion);
   light+=vec3(1.,.55,.31)*rim*(.17+.51*ice)*(.22+glow)*smoothstep(-.6,.42,east);
   light+=vec3(1.21,.60,.31)*smoothstep(4460.,5830.,y)*ice*(.161+.42*smoothstep(-.37,.57,east));
   // A shallow moving layer of wind-sheared cloud in front of the cone.
   // Sample in world metres so the bank stays attached during an orbit.
   vec3 q=relative+vec3(0.,CAMERA_POSITION_WORLD.y,0.);
   vec3 drift=vec3(clock*15.,0.,clock*4.);
   vec3 gust=texture(noiseMap,(p+drift)*vec3(.000059,.00034,.000073)).rgb;
   float belt=2310.+458.*(gust.r-.47)+310.*(grain.r-.49)+137.*sin(.00074*q.x);
   float bank=0.;
   if(abs(y-belt)<1090.){
     vec3 puff=texture(noiseMap,(p+drift)*vec3(.000184,.00071,.00013)+.09*gust).rgb;
     float shape=1.-smoothstep(22.,685.,abs(y-belt));
     float wind=dot(puff-.46,vec3(.38,.59,.43))+dot(gust-.46,vec3(.38,.37,.22));
     bank=smoothstep(.42,1.05,shape*.72+wind)*(.32+.48*mountain);
   }
   float low=1.-smoothstep(340.,2920.,y+680.*(gust.g-.48));
   float veiling=clamp(.103+.192*(1.-nearRange)+.49*low+.032*(1.-mountain),.08,.89);
   vec3 mist=mix(vec3(.165,.272,.49),vec3(.642,.532,.567),low);
   mist+=vec3(.255,.169,.119)*glow;
   mist*=1.-nearRange*.53;
   vec3 banks=mix(vec3(.266,.324,.47),vec3(1.07,.801,.654),
              smoothstep(.24,.87,.43*gust.r+.27*grain.r+.15*gust.g+.15*morning+.11*east));
   vec3 col=shade+light;
   if(moonlight>.5){
     col=shade*vec3(.216,.266,.406)+light*vec3(.163,.257,.468);
     mist=vec3(.017,.035,.087)*(.68+low*.54+glow*.68)*(1.-.46*nearRange);
     banks*=vec3(.048,.103,.246);
   }
   // The first headlands are wooded and turn blue with distance.
   // Let pale horizontal pools of fog gather in the intervening valleys.
   float shelf=(1.-mountain)*smoothstep(.12,.94,nearRange);
   vec3 pine=mix(vec3(.023,.052,.071),vec3(.09,.179,.169),.22+.58*grain.g+.18*ledge);
   pine*=.73+.41*max(0.,L.y)+.22*morning+.31*grit.r;
   vec3 air=mix(vec3(.251,.317,.451),vec3(.369,.389,.468),low);
   float valleyMist=1.-smoothstep(40.,490.,abs(y-596.+212.*(gust.r-.46)+148.*(grain.g-.51)));
   float pool=clamp(.15+.26*low+.18*valleyMist+.067*(gust.r-.5),0.,.83);
   col=mix(col,pine*mix(vec3(1.),vec3(.102,.161,.374),moonlight),shelf*.94);
   mist=mix(mist,air*mix(vec3(1.),vec3(.031,.065,.14),moonlight),shelf);
   veiling=mix(veiling,pool,shelf);
   col=mix(col,banks,bank);
   col=mix(col,banks,.25*valleyMist*(1.-nearRange)*low);

   float fade=smoothstep(23500.,26000.,length(CAMERA_POSITION_WORLD.xz-vec2(0.,-4600.)));
   if(fade>0. && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))<fade)discard;
   // Keep the warm reflected light on the low, distant rock beds.
   // A close pass retains the colder blue tone of the foreground pines.
   vec3 reflected=vec3(.146,.109,.07)*low*(1.-moonlight);
   vec3 ridge=mix(col,mist,veiling)*(1.+reflected);
   float tides=(1.-mountain)*(1.-smoothstep(100.,900.,y));
   vec3 valley=mix(vec3(.313,.302,.365),vec3(.016,.027,.061),moonlight);
   // The same low-lying haze blankets both the finite coastline and
   // its camera-relative continuation at the intersection of the meshes.
   float inland=smoothstep(10200.,11650.,length(relative));
   float vapor=tides*mix(.8,.42,inland);
   vec3 tone=mix(vec3(.186,.157,.221),vec3(.009,.016,.042),moonlight);
   vec3 merged=mix(tone,valley,1.-smoothstep(90.,880.,y+145.*(gust.g-.5)));
   float overlap=(1.-mountain)*(1.-smoothstep(645.,1030.,y))*(1.-smoothstep(11700.,13800.,length(relative)));
   ALBEDO=mix(mix(ridge,valley,vapor),merged,overlap*.74);
}
