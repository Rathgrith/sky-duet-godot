shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
// Ground crystal facets and internal rays from shrine-prism.

 uniform float clock;
uniform float damage;
uniform float charge;
uniform float power;
uniform float hit;
uniform float amber;
 varying vec3 p;
varying vec3 eye;
varying vec3 n;
varying vec3 edge;
 varying float distance_view;
 void vertex(){
   p=VERTEX/mix(28.,40.,amber);
   n=NORMAL;
   edge=vec3(UV,1.-UV.x-UV.y);
   vec4 v=MODELVIEW_MATRIX*vec4(VERTEX,1.);
   eye=transpose(mat3(MODELVIEW_MATRIX))*(-v.xyz);
   distance_view=-v.z;
 }
 // Two opposing sets of pavilion facets. The first plane reached by the
 // refracted ray determines the reflected horizon and optical path length.
 void plane(vec3 a,vec3 ray,vec3 m,float bound,inout float dist,inout vec3 back){
   float d=dot(ray,m);
   float t=(bound-dot(a,m))/max(.0001,d);
   if(d>.0001&&t<dist){back=normalize(m);dist=t;}
 }
 vec3 env(vec3 ray,float u){
   float s=ray.y+.16*ray.x-.08;
   float window=smoothstep(-.025,.02,s);
   float line=exp(-abs(s-.035)*38.);
   float flash=pow(max(dot(ray,normalize(vec3(-.34,.53,.78))),0.),36.);
   float swath=smoothstep(.92,1.,cos(9.*ray.x-4.*ray.z+u*.47));
   return mix(vec3(.019,.013,.043),vec3(.30,.26,.49),window)
    +vec3(1.,.77,.62)*(line*.73+flash*5.)+swath*(.08+.29*window);
 }
 // Fixed internal inclusions. Damage uncovers the same veins when rewinding
 // or restoring a checkpoint. The fracture network never slides over a face.
 float crack(vec2 uv){
   vec2 cell=floor(uv),f=fract(uv);
   vec2 closest=vec2(9.);
   for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
     vec2 k=vec2(float(i),float(j));
     vec3 m=fract(vec3((k+cell).xyx)*vec3(.1031,.103,.0973));
     m+=dot(m,m.yzx+33.33);
     vec2 v=k+.12+.76*fract((m.xx+m.yz)*m.zy)-f;
     float d=dot(v,v);
     closest=vec2(min(d,closest.x),min(max(d,closest.x),closest.y));
   }
   return sqrt(closest.y)-sqrt(closest.x);
 }
 void fragment(){
   vec3 viewer=normalize(eye),N=normalize(n);
   float facing=max(.0,dot(N,viewer)),rim=pow(1.-min(facing,1.),3.);
   vec3 ray=refract(-viewer,N,.63);
   float dist=6.;
   vec3 back=-N;
   for(int i=0;i<8;i++){
    vec3 q=vec3((i&1)==0?-1.:1.,(i&2)==0?-.69:.69,(i&4)==0?-1.:1.);
    plane(p,ray,q,1.30,dist,back);
    plane(p,ray,vec3(q.x,q.y*.88,0.),1.065,dist,back);
    plane(p,ray,vec3(0.,q.y*.88,q.z),1.065,dist,back);
   }
   vec3 rear=p+dist*ray;
   vec3 bounce=reflect(ray,back);
   vec3 reflected=reflect(-viewer,N);
   float path=clamp(-dot(p,ray),0.,dist);
   vec3 mid=p+ray*path;
   float core=length(mid*vec3(1.,.76,1.));
   float heart=exp(-core*9.3);
   float flux=.5+.5*cos(clock*2.52);
   float fold=abs(rear.x*rear.z+rear.y*.39);
   float lobe=abs(sin(7.*fold+4.*bounce.x-1.7*clock+2.*bounce.y));
   float caustic=.026/(.025+lobe*lobe);
   vec3 seam=edge/max(fwidth(edge),vec3(.00002));
   float bevel=1.-smoothstep(.14,1.14,min(min(seam.x,seam.y),seam.z));
   float pixel=max(.0001,length(fwidth(p)));
   float focus=1.-smoothstep(.062,.255,pixel);
   vec3 dye=mix(vec3(1.,.003,.035),vec3(1.,.265,.003),amber);
   vec3 fire=mix(vec3(1.,.079,.065),vec3(1.,.48,.051),amber);
   vec3 warm=vec3(1.,.81,.58);
   vec3 inner=env(bounce,clock);
   vec3 glass=env(reflected,clock);
   vec3 edgeLight=mix(vec3(.91,.24,.29),vec3(1.,.74,.31),amber);
   // Dark return bands on alternate cuts leave room for the hot inner
   // seam in the film curve. Distant crystals resolve to a single spark.
   float gate=smoothstep(-.34,.71,dot(N,vec3(.41,.78,-.46)));
   float split=abs(dot(bounce,vec3(.37,-.63,.68)));
   float facet=.041+.89*gate*gate+.74*split*split*split;
   float thread=abs(abs(rear.x)-abs(rear.z)+.17*rear.y);
   vec3 c=vec3(.009,.001,.014)+dye*(.076+.14*flux)
       +inner*(dye*2.6+.019)+.084*glass;
   c*=facet*(.29+.93*exp(-.86*dist));
   c+=fire*(.46*caustic*facet+.059*flux+charge*.118+.61*exp(-thread*24.));
   c+=mix(fire,warm,smoothstep(.24,.97,heart))*heart*(3.7+2.1*flux+charge*3.);
   c+=rim*(.21+.95*glass)+bevel*focus*(.021+.42*glass+.22*edgeLight);
   c=mix(dye*1.19+fire*.29,c,.29+.71*focus);
   if(damage>.0&&focus>.0){
    vec2 uv=vec2(p.x-p.z*.78,p.y+.27*p.z+.47*p.x)*2.26;
    float vein=crack(uv+.025*sin(uv.yx*19.));
    float open=smoothstep(.035,.47,damage-abs(p.y*.42+.24*p.x));
    float line=1.-smoothstep(.009,.028+pixel*1.3,vein);
    c=mix(c,c*.13,open*focus*(1.-smoothstep(.018,.087+pixel,vein)));
    c+=open*line*focus*(1.14*warm+2.1*fire);
   }
   c+=fire*hit*1.55+warm*hit*hit;
   vec3 spent=vec3(.009,.007,.021)+glass*vec3(.11,.16,.23)+inner*.034+bevel*focus*.022;
   c=mix(spent,c,power);
   c=mix(c,vec3(.10,.053,.096),1.-exp(-distance_view*distance_view*.000000018));
   ALBEDO=c;
   ALBEDO=valley_paint(ALBEDO);
}
