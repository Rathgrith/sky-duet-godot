shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;
// Use the current camera for chase, flyby and photo mode. The simulation
// supplies one volume in aircraft coordinates. Occlude it with scene depth.
uniform vec4 veilPulse;
uniform vec3 veilLit;
uniform vec3 veilsun;
uniform float inverse_size;
uniform sampler2D depthMap : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D wind : filter_linear, repeat_enable;
varying mat3 axes;
varying vec3 eyeLocal;
void vertex(){
 axes=transpose(mat3(MODEL_MATRIX));
 eyeLocal=axes*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*inverse_size;
 POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
 float opaque=textureLod(depthMap,SCREEN_UV,0.).r;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 vec3 ndc=vec3(SCREEN_UV,opaque)*2.-1.;
 #else
 vec3 ndc=vec3(SCREEN_UV*2.-1.,opaque);
 #endif
 vec4 point=INV_PROJECTION_MATRIX*vec4(ndc,1.);
 vec3 ray=normalize(axes*mat3(INV_VIEW_MATRIX)*point.xyz);
 vec3 veilKey=axes*veilsun;
 float onset=veilPulse.x,age=veilPulse.y;
 float loose=smoothstep(.19,.95,age);
 float drift=9.*loose+1.45*age;
 vec3 start=eyeLocal-vec3(0.,0.,drift+4.4);
 vec3 box=vec3(11.22,9.8,9.66)+vec3(1.92,1.26,.41)*loose;
 vec3 inv=1./mix(vec3(.00001),ray,step(vec3(.00001),abs(ray)));
 vec3 mid=-start*inv,spread=abs(inv)*box;
 vec3 low=mid-spread,high=mid+spread;
 float nearT=max(0.,max(low.x,max(low.y,low.z)));
 float farT=min(high.x,min(high.y,high.z));
 if(farT<=nearT)discard;
 farT=min(farT,length(point.xyz)/max(.000001,point.w)*inverse_size);
 if(farT<=nearT)discard;
 float samples=veilPulse.w;
 float stepSize=(farT-nearT)/samples;
 float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
 vec3 p=eyeLocal+ray*(nearT+stepSize*(.21+.58*jitter));
 p.z-=drift;
 vec3 stride=ray*stepSize;
 vec3 scattered=vec3(0.);
 float transmission=1.;
 float radius=6.52+2.21*onset+2.71*loose;
 float glare=pow(max(0.,dot(ray,veilKey)),6.);
 float wet=veilPulse.z;
 for(int i=0;i<26;i++){
   if(i>0)p+=stride;
   if(float(i)>=samples||transmission<.072)break;
   vec2 xy=p.xy*vec2(.94,1.09);
   float r=length(xy);
   // A tight shoulder at the nose opens up into a much wider cone.
   float axis=p.z+3.61-.69*r-.019*r*r;
   if(r<.89||r>radius+1.94||axis< -1.92||axis>8.2)continue;
   vec2 radial=xy/r;
   float span=r/radius;
   vec3 windAt=vec3(xy*.079,(axis-.26*r-6.3*age)*.093);
   vec3 roll=textureLod(wind,windAt,0.).rgb-.48;
   vec3 fiber=vec3(radial*(1.52+.038*r),r*.041+axis*.042-age*1.64);
   vec3 grain=textureLod(wind,fiber+roll.gbr*.09,0.).rgb-.46;
   float curl=roll.r+.78*roll.g+.59*grain.r;
   float rim=radius+1.67*curl+.87*grain.g;
   float inner=1.51+3.35*loose;
   float body=smoothstep(inner,inner+2.66,r)*(1.-smoothstep(rim-2.47,rim+.25,r));
   float y=axis+(curl*.75+.21*grain.b)*(.16+.68*span+loose);
   float width=1.61+span*1.73+wet*.65+1.46*curl;
   // Filter the narrow front across one step projected onto the cone.
   // Otherwise nine samples across the low preset draw concentric bands.
   float slice=abs(stride.z-(.69+.038*r)*dot(radial,stride.xy*vec2(.94,1.09)));
   float filterWidth=inversesqrt(1.+.94*slice*slice);
   float core=smoothstep(-.48-.29*slice,.44+.29*slice,y)*(1.-smoothstep(.46,width+.07*slice,y));
   float fray=smoothstep(.09,.56,grain.g+.51*roll.r+.21)*smoothstep(.4,1.3,y)*(1.-smoothstep(1.5,6.4,y));
   float front=exp(-3.1*y*y*filterWidth*filterWidth)*filterWidth;
   float clumps=clamp(.64+.83*curl+1.19*grain.r+.91*grain.b,.035,1.48);
   float opening=dot(radial,vec2(.12,.99));
   float silk=.5+.5*grain.g+roll.b*.8;
   float strands=.44*fray*smoothstep(.37,.64,silk);
   float cloud=(front*.86+core*clumps+.38*fray+strands)*body;
   // The smooth leading rim catches a narrow highlight. The wetter
   // scalloped region behind it sits in its own soft blue-grey shadow.
   float hollow=smoothstep(-.12-.42*slice,.98,y)*(1.-smoothstep(1.14,2.75+.39*slice,y));
   float key=dot(veilKey,normalize(vec3(radial,-.82)));
   float shade=clamp(.32+.28*key+.56*front+.39*curl+.54*grain.g+.16*opening-.19*hollow,.06,1.38);
   vec3 lit=veilLit*(vec3(.078,.135,.21)+shade+(.076+.52*front)*glare);
   lit*=mix(.61,1.,smoothstep(.04,.9,max(veilLit.r,veilLit.g)));
   float alpha=1.-exp(-stepSize*onset*(.24+.089*wet)*cloud);
   scattered+=transmission*alpha*lit;
   transmission*=1.-alpha;
 }
 float coverage=1.-transmission;
 if(coverage<.001)discard;
 ALBEDO=scattered*vec3(1.48,1.69,2.15)/max(.001,coverage);
 ALPHA=coverage;
}
