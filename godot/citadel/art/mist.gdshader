shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;
uniform sampler3D gases : filter_linear, repeat_enable;

float device_depth(float depth, mat4 projection){
	vec4 p=projection*vec4(0.,0.,-depth,1.);
	float d=p.z/p.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d=d*.5+.5;
#endif
	return clamp(d,0.,1.);
}
uniform vec4 front; // radius, width, time, optical density
varying vec3 eye;
uniform float heat;
uniform float night;
uniform int samples;
varying vec3 ray;
varying float depth_to_box;

void vertex(){
	vec3 extent=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	eye=(inverse(mat3(MODELVIEW_MATRIX))*(-MODELVIEW_MATRIX[3].xyz))*extent;
	ray=VERTEX*extent-eye;
	depth_to_box=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
}
float measure(vec4 a){return dot(a-.5,vec4(.42,.34,.27,.21));}
void fragment(){
 vec3 d=normalize(ray);
 float R=front.x,w=front.y,t=front.z;
 float slope=max(dot(d.xz,d.xz),.00001);
 float mid=-dot(eye.xz,d.xz)/slope;
 vec2 nearest=eye.xz+d.xz*mid;
 float h2=dot(nearest,nearest);
 float outer=R+w,inner=max(0.,R-1.38*w);
 if(h2>=outer*outer)discard;
 float span=sqrt((outer*outer-h2)/slope);
 float gap=sqrt(max(0.,inner*inner-h2)/slope);
 float invY=1./(abs(d.y)>.00001?d.y:.00001);
 float y0=-(eye.y+.79*w)*invY,y1=(.78*w-eye.y)*invY;
 float low=max(0.,min(y0,y1)),high=max(y0,y1);
 float alpha=0.,entry=0.;
 vec3 rgb=vec3(0.);
 float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5;
 for(int part=0;part<2;part++){
   float start=max(low,mid+(part==0?-span:gap));
   float end=min(high,mid+(part==0?-gap:span));
   if(start>=end)continue;
   float stepSize=(end-start)/float(samples);
   float z=start+(.5+jitter*.42)*stepSize;
   for(int j=0;j<19;j++) {
     if(j>0)z+=stepSize;
     if(j>=samples||alpha>.96)break;
     vec3 p=eye+z*d;
     float r=length(p.xz);
     vec2 radial=p.xz/max(1.,r);
     vec2 x=vec2(r-R,p.y)/w;
     // Pull the inner lip up into a turbulent roll. Carry the angular
     // detail with the flow as the front broadens and becomes porous.
     x.y+=.084*sin(11.*radial.x+3.*radial.y)+.068*cos(17.*radial.y-1.6*t);
     float turn=t*.92;
     vec2 curl=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*(x+vec2(.33,0.));
     vec3 q=vec3(radial*(1.28+curl.x*.26),curl.y*.24+.32);
     vec4 a=textureLod(gases,q,0.);
     vec4 b=textureLod(gases,q*2.78+.27*(a.arg-.5)+.03*t,0.);
     float lobes=measure(a),fog=lobes+.55*measure(b);
     float wake=x.x+.32;
     float cap=length(vec2(wake,x.y*1.69));
     float rim=abs(x.x-.225+.039*fog)+abs(x.y+.05)*.96;
     float roll=.41-cap+fog*.88;
     float matter=smoothstep(-.185,.24,roll)*(1.-smoothstep(.44,.97,cap));
     // The narrow leading edge catches the sky before the firelight
     // reaches the underside. Leave holes between the remaining curls.
     float edge=(1.-smoothstep(.0,.138,rim))*(.74+.64*lobes);
     float density=(1.58*matter+.95*edge)*smoothstep(37.,133.,z);
     if(density<.001)continue;
     float incident=smoothstep(-.51,.47,x.y*2.+fog*.61-.13*wake);
     vec3 shade=mix(vec3(.028,.052,.117),vec3(.51,.66,.88),incident)*mix(1.,.51,night);
     shade*=.92+fog*.73;
     shade+=vec3(.63,1.029,1.67)*edge;
     float hot=heat*(1.-smoothstep(-.63,.33,wake-.49*fog))*(.66+max(0.,-x.y));
     shade+=hot*vec3(1.41,.42,.112);
     float amount=(1.-alpha)*(1.-exp(-front.w*density*stepSize/w));
     entry+=z*min(amount,max(0.,.041-alpha));
     rgb+=amount*shade;
     alpha+=amount;
   }
 }
 if(alpha<.004)discard;
 float depth=max(.01,depth_to_box*entry/(min(.041,alpha)*length(ray)));
 DEPTH=device_depth(depth,PROJECTION_MATRIX);
 ALBEDO=rgb/alpha;
 ALPHA=alpha;
}
