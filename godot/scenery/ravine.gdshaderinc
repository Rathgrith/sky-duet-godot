// Native adaptation of src/gorge-water.js. Instead of a separate scene
// capture, trace a cone through the local height field and test the two
// moving water curtains and the railway in the same ridge coordinates.
#include "res://scenery/pass_light.gdshaderinc"
uniform vec2 valley;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

   // Intersect a ripple-perturbed reflection ray with the two parabolic
   // curtains of spray. The falling surface and its reflection meet at
   // the splash, including when looking diagonally across the river.
   float curtain(vec3 p,vec3 r,vec4 origin,float width,float rough,float maxRange){
     if(r.z>-.04||p.z<origin.y||p.z>origin.y+2350.||r.y<.08)return 0.;
     float k=563.*r.z/r.y;
     float a=.56*origin.w-k,b=-1.56*origin.w,c=p.z+k-origin.y;
     float delta=b*b-4.*a*c;
     if(delta<=0.)return 0.;
     float amount=0.;
     for(int j=0;j<2;j++){
       float v=(-b+sqrt(delta)*(j==0?1.:-1.))/(2.*a);
       float t=563.*(1.-v*v)/r.y;
       if(v<0.||v>1.||t>maxRange+59.)continue;
       float x=origin.x+origin.z*v*v+(origin.z<0.?19.:6.)*sin(3.14159*v);
       float d=abs(p.x+t*r.x-x+(rough-.485)*(.28*t+74.));
       float size=width*(.48+.21*v);
       amount=max(amount,(1.-smoothstep(size*.3,size+19.+.072*t,d))*smoothstep(.0,.254,v));
     }
     return amount;
   }
   // The railway sits above the terrain texture. Project its deck and the
   // first reachable pier along the same rippled ray as the cliffs. Both
   // silhouettes soften with range, without an extra texture or render pass.
   vec3 crossingImage(vec3 p,vec3 scene,vec3 r,float limit,float px,float detail){
     vec2 q=p.xz-vec2(60.,-3790.);
     if(abs(q.y)>2330.||abs(q.x)>4920.||r.y<=0.||(q.y*r.z>=0.&&abs(q.y)>103.))return scene;
     float end=min(2250.,limit+32.);
     float nearZ=max(.0,abs(q.y)-83.)/max(.0001,abs(r.z));
     if(nearZ>end||nearZ*r.y>555.)return scene;
     float up=1./max(.001,r.y);
     float trestleT=316.*up;
     float trestle=0.;
     if(trestleT<end+45.){
       vec2 at=q+r.xz*trestleT;
       vec2 d=abs(at)-vec2(2640.,23.)-15.*up*abs(r.xz);
       float pen=3.+px+.024*trestleT;
       trestle=(1.-smoothstep(-pen,pen,max(d.x,d.y)))*(1.-smoothstep(end-50.,end+45.,trestleT));
       trestle*=1.-smoothstep(1340.,2230.,trestleT);
       // Warm glints follow the line of lanterns along the upper rail.
       vec2 rim=q+r.xz*(341.*up);
       float lamp=1.-smoothstep(0.,10.+pen,abs(rim.y-sign(q.y)*19.));
       float beat=abs(fract((rim.x+640.)*(13./1280.)+.5)-.5);
       lamp*=.08+(.19+.33*detail)*(1.-smoothstep(.03,.24,beat));
       vec3 iron=mix(vec3(.079,.027,.029),vec3(.017,.008,.021),night);
       scene=mix(scene,iron+vec3(1.,.385,.082)*lamp,trestle*.84);
     }
     // Fold x into a single 1280 m bay. At oblique angles choose the
     // support ahead of the ray as it enters the row of foundations.
     float x=q.x+nearZ*r.x+sign(r.x)*571.;
     float pier=clamp(floor(x/1280.)+.5,-1.5,1.5)*1280.;
     vec2 o=q-vec2(pier,0.);
     vec2 axis=r.xz*vec2(2.3,1.);
     float t=clamp(-dot(o,axis)/max(.00001,dot(r.xz,axis)),0.,min(550.*up,end));
     float h=t*r.y;
     float w=2.+px*.68+t*.016;
     vec2 d=abs(o+r.xz*t)-vec2(36.-.041*h,65.-.035*h);
     float tower=1.-smoothstep(-w,w,max(d.x,d.y));
     float baseT=min(t,135.*up);
     vec2 base=abs(o+r.xz*baseT)-vec2(49.5,80.5);
     float stone=1.-smoothstep(-w,w,max(base.x,base.y));
     float visible=smoothstep(0.,.063,r.y);
     tower*=1.-smoothstep(1480.,2220.,t);
     stone*=1.-smoothstep(1480.,2220.,baseT);
     vec3 red=mix(vec3(.29,.038,.019),vec3(.058,.009,.016),night);
     vec3 ink=mix(vec3(.012,.015,.027),vec3(.003,.005,.012),night);
     scene=mix(scene,red,tower*visible*(.67+.2*detail));
     return mix(scene,ink,stone*visible*.94);
   }
   vec3 gorge_reflection(vec3 p,vec3 ray,float rough,float detail,float footprint,float lit){
      float gaze=pow(max(0.,dot(ray,sun)),7.);
      vec3 haze=mix(vec3(.136,.119,.19),vec3(.63,.31,.243),gaze);
      // A high, soft deck seen through the ripples. The lower air catches
      // the last orange light, the zenith stays cool even on the sunny bank.
      vec2 cloud=p.xz+ray.xz*(2500./max(.20,ray.y))+wind*vec2(9.,2.);
      float cover=smoothstep(.32,.66,texture(grain,cloud/22400.).r);
      vec3 zenith=mix(vec3(.056,.105,.201),vec3(.265,.243,.325),cover);
      if(night>.5){
        haze=vec3(.029,.019,.049)+vec3(.036,.014,.035)*gaze;
        zenith=mix(vec3(.008,.016,.046),vec3(.036,.062,.145),cover);
      }
      vec3 sky=mix(haze,zenith,smoothstep(.085,.83,ray.y));
      // Integrate a broader lobe along the projected light path. Damp the
      // fine glints when a single pixel spans many ripples at grazing angles.
      vec3 tangent=normalize(vec3(-sun.z,0.,sun.x));
      vec2 axis=vec2(dot(ray,tangent),dot(ray,cross(tangent,sun)));
      float lobe=dot(axis*axis,vec2(386.,71.));
      float glint=exp(-lobe)*(.24+1.14*detail)+.124*exp(-.13*lobe);
      glint+=night*.146*exp(-.041*lobe)*(.21+.79*detail);
      sky+=mix(vec3(1.47,.84,.446),vec3(.43,.55,1.16),night)*glint*gaze*lit;

      // Measure angular clearance against the actual ridge, with an
      // expanding footprint. Stopping at the first slightly negative
      // sample used to draw steps just inside every reflected bank.
      float t=14.,clearance=10.,z=0.,last=0.,gap=0.;
      for(int i=0;i<12;i++){
        vec3 q=p+ray*t;
        float d=q.y+water_level+575.-elevation(relief_at(q.xz+valley));
        if(water_level<800.){
          vec2 at=pass_uv(q.xz);
          float height=textureLod(pass_light,at,0.).r*1020.-1020.;
          d=mix(d,q.y-height,pass_weight(at));
        }
        float c=d/(8.+t*.055+footprint);
        if(c<clearance){
          clearance=c;
          z=d<0.&&gap>0.?mix(last,t,gap/(gap-d)):t;
        }
        if(c<-.83||q.y>32.)break;
        last=t;gap=d;
        t+=min(239.,22.+max(.0,d)*.61);
      }
      float skyAmount=smoothstep(-.81,.71,clearance);
      vec3 pt=p+ray*z;
      // Reflected maple and granite colours soften with distance from the
      // water. Use an explicit mip level across the broken silhouette.
      vec2 face=pt.xz+pt.y*vec2(.26,-.41);
      float maple=textureLod(grain,face*.00156+rough*.039,1.+min(3.,z*.0017)).r;
      vec3 shade=mix(vec3(.011,.021,.047),vec3(.25,.073,.036),
                     smoothstep(.31,.76,maple)*smoothstep(-530.,-94.,pt.y));
      if(night>.5)shade*=vec3(.19,.22,.34);
      shade=mix(shade,haze,.46*smoothstep(48.,2070.,z));
      float flow=curtain(p,ray,vec4(-560.,175.,-59.,533.),138.,rough,t)+
                 curtain(p,ray,vec4(617.,-181.,55.,493.),94.,rough,t);
      vec3 scene=mix(shade,sky,skyAmount)+mix(vec3(.44,.54,.69),vec3(.053,.12,.28),night)*flow*(.56+detail);
      float stop=clearance<0.?z:t;

      scene=crossingImage(p,scene,ray,stop,footprint,detail);
      return scene;
   }
   // The cascades throw a broad sheet of entrained air into each
   // pool. Carry broken streaks down the bed until both currents
   // meet in the narrow channel between the southern bluffs.
   float current(vec3 p,vec3 mouth,float fold,float comb,float fine,float px){
      vec2 q=p.xz-mouth.xy;
      float downstream=q.y;
      if(downstream< -142.||downstream>1410.)return 0.;
      float bend=smoothstep(-110.,998.,downstream);
      float width=mouth.z+71.+68.*bend;
      float across=q.x+(mouth.x+210.)*bend+fold*113.;
      if(abs(across)>width*1.24)return 0.;
      float u=across/width;
      // Resolve the same motion at grazing angles without derivatives
      // inside a non-uniform branch. The two streams share the clock.
      float level=clamp(log2(max(1.,px*1.23)),0.,5.);
      vec2 coord=vec2(u*1.26,downstream*.00124-wind*.021);
      float curls=textureLod(grain,coord+mouth.x*.014,level).r-.48;
      float threads=textureLod(grain,vec2(coord.x*4.+curls*.75,coord.y*2.3-wind*.01),level+1.).r;
      float flow=smoothstep(.398,.669,threads+curls*.58+comb*.19);
      float core=1.-smoothstep(.08,1.,abs(u+.24*curls));
      float spread=smoothstep(-142.,28.,downstream)*(1.-smoothstep(90.,1410.,downstream));
      return core*spread*(.24+.65*flow+.21*fine*flow);
   }

vec3 gorge_water(vec3 point, vec3 ray, float sunlit, float px, float depth){
	vec3 p=vec3(point.x-valley.x,-575.,point.z-valley.y);
	vec2 wave=mat2(vec2(.91,-.42),vec2(.42,.91))*p.xz;
	float broad=texture(grain,(p.xz+wind*vec2(2.6,4.93))/2150.).r;
	float roll=texture(grain,wave*vec2(.0014,.0063)+broad*.19+wind*vec2(.001,.006)).r;
	float crest=texture(grain,(p.xz+vec2(21.*broad,-wind*2.4))*vec2(.0021,.0096)).r;
	float feather=texture(grain,wave*vec2(.0036,.023)+roll*.062-wind*.012).r;
	float ripple=texture(grain,wave*vec2(.0086,.044)+broad*.12+wind*vec2(-.004,.032)).r;
	float fine=1.-smoothstep(1.4,10.,px);
	float rough=.37*roll+.29*crest+.34*feather;
	vec2 slope=vec2((roll-crest)*.115,(roll-.49)*.19+(feather-.49)*.28+(ripple-.49)*.19*fine);
	vec2 spur_uv=pass_uv(p.xz);
	float weight=water_level<800.?pass_weight(spur_uv):0.;
	vec4 channel=textureLod(pass_light,spur_uv,0.);
	sunlit=mix(sunlit,pass_visibility(p,channel.ba),weight);
	float near_bank=1.-smoothstep(4.,94.,depth);
	slope+=near_bank*vec2(feather-roll,ripple-crest)*vec2(.29,.22);
	vec3 n=normalize(vec3(slope.x,1.,slope.y));
	float detail=mix(.32,smoothstep(.425,.68,.54*feather+.46*ripple),fine);
	vec3 mirrored=gorge_reflection(p,reflect(ray,n),rough,detail,px,sunlit);
	float shelf=exp(-depth*(.022+.019*(broad-.5)));
	float shallows=shelf*(.52+.48*sunlit);
	float light=clamp(.93+1.21*(rough-.49)+.41*(broad-.5),.58,1.35);
	vec3 water=mix(vec3(.006,.044,.071),vec3(.039,.165,.152),shallows);
	water*=light*(.45+sunlit*.58);
	water+=sunlit*light*mix(vec3(.009,.033,.035),vec3(.021,.051,.033),shelf);
	if(night>.5)water*=vec3(.17,.208,.357);
	float fresnel=1.-clamp(dot(-ray,n),0.,1.);
	float surface=.143+.75*pow(fresnel,2.55);
	vec3 col=mix(water,mirrored*light,surface);
	col*=1.-(.3*shelf+.163*(1.-surface))*(1.-sunlit);
	vec2 span=abs(p.xz-vec2(60.,-3790.));
	if(span.x<2840.&&span.y<310.){
		float deck_shadow=(1.-smoothstep(2580.,2840.,span.x))*(1.-smoothstep(0.,310.,span.y));
		vec2 foot=max(vec2(0.),vec2(abs(mod(span.x,1280.)-640.)-49.5,span.y-80.5));
		float contact=1.-smoothstep(0.,113.,length(foot));
		col*=1.-.19*deck_shadow-.47*contact;
		float spray=1.-smoothstep(0.,9.+15.*crest,length(foot));
		col+=mix(vec3(.158,.183,.214),vec3(.021,.038,.103),night)*spray*(.23+.77*detail);
	}
	if(p.z>160.&&p.z<2120.&&abs(p.x)<990.){
		float fold=roll+crest-.96;
		float flow=current(p,vec3(-619.,708.,138.),fold,feather-.48,fine,px)
			+current(p,vec3(672.,312.,94.),-fold,feather-.48,fine,px);
		vec3 bubbles=mix(vec3(.094,.255,.248),vec3(.017,.075,.108),night);
		col+=bubbles*min(1.,flow)*(.67+.33*sunlit)*(.67+.54*detail);
	}
	if(weight>.0){
		float bank=max(0.,channel.g-.502)*168.;
		float bank_edge=1.-smoothstep(2.,19.,bank);
		float eddy=textureLod(grain,p.xz*.00161+vec2(.003,-.005)*wind,0.).r;
		float phase=wind*1.46+6.*eddy+dot(p.xz,vec2(.007,-.011));
		float fleck=textureLod(grain,p.xz*.0141+wind*vec2(-.014,.021),clamp(log2(max(1.,px*3.6)),0.,5.)).r;
		float pulse=.5+.5*cos(phase+bank*.22+4.8*fleck);
		float surf=1.-smoothstep(1.,12.+11.*roll+18.*(ripple-.49),bank);
		float flecks=.11+.37*detail+.42*roll;
		flecks*=.32+.48*pulse+.69*smoothstep(.43,.65,fleck)*bank_edge;
		col+=mix(vec3(.17,.34,.35),vec3(.012,.044,.073),night)*surf*flecks*weight;
	}
	return col;
}
