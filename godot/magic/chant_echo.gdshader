shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 moment;
uniform mat4 rest;
varying vec3 at;
varying vec3 eye;
varying vec3 face;
void vertex(){
 at=(rest*vec4(VERTEX,1.)).xyz;
 face=mat3(MODELVIEW_MATRIX)*NORMAL;
 eye=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}


 float band(float p,float w){
   float a=max(.00005,.67*fwidth(p));
   return 1.-smoothstep(w-a,w+a,abs(p));
 }
 void fragment(){
   float t=moment.x;
   float x=abs(at.x),z=at.z;
   vec3 n=normalize(face),v=normalize(eye);
   float rim=pow(1.-clamp(abs(dot(n,v)),0.,1.),2.25);
   float wash=.5+.5*dot(n,normalize(vec3(.46,.81,.37)));
   float path=z+.4-.31*x;
   float sweep=smoothstep(.03,.59,t);
   float paper=.6+.4*cos(49.*z-8.*x);
   vec3 cyan=vec3(.044,.94,2.06);
   vec3 silk=vec3(1.36,2.57,2.93);
   vec3 gold=vec3(2.64,1.33,.26);
   vec3 dark=vec3(.009,.035,.098);
   float inks=band(z-x*1.06+.145,.005)+band(z-x*.82+.045,.002)+band(x-.021,.0021);
   float canopy=length(vec2(x/.032,(z+.242)/.1));
   float mask=1.-smoothstep(.9,1.08,canopy);
   float stripe=(z-.93*x)*37.;
   float hatch=(1.-smoothstep(.11,.36,fwidth(stripe)))*(1.-smoothstep(.04,.107,abs(fract(stripe)-.5)));
   float panels=.42+.58*step(.0,sin(71.*x+4.)*cos(35.*z));
   vec3 col=dark+vec3(.008,.146,.29)*wash*(.49+.38*paper+.25*panels);
   col+=vec3(.01,.055,.156)*hatch+vec3(.04,.33,.47)*inks;
   vec3 edge=mix(cyan,gold,smoothstep(.278,.34,x));
   col+=rim*(edge*1.43+.21);
   float level=abs(path-sweep*1.21+.11);
   col+=edge*(.69*exp(-level*11.)+band(level,.009)*.78);
   float fillet=band(z-.83*x-.017,.013)+band(z-.83*x-.045,.0027);
   col+=gold*(.61*fillet+.57*band(x-.066,.003)+.37*band(z-.367,.004));
   col+=silk*(.27*band(x-.002,.003)+.31*band(z-.384,.002));
   col=mix(col,vec3(.015,.092,.162)+gold*.48*wash+.76*band(canopy-.7,.058),mask);
   float outWave=smoothstep(.85,1.41,t);
   float k=.77-z-outWave*1.63+.04*sin(66.*at.x+31.*z);
   float a=smoothstep(.0,.16,k)*moment.y;
   col+=edge*(1.-smoothstep(.0,.31,k));
   ALBEDO=col; ALPHA=clamp(a*.86,0.,1.);
 }
