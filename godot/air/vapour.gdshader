shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler3D noiseMap : filter_linear, repeat_enable;
uniform sampler3D volume : filter_linear, repeat_enable;
uniform vec2 deck;
uniform float lift;
uniform float wind;
uniform bool cyclone;
uniform vec2 vortex;
uniform float clock;
uniform sampler2D history : filter_nearest, repeat_disable;
uniform bool valley;
uniform vec3 mistLight;
varying vec4 trail;
varying vec2 illum;
varying float spiral;

vec3 sample_air(vec3 world) {
 vec2 point=world.xz+deck;
 point=cyclone?mat2(vortex,vec2(-vortex.y,vortex.x))*point:point+wind*vec2(9.,2.);
 float level=clamp((world.y-lift-720.)/5700.,.018,.98);
 vec3 cloud=textureLod(volume,vec3(point/26000.+.5,level),0.).rgb;
 float altitude=world.y-lift;
 float slab=step(720.,altitude)*(1.-step(6420.,altitude));
 if(valley)slab*=smoothstep(2340.,3410.,world.y);
 return mix(vec3(0.,1.,1.),cloud,slab);
}
int slot(int head,int j){
 return j==0 ? 1 : 3+2*((head+129-j)%128);
}
vec3 shed(int row,int k,float seed){
 vec4 mark=texelFetch(history,ivec2(k,row),0);
 float t=max(0.,clock-mark.w);
 vec3 bend=texelFetch(history,ivec2(k+1,row),0).xyz;
 float wave=mark.w*4.52+seed;
 vec3 drift=vec3(-7.3+.75*cos(wave*.63),-.83+.52*sin(wave)+.27*cos(wave*1.83),-1.73+.66*cos(wave*.81));
 return mark.xyz+smoothstep(.0,.62,t)*(drift*t-bend*(1.56+.66*min(t,3.)));
}
void vertex() {
 int row=int(UV.y+.5);
 vec4 state=texelFetch(history,ivec2(0,row),0);
 int head=int(state.x+.5);
 int last=int(state.y+.5)-1;
 if(last<1) {
  POSITION=vec4(2.,2.,2.,1.);
 }else{
 int j=min(int(UV.x+.5),last);
 int k=slot(head,j);
 vec4 origin=texelFetch(history,ivec2(k,row),0);
 vec4 force=texelFetch(history,ivec2(k+1,row),0);
 float age=max(0.,clock-origin.w);
 float fade=(1.-smoothstep(1.14,6.,age))/(1.+.81*age);
 float coil=state.w*length(force.xyz);
 vec3 world=shed(row,k,state.z);
 vec3 delta=shed(row,slot(head,min(j+1,last)),state.z)-shed(row,slot(head,max(0,j-1)),state.z);
 vec3 p=(VIEW_MATRIX*vec4(world,1.)).xyz;
 vec3 d=mat3(VIEW_MATRIX)*delta;
 vec2 axis=d.xy*p.z-p.xy*d.z;
 vec2 across=vec2(-axis.y,axis.x)/max(length(axis),.0001);

 float depth=length(p);
 float px=2.*abs(p.z)/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
 spiral=coil*(1.-smoothstep(.82,2.32,age));
 float radius=.182+.70*age+.33*age*age+
              abs(spiral)*(.112+.24*smoothstep(.0,.11,age)+.354*smoothstep(.0,.44,age));
 // Looking into an older curl, the tangent can reverse over a
 // distance shorter than the sheet's projected width. Taper the
 // inside of that bend before the strip folds across itself. The
 // narrow distant trails retain their original width and opacity.
 float crossing=length(cross(p,d))/max(.0001,depth*length(d));
 float spread=radius/max(1.,depth);
 float endOn=1.-smoothstep(.21,.52,crossing);
 float rollOff=smoothstep(.006,.029,spread)*endOn;
 float w=max(radius*(1.-.84*rollOff),px*1.72);
 p.xy+=across*VERTEX.x*min(w,max(.015,.14*abs(p.z)));
 POSITION=PROJECTION_MATRIX*vec4(p,1.);
 vec3 bank=sample_air(world);
 float sheet=bank.r+.96*sample_air(mix(CAMERA_POSITION_WORLD,world,.43)).r;
 float transmission=exp2(-depth*(.00038+.012*sheet));
 float visibility=smoothstep(3.+age*15.,17.+age*35.,depth)*(1.-smoothstep(2600.,5900.,depth));
 float coverage=clamp(radius/max(.001,w)*1.38,.31,1.);
 float strength=visibility*transmission*coverage*force.a*fade*(1.-rollOff);
 trail=vec4(VERTEX.x,age,origin.w*1.82+state.z,strength);
 illum=vec2(.62+.29*bank.g+.09*bank.b,min(1.,radius/max(.001,w)));
 }
}

void fragment(){
 float x=trail.x,age=trail.y,u=trail.z;
 // Give each shed pocket a fixed coordinate. Only slow billowing evolves
 // with age, so the texture stays with the air as the camera passes it.
 float loose=smoothstep(.0,1.05,age);
 vec3 billow=texture(noiseMap,vec3(u*1.07,x*.232+age*.019,age*.083)).rgb;
 vec3 fine=texture(noiseMap,vec3(u*2.21,x*.47-age*.047,age*.091)).rgb;
 float curl=loose*illum.y;
 float plume=clamp(.82+.23*sin(u*7.8)+.16*sin(u*29.2+billow.g*2.6),.22,1.);
 float bend=curl*((billow.r-.49)*.64+(fine.r-.50)*.17);
 float crossSection=abs(x-bend);
 float width=mix(.85,1.0,loose)+curl*((billow.g-.58)*.47+(fine.r-.5)*.22);
 float core=1.-smoothstep(0.,mix(.44,.79,loose)+.27*(1.-illum.y),crossSection);
 float envelope=1.-smoothstep(.07,width,crossSection);
 float detail=mix(1.,clamp(.84+1.34*(billow.r-.50)+.85*(fine.g-.52)+.91*(fine.r-.5),.03,1.32),curl);
 float veil=(.51*envelope+.49*core)*detail*(1.-smoothstep(.78,1.,abs(x)));
 // Two filaments curl in opposite directions on the two wings.
 // Fade before the pitch drops below a few pixels in the distance.
 float phase=u*19.3+age*4.63-8.8*(1.-exp(-age*14.))+1.82*billow.g;
 float twist=abs(spiral)*smoothstep(0.,.056,age)*illum.y*(1.-smoothstep(.53,2.92,fwidth(phase)));
 float arc=.389*sin(phase)*sign(spiral);
 float rope=1.-smoothstep(.0,.296,abs(x-.67*bend-arc));
 float thread=1.-smoothstep(.0,.178,abs(x-.51*bend+arc));
 veil=mix(veil,(.36*envelope+rope*(.58+.16*cos(phase))+.32*thread)*detail,twist);
 float alpha=trail.w*veil*mix(.65,.58*plume,loose);
 vec3 color=mistLight*illum.x*(1.02+.15*core+.18*twist*rope+.37*(billow.r-.53)*curl);
 ALBEDO=color*1.087; ALPHA=min(alpha*1.055,.82);
}
