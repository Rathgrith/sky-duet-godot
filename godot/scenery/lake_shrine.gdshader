shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contact : repeat_disable, filter_linear;
uniform float night;
uniform float moment;
varying vec3 p;
varying vec3 n;
varying vec3 v;
varying vec4 paint;
varying float gate_id;

void vertex(){
 gate_id=UV2.x;
 float scale=gate_id<.5?1.:(gate_id<1.5?1.09:1.23);
 float z=gate_id<.5?-1220.:(gate_id<1.5?-2630.:-4100.);
 vec3 origin=vec3(0.,1960.,z);
 p=(VERTEX-origin)/scale;
 vec3 vertex=p;
 if(UV2.y==3.){
   // Zig-zags share a continuous attachment distance along a paper streamer.
   float wave=sin(moment*2.15+p.x*.066-UV.y*3.7);
   vertex.xz+=vec2(3.+wave*4.,9.+wave*6.+2.*sin(moment*3.8+p.x*.12))*UV.y;
   vertex.y+=wave*UV.y*1.7;
 }
 if(UV2.y==10.){
   float phase=p.x*.15+moment*1.8-UV.y*3.1;
   vertex.xz+=UV.y*UV.y*vec2(4.+3.5*cos(phase),3.*sin(phase));
 }

 n=NORMAL;
 paint=vec4(COLOR.rgb*COLOR.rgb,UV2.y);
 VERTEX=vertex*scale+origin;
 v=CAMERA_POSITION_WORLD-VERTEX;
}

const vec3 sun=vec3(.381,.247,-.892);
const vec3 amber=vec3(1.,.734,.385);
float detail(vec2 t){return texture(grain,t).r-.48;}

void fragment(){
 vec3 N=normalize(n)*(FRONT_FACING?1.:-1.);
 vec3 V=normalize(v);
 float kind=paint.w;
 bool gilt=kind>.5&&kind<1.5;
 float depth=length(v);
 vec2 uv=vec2(p.x-.68*p.z,p.y+.59*p.z);
 float patchy=detail(uv*.006),pepper=detail(uv*.063);
 float variation=patchy*.67+pepper;
 float shine=gilt?.56:.09;
 float power=gilt?64.:34.;
 vec3 albedo=paint.rgb;
 if(kind<.5){
   // Two orientations of stretched, mip-filtered lacquer grain.
   bool vertical=abs(p.x)<254.&&abs(p.x)>160.&&p.y<211.;
   vec2 cut=vertical?uv:uv.yx;
   variation=.46*patchy+.55*pepper+.99*detail(cut*vec2(.063,.003)+patchy*.1);
   float fade=smoothstep(.22,.48,variation);
   albedo=mix(albedo,vec3(.24,.085,.045),.33*fade);
 }else if(kind>1.5&&kind<2.5){
   // Three intertwined cords, with finer threads around each one.
   float braid=(UV.x*3.-UV.y*21.)*6.283;
   float atten=1.-smoothstep(.5,3.,fwidth(braid));
   variation+=atten*(.23*sin(braid)-.24*pow(.5+.5*cos(braid),5.));
   variation+=.12*cos(braid*5.)*(1.-smoothstep(.12,.63,fwidth(braid)));
 }else if(kind>4.5&&kind<5.5){
   vec2 strata=vec2(p.x-.58*p.z,p.y+.26*p.z+.17*p.x);
   vec2 moss=mix(strata,p.xz,smoothstep(.52,.86,abs(N.y)));
   float scree=detail(moss*.052);
   float fault=detail(strata*vec2(.019,.05)+.64*patchy+.13*scree);
   float fleck=detail(moss*.21);
   float ledge=smoothstep(.32,.82,N.y+.56*patchy-.21*fault);
   N=normalize(N+vec3(fault,scree,fleck)*1.16);
   variation=2.21*fault+2.09*fleck+patchy+scree;
   float lichen=smoothstep(.29,.74,ledge+fault+scree);
   albedo=mix(albedo,vec3(.061,.123,.042),lichen*.79);
   albedo*=.35+.78*smoothstep(-488.,-203.,p.y+154.*scree);
   vec2 footprint=clamp((p.xz+vec2(800.,440.))/vec2(1600.,800.),vec2(.002),vec2(.998));
   float foot=texture(contact,vec2(footprint.x,(gate_id+footprint.y)/3.)).r;
   albedo*=1.-.86*foot*smoothstep(-315.,-235.,p.y);
   shine=.014;
 }else if(kind>5.5&&kind<7.5){
   vec2 tuft=p.xy+vec2(-.43,.6)*p.z;
   vec2 leaf=vec2(.85*p.x+.47*p.y,.77*p.z-.65*p.y);
   float fine=detail(leaf*.124);
   float broad=detail(tuft*.036);
   float leaves=pepper*2.19+fine*2.24+broad*.99;
   float silhouette=dot(normalize(n),V);
   if(silhouette+leaves<.341)discard;
   variation=leaves*1.63+broad;
   N=normalize(N+vec3(pepper,broad,fine)*3.7);
   shine=.021;
 }else if(kind>10.5){
   vec2 cells=UV*vec2(7.,5.);
   cells.x+=mod(floor(cells.y),2.)*.5;
   vec2 joint=abs(fract(cells+.5)-.5);
   float mortar=min(joint.x,joint.y);
   float seams=smoothstep(.008,.059,mortar);
   float inset=pow(abs(UV.y*2.-1.),2.);
   vec2 foot=vec2(abs(UV.x-.5),abs(UV.y-.5)-.36);
   float cover=1.-.76*exp(-28.*dot(foot,foot));
   albedo*=mix(1.,.38,inset)*(.62+.38*seams)*cover;
 }else if(kind>9.5){
   float branch=detail(uv*vec2(.088,.018));
   if(.013+branch+pepper*.56+.14*(1.-UV.y)-.14*abs(UV.x-.5)<0.)discard;
   variation+=branch+pepper;
   shine=.013;
 }else if(kind>7.5){
   float tile=p.x+.36*p.z;
   float flutes=(.14*sin(tile*1.85)+.082*cos(tile*3.7))*(1.-smoothstep(.41,2.1,fwidth(tile)));
   variation+=flutes;
 }
 vec3 ambient=mix(vec3(.222,.189,.216),vec3(.76,.89,1.17),.5+.5*N.y);
 float lambert=max(0.,dot(N,sun)+.23*pepper);
 float spec=pow(max(0.,dot(reflect(-V,N),sun)),power);
 float fresnel=pow(1.-max(0.,dot(V,N)),3.);
 float edge=max(0.,dot(V,-sun));
 vec3 c=albedo*(ambient+1.78*amber*lambert);
 c*=clamp(.96+variation,.31,1.6);
 c+=shine*(spec*amber*3.6+fresnel*vec3(.48,.58,.85)*(.2+edge*.92));
 if(kind<.5){
   float y=p.y;
   float joint=exp(-abs(y-207.)*.047)+.77*exp(-abs(y-251.)*.061);
   float under=smoothstep(167.,189.,abs(p.x))*(1.-smoothstep(225.,264.,abs(p.x)));
   float line=exp(-abs(y+142.)*.031);
   c*=1.-under*(joint*.41+line*.38);
 }
 if(gilt)c+=albedo*vec3(.34,.55,.77)*smoothstep(-.31,.26,reflect(-V,N).y);
 if(night>.5){
   c*=vec3(.196,.228,.378);
   // Light spilling from paired lanterns onto the outer pillar beams.
   vec3 delta=vec3(abs(p.x)-297.,p.y-164.,p.z);
   c+=albedo*vec3(1.53,.59,.17)*exp(-.00024*dot(delta,delta));
   c+=vec3(.052,.14,.35)*fresnel*(.14+edge*.41);
 }
 if(kind>2.5&&kind<3.5)c+=night>.5?vec3(.12,.15,.23):vec3(.61,.53,.42);
 if(kind>3.5&&kind<4.5)c=albedo*(4.2+.32*sin(moment*1.55+p.x*.018)+variation);
 if(kind>5.5&&kind<7.5)c+=albedo*vec3(.23,.14,.12)*edge;
 if(kind>8.5&&kind<9.5){
   // Shoji mullions lit from within, filtered in screen space at distance.
   vec2 cell=UV*vec2(23.,5.);
   vec2 line=abs(fract(cell+.5)-.5);
   vec2 fw=max(vec2(.001),fwidth(cell));
   vec2 frame=smoothstep(.062-.58*fw,.062+.58*fw,line);
   frame=mix(frame,vec2(.84),smoothstep(.48,.95,fw));
   c=albedo*vec3(1.98,1.38,.73)*(.078+.932*frame.x*frame.y)*(.8+.36*UV.y+patchy);
 }
 float fog=1.-exp(-depth*(.000009+depth*.000000021));
 vec3 vapour=mix(vec3(.23,.4,.65),vec3(.67,.71,.87),pow(edge,6.));
 if(night>.5)vapour=vec3(.014,.038,.082)+vec3(.018,.023,.035)*pow(edge,6.);
 ALBEDO=mix(c,vapour,fog);
}
