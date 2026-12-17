shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// One row per live charm. A single mesh contains the continuous strip
// and enamel face. Empty stations collapse onto the oldest sample.
uniform float t;
uniform sampler2D history : filter_nearest, repeat_disable;
varying vec4 ink;
varying vec3 uvw;
varying float phase;
void vertex(){
 int row=INSTANCE_ID;
 int j=int(VERTEX.x);
 int last=int(INSTANCE_CUSTOM.x);
 int ix=min(j,last);
 vec3 center=texelFetch(history,ivec2(ix,row),0).xyz;
 vec4 p=MODELVIEW_MATRIX*vec4(center,1.);
 float z=-p.z;
 float dist=length(center);
 float energy=INSTANCE_CUSTOM.y;
 float a=COLOR.a;
 if(VERTEX.z<.5){
   vec3 tangent=texelFetch(history,ivec2(max(ix-1,0),row),0).xyz-texelFetch(history,ivec2(min(ix+1,last),row),0).xyz;
   vec3 d=mat3(MODELVIEW_MATRIX)*tangent;
   vec2 projected=d.xy*z+p.xy*d.z;
   vec2 n=vec2(-projected.y,projected.x)/max(.00001,length(projected));
   float u=float(ix)/42.;
   float taper=(1.-smoothstep(.03,1.,u))*smoothstep(0.,22.,dist);
   float width=clamp(dist*.018,.19,9.6)*(.36+.64*taper)*energy;
   p.xy+=UV.x*n*min(width,max(.001,z*.024));
   a*=taper*INSTANCE_CUSTOM.z;
   uvw=vec3(UV.x,u,0.);
 }else{
   float width=clamp(dist*.023,1.2,14.)*energy;
   p.xy+=UV*min(width,max(.001,z*.046));
   uvw=vec3(UV,INSTANCE_CUSTOM.w<0.?2.:1.);
 }
 ink=vec4(COLOR.rgb,a*smoothstep(3.,16.,z));
 phase=abs(INSTANCE_CUSTOM.w)-1.;
 POSITION=PROJECTION_MATRIX*p;
}

 void fragment(){
   vec2 q=uvw.xy;
   vec3 col=ink.rgb;
   float alpha=ink.a;
   if(uvw.z<.5){
     float v=q.y;
     float u=q.x;
     float wave=sin(v*19.-t*6.);
     float hot=.5+.5*sin(v*22.-t*10.);
     float edge=abs(u);
     float aa=clamp(fwidth(u)*.53,.04,.49);
     float core=1.-smoothstep(.07,.16+aa,abs(u-.17*wave));
     float filament=1.-smoothstep(.023,.04+aa,abs(edge-.67-.088*wave));
     float satin=exp(-u*u*4.);
     vec3 base=col*(.56+1.16*satin+.26*hot);
     vec3 hue=base+vec3(1.,.88,.61)*(.83*filament+1.66*core);
     col=mix(.59*col,hue,1.-smoothstep(.61,.99,edge));
     alpha*=min(1.,(.26+.6*satin+.48*filament+.46*core)*(1.-smoothstep(.78,1.,edge)));
   }else{
     float r=length(q);
     if(r>1.)discard;
     float aa=clamp(fwidth(r)*.48,.018,.145);
     // A spinning inlay sits below two fine gold rims. Use an analytic
     // face so the comma and its pearl survive the close camera.
     float a=phase+t*2.16;
     vec2 p=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*q;
     float d=length(p-vec2(0.,.335)),e=length(p+vec2(0.,.335));
     float yin=max(min(p.x,d-.335),.335-e);
     yin=max(min(yin,e-.105),.105-d);
     float star=r-(.425+.152*cos(5.*atan(p.y,p.x+.00001)));
     float sd=uvw.z>1.5?-star:yin;
     float face=smoothstep(-aa,aa,sd);
     vec3 pearl=vec3(2.12,1.78,1.42)+.71*col;
     vec3 glass=col*(1.72-.99*r-.46*q.y)+vec3(.022,.003,.052);
     vec3 stone=mix(glass,pearl,face);
     float rim=1.-smoothstep(.65-aa,.69+aa,r);
     float ring=1.-smoothstep(.036,.048+aa,abs(r-.798));
     float gild=1.-smoothstep(.017,.033+aa,abs(r-.938));
     col=mix(.075*col,stone,rim)+vec3(2.4,1.38,.46)*ring+gild*mix(col,pearl,.59);
     col+=vec3(1.8)*exp(-88.*dot(q-vec2(-.26,.37),q-vec2(-.26,.37)));
     alpha*=clamp(1.-smoothstep(.82,.86+aa,r)+gild,0.,1.);
   }
   ALBEDO=col; ALPHA=clamp(alpha,0.,1.);
 }
