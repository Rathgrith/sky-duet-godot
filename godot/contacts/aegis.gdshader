shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

// The four corners of each tile are transformed in world space by the
// instance basis. Its two half-axes also carry the fold and paper shear.
varying vec4 v;
void vertex(){
 v=vec4(VERTEX.xy,INSTANCE_CUSTOM.xy);
}
float band(float d,float blur){return 1.-smoothstep(-blur,blur,d);}
void fragment(){
 vec2 q=v.xy;
 float x=abs(q.x),y=abs(q.y);
 vec2 delta=fwidth(q);
 float aa=clamp(max(delta.x,delta.y)*.6,.012,.32);
 float detail=1.-smoothstep(.18,.57,aa*1.6);
 float border,filigree,body;
 vec3 base,trim,paper;
 if(v.z<.5){
   // Interlocking turbine teeth and a pair of inset running lights.
   float facet=max(x+.18*(1.-q.y),y);
   float d=max(facet,(x-.10)*.43+y-.22);
   body=band(d-.98,aa);
   border=band(abs(d-.85)-.065,aa);
   float rail=abs(q.y-.12+.27*x);
   float inset=max(abs(q.x)-.48,rail-.095);
   filigree=max(band(inset,aa),band(max(x-.26,abs(q.y+.53)-.061),aa));
   base=mix(vec3(.002,.025,.09),vec3(.013,.38,.53),smoothstep(-1.,1.,q.y));
   trim=vec3(.048,1.16,1.75);
   paper=vec3(1.57,2.38,2.49);
 }else{
   float d=max(x,y);
   body=band(d-.98,aa);
   border=band(min(abs(x-.84),abs(y-.93)*2.7)-.047,aa);
   float seal=x+abs(q.y-.22)*2.27;
   float knot=min(abs(seal-.55)-.073,seal-.18);
   float crossbar=max(x-.42,abs(q.y+.43)*2.1-.063);
   filigree=band(min(knot,min(crossbar,max(x-.09,abs(q.y+.48)-.27))),aa);
   base=mix(vec3(.14,.002,.136),vec3(.97,.017,.25),smoothstep(-.7,.78,q.y));
   trim=vec3(1.78,.78,.23);
   paper=vec3(2.32,1.66,1.26);
 }
 vec3 ink=mix(base,trim,border*(.67+.33*detail));
 ink=mix(ink,paper,filigree*detail);
 ALBEDO=ink;
 ALPHA=body*v.w;
}