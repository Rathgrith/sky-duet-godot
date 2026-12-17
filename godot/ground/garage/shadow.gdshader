shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never;

uniform float moonlight;
varying vec3 state;
varying vec2 p;
varying vec2 slope;
void vertex(){
    state=INSTANCE_CUSTOM.xyz;
    vec3 sun=transpose(mat3(MODEL_MATRIX))*vec3(.381,.247,-.892);
    slope=-sun.xz/sun.y;
    bool garage=abs(state.x)>1.5;
    float h=garage?(state.x>0.?33.:10.):(state.x>0.?14.:6.);
    vec2 reach=h*slope;
    vec2 lo=min(vec2(0.),reach)-(garage?vec2(56.,47.):vec2(16.,21.));
    vec2 hi=max(vec2(0.),reach)+(garage?vec2(56.,47.):vec2(16.,21.));
    lo.y=min(lo.y,garage?-74.:-53.);
    p=mix(lo,hi,VERTEX.xz*.5+.5);
    VERTEX=vec3(p.x,0.,p.y);
}
// The two axial slabs and one perpendicular to the light enclose
    // the convex hull of the base and its projected top.
    float prism(vec2 point,vec2 size,float height){
      vec2 shift=slope*(.5*height);
      vec2 q=point-shift;
      vec2 axis=abs(q)-abs(shift)-size;
      vec2 n=normalize(vec2(-slope.y,slope.x));
      return max(max(axis.x,axis.y),abs(dot(q,n))-dot(abs(n),size));
    }
    float pool(vec2 uv){return exp2(-dot(uv,uv));}
    void fragment(){
      float d=1./FRAGCOORD.w;
      float weight=smoothstep(7.,28.,d)*(1.-smoothstep(2650.,5860.,d));
      if(weight<.002)discard;
      float blur=clamp(.36*length(fwidth(p)),.18,4.);
      float body,shade,penumbra,contact;
      vec3 glow=vec3(0.);
      vec2 u=vec2(abs(p.x),p.y);
      bool live=state.x>0.;
      if(abs(state.x)>1.5){
        vec2 size=vec2(38.,27.);
        body=length(max(abs(p)-size,0.));
        contact=1.-smoothstep(.2,9.,body);
        shade=prism(p,size,live?22.:8.);
        if(live){
          shade=min(shade,prism(p-slope*21.,vec2(44.,34.),5.));
          shade=min(shade,prism(p-slope*25.,vec2(26.,12.),7.));
          float gate=pool((u-vec2(17.,-31.))/vec2(5.,14.));
          float lane=pool((p+vec2(0.,34.))/vec2(15.,18.));
          float window=pool((u-vec2(39.,0.))/vec2(7.,22.));
          glow=vec3(.02,.72,.58)*(gate+.36*lane*state.z);
          glow+=vec3(.72,.26,.061)*(.47*window+.33*lane*(1.-state.z));
          glow*=state.y;
        }
        penumbra=1.+blur+min(3.8,body*.023);
      }else{
        vec2 size=vec2(7.5,10.7);
        body=length(max(abs(p)-size,0.));
        contact=1.-smoothstep(.03,5.4,body);
        shade=prism(p,size,live?6.4:3.7);
        penumbra=.63+blur+min(1.7,body*.052);
        if(live){
          vec2 v=p-vec2(0.,.68);
          float h=clamp(dot(v,slope)/dot(slope,slope),6.4,12.);
          shade=min(shade,length(v-slope*h)-(6.1-.38*abs(h-9.)));
          float ahead=-p.y-11.;
          float cone=(u.x-3.-.063*ahead)/(1.95+.23*max(0.,ahead));
          float beam=smoothstep(-1.2,3.,ahead)*pool(vec2(cone,ahead/(6.3+12.*state.z)));
          float red=pool((u-vec2(3.,12.))/vec2(3.3,4.2));
          glow=vec3(.66,.021,.005)*red+vec3(.93,.86,.65)*beam*(.47+1.32*state.z);
          glow+=vec3(1.65,.48,.1)*state.y*pool(p/14.);
        }
      }
      float thrown=1.-smoothstep(-penumbra,penumbra,shade);
      float alpha=max(.71*contact,thrown*mix(.49,.17,moonlight));
      vec3 color=alpha*vec3(.009,.009,.024)+glow*mix(.138,.355,moonlight);
      ALBEDO=color*weight;
      ALPHA=alpha*weight;
    }
