shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_premul_alpha;
#include "res://scenery/valley_color.gdshaderinc"
// Valley fleet. The same deterministic field breaks up the stern trails,
// turbulent water, smoke and spray. All share the mission clock.
uniform sampler2D salt : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float night;
varying vec2 uv0;
varying vec2 river;
varying vec4 state;
varying vec4 stream;
// Column 0 stores semi-axes and phase, column 1 angular rate and orbit
// orientation. Column 2 carries hull scale and local bow orientation.
void vertex(){
    vec4 axes=vec4(MODEL_MATRIX[0].xyz,MODEL_MATRIX[1].x);
    float scale=MODEL_MATRIX[2].x;
    vec2 dir=MODEL_MATRIX[2].yz;
    vec4 point=MODEL_MATRIX[3];
    point.xz+=mat2(dir,vec2(-dir.y,dir.x))*VERTEX.xz*scale;
    uv0=VERTEX.xz;
    state=INSTANCE_CUSTOM;
    stream=vec4(0.);
    if(VERTEX.y>.5){
      vec2 orientation=MODEL_MATRIX[1].yz;
      mat2 basis=mat2(orientation,vec2(-orientation.y,orientation.x));
      vec2 origin=MODEL_MATRIX[3].xz-basis*(axes.xy*vec2(cos(axes.z),sin(axes.z)));
     float seconds=VERTEX.z*(7.5+3.2*scale);
     float phase=axes.z-axes.w*seconds;
     vec2 cs=vec2(cos(phase),sin(phase));
     vec2 center=cs*axes.xy;
     vec2 d=vec2(-cs.y,cs.x)*axes.xy;
     vec2 t=normalize(d)*sign(axes.w);
     vec2 n=vec2(-t.y,t.x);
     float speed=abs(axes.w)*length(d);
     float angular=axes.w*axes.x*axes.y/dot(d,d);
     // The stern moves sideways when the hull turns. Its own perpendicular
     // keeps both edges of a wide ribbon smooth on the tightest bend.
     float stern=47.*scale;
     // Newly released water carries a short aft impulse. Differentiate the
     // displaced path as well so the inner edge stays clear of the stern.
     float jet=14.*sqrt(scale);
     float decay=exp(-seconds/1.5);
     float h=seconds*decay,dh=decay*(1.-seconds/1.5);
     float slip=.28*angular*stern;
     float ds=slip*2.*axes.w*cs.x*cs.y*(axes.x*axes.x-axes.y*axes.y)/dot(d,d);
     float along=stern+jet*h;
     vec2 side=normalize((speed+jet*dh+angular*slip*h)*n+(angular*along-slip*dh-ds*h)*t);
     float width=7.+9.*scale+(13.+3.*scale)*smoothstep(.73,3.91,seconds);
     float across=VERTEX.x*width;
     vec2 wake=center-along*t-h*slip*n+side*across;
      point.xz=origin+basis*wake;
      uv0=vec2(across,seconds);
      stream=vec4(scale,min(1.,speed/19.),VERTEX.z,width);
    }
    river=point.xz-vec2(0.,1050.);
    POSITION=PROJECTION_MATRIX*VIEW_MATRIX*point;
}

 // Seed eddies in river space. A patch of foam left on the outside of
 // a bend continues to break up in place as the ship turns away.
 vec4 churn(vec2 p,float sunk){
    float scale=stream.x,drive=stream.y,t=stream.z;
    float age=p.y+sunk;
    vec2 st=river*.00115+clock*vec2(.00031,-.00038);
    vec4 a=texture(salt,st);
    vec4 b=texture(salt,st*3.47+.041*a.rg+age*.0024);
    vec4 c=texture(salt,st*11.4+.06*b.gb-age*.009);
    float f=.37*a.b+.35*b.a+.28*c.g;
    float curl=(a.r-.5)*2.3+(b.r-.5)*1.14;
    float spread=scale*(5.3+3.3*sqrt(age));
    float x=abs(p.x+curl*(.93+.38*age));
    float v=x/spread;
    float stain=1.-smoothstep(.35,1.22,v);
    float boil=1.-smoothstep(.04,.63,abs(v-.46+.62*(f-.5)));
    float ridge=scale*6.+(1.37+1.31*drive)*age+curl*1.51;
    float crest=1.-smoothstep(.12,1.4+age*.41,abs(x-ridge));
    float fleck=smoothstep(.30,.76,f+.13*boil+.07*crest);
    float breakUp=mix(.14,1.,fleck);
    float froth=breakUp*(boil*.81+stain*.26+crest*.56);
    float life=1.-smoothstep(.04,1.,t+sunk*.068);
    float edge=1.-smoothstep(.74,1.,abs(p.x)/stream.w);
    float power=(.39+.61*drive)*life*edge*smoothstep(0.,.21,p.y);
    power*=1.-smoothstep(1.2,4.94,sunk);
    vec3 foam=mix(vec3(.57,.81,.96),vec3(.11,.218,.35),night);
    vec3 deep=mix(vec3(.026,.193,.204),vec3(.014,.06,.115),night);
    vec3 color=mix(deep,foam*(.28+.73*fleck),min(1.,froth*1.44));
    float alpha=power*min(.78,.15*stain+.81*froth);
    return vec4(color*alpha,alpha);
 }
vec4 surface(float depth){
      float haze=1.-smoothstep(3600.,7100.,depth);
      if(stream.x>0.)return churn(uv0,state.y)*haze;
      float speed=state.x,age=state.y,phase=state.z,light=state.w;
      vec2 p=uv0;
      float running=clock+phase;
      vec2 uv=p*vec2(.0021,.0015)-running*vec2(.001,.013);
      vec4 a=texture(salt,uv*.47);
      vec4 b=texture(salt,uv*1.43+a.rg*.027);
      vec4 c=texture(salt,uv*4.88+b.ab*.021);
      float rough=.34*a.a+.31*b.b+.35*c.r;
      float x=abs(p.x);
      float d=p.y+49.;
      float halfBeam=(2.+5.9*smoothstep(-1.,26.,d))*(1.-.21*smoothstep(65.,102.,d));
      float contact=(1.-smoothstep(99.,116.,d))*smoothstep(-6.,10.,d)*
           (1.-smoothstep(-4.,8.,x-halfBeam));
      float wash=x-halfBeam+3.1*(rough-.5);
      float front=(1.-smoothstep(0.,41.,d));
      float bow=1.-smoothstep(0.,3.+4.*front,abs(wash-2.31));
      bow*=smoothstep(-4.,5.,d)*(1.-smoothstep(88.,113.,d));
      float flare=max(0.,d*.32)+halfBeam+3.*(a.g-.42);
      float lip=1.-smoothstep(.0,2.+.19*flare,abs(x-flare));
      lip*=smoothstep(.0,22.,d)*(1.-smoothstep(48.,148.,d));
      float foam=speed*.72*lip+bow*(.34+.75*speed);
      float pool=1.-smoothstep(2.,4.83,age);
      float wake=abs(length(p*vec2(1.,.64))-age*11.-8.+6.*(a.r-.5));
      foam+=smoothstep(.0,.51,age)*(1.-smoothstep(0.,3.2+age*1.45,wake));
      float lace=smoothstep(.32,.79,rough+.11*foam);
      vec3 white=mix(vec3(.69,.83,.97),vec3(.135,.24,.39),night);
      float shore=pool*min(1.,foam*(.12+.92*lace));
      vec3 result=white*(.21+.91*lace)*shore;
      float alpha=clamp(.72*contact*pool+shore,.0,.91);
      float drift=p.x+12.*(b.a-.5);
      float strip=exp(-.0034*drift*drift-.00054*(p.y+2.)*(p.y+2.));
      result+=vec3(1.,.068,.021)*strip*light*(.086+.43*night)*smoothstep(.38,.67,rough);
      float edge=1.-smoothstep(48.,64.,max(x,-p.y-7.));
      float fade=edge*haze*(1.-smoothstep(95.,112.,p.y));
      return vec4(result*fade,alpha*fade);
}
void fragment(){
    vec4 paint=surface(1./FRAGCOORD.w);
    ALBEDO=paint.rgb;
    if(OUTPUT_IS_SRGB)ALBEDO=valley_paint(paint.rgb/max(.0001,paint.a))*max(.0001,paint.a);
    ALPHA=paint.a;
}
