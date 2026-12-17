shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float star;
uniform float gain;
varying vec3 P;
void vertex(){ P=VERTEX; }


   void fragment(){
    vec3 n=normalize(NORMAL),eye=normalize(VIEW);
    vec3 key=normalize(vec3(-.51,.72,.52));
    float fresnel=pow(1.-clamp(dot(n,eye),0.,1.),2.);
    float light=dot(key,n)*.5+.5;
    vec3 halfVec=normalize(eye+key);
    float glint=pow(max(dot(halfVec,n),0.),105.);
    vec3 color;
    if(star>.5){
      float bevel=1.-smoothstep(.065,.132,abs(P.z));
      float cut=pow(light,3.);
      vec3 facet=mix(vec3(.33,.041,.006),vec3(2.24,1.157,.065),cut);
      float halo=smoothstep(.26,.49,abs(P.z));
      color=mix(facet,vec3(1.89,.75,.103),bevel);
      color+=vec3(.68,1.05,1.67)*halo*halo;
      color+=fresnel*vec3(.21,.53,1.52);
    }else{
      // The two lobes are inlaid on the sphere, on both faces. Read as
      // a continuous design when photographed from above or from the side.
      vec2 p=P.xy*1.16;
      float u=length(p-vec2(0.,.5)),d=length(p+vec2(0.,.5));
      float sd=max(min(p.x,u-.5),.5-d);
      sd=max(min(sd,d-.126),.126-u);
      float aa=clamp(fwidth(sd)*.57,.009,.14);
      float ink=smoothstep(-aa,aa,sd);
      vec3 pigment=mix(vec3(1.07,.916,.797),vec3(.575,.001,.011),ink);
      float shoulder=smoothstep(.86,1.12,length(p));
      color=mix(pigment,vec3(.263,.003,.026),shoulder)*(.51+.53*light)+vec3(.005,.004,.013);
      float gilt=min(abs(sd)+max(0.,length(p)-1.027),abs(length(p)-1.036));
      color=mix(color,vec3(1.23,.48,.057),1.-smoothstep(.009,.015+aa,gilt));
      color+=fresnel*vec3(1.1,.363,.15);
    }
    color*=gain;
    color+=vec3(1.32,1.16,.94)*glint;
    ALBEDO=color;
   }
