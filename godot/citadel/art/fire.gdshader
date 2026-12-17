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
uniform vec3 sun;
uniform vec4 weather;
uniform float moonlight;
varying vec3 sight;
varying vec3 toCenter;
uniform vec3 timing;
varying float depth_to_box;
varying vec2 heading;
void vertex(){
	float radius=length(MODEL_MATRIX[0].xyz);
	toCenter=(MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD)/radius;
	sight=toCenter+mat3(MODEL_MATRIX)*VERTEX/radius;
	depth_to_box=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
	heading=vec2(cos(timing.y*13.17),sin(timing.y*13.17));
}

// Lumps of hot gas break away at different speeds. Flatten the underside
// as the head lifts, leaving gaps between the two cooler lateral folds.
float head(vec3 q,float rise){
  q.xz=mat2(heading,vec2(-heading.y,heading.x))*q.xz;
  q.y-=rise*.17;
  float core=.644-length(q*vec3(1.,1.+.39*rise,1.09));
  vec3 top=q-vec3(.08+.13*rise,.23+.12*rise,-.072);
  float cap=.493-length(top*vec3(.92,1.,1.08));
  float left=.394-length(q-vec3(-.401,.19,-.123));
  float right=.371-length(q-vec3(.225,-.037,.389));
  return max(max(cap,core),max(left,right));
}
float noiseAt(vec4 s){return dot(s-.5,vec4(.404,.30,.236,.16));}
void fragment(){
  vec3 ray=normalize(sight);
  float z=dot(ray,toCenter);
  vec3 tangent=ray*z-toCenter;
  float h2=1.-dot(tangent,tangent);
  if(h2<=0.)discard;
  float h=sqrt(h2);
  float stepLen=2.*h/timing.z;
  float age=timing.x,seed=timing.y;
  float rise=smoothstep(.03,.96,age);
  float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5;
  jitter*=mix(1.,.56,smoothstep(18.,31.,timing.z));
  float t=-h+(.5+.49*jitter)*stepLen;
  float fuel=1.-smoothstep(.16,.882,age);
  float density=1.-smoothstep(.69,1.,age);
  float back=pow(max(0.,dot(ray,sun)),4.);
  vec3 sky=mix(vec3(.45,.54,.71),vec3(.062,.108,.26),moonlight);
  vec3 beam=mix(vec3(1.,.81,.59)+weather.y*vec3(.21,-.38,-.19)+weather.w*vec3(.27,-.13,-.28),
     vec3(.24,.42,.94),moonlight)*(1.-.55*weather.z);
  vec3 sum=vec3(0.);
  float trans=1.,front=0.;
  vec3 advect=vec3(seed,.68-age*.21,.37+seed*.13);
  float scale=.29+.144*age;
  vec3 lightStep=sun*.193;
  for(int j=0;j<32;j++) {
    if(j>0)t+=stepLen;
    if(float(j)>=timing.z||trans<.012)break;
    vec3 p=tangent+ray*t;
    float r2=dot(p,p);
    // A rolling cap rises through its centre and curls down the sides.
    // The finer scales ride the coarse flow instead of boiling in place.
    float radial=dot(p.xz,p.xz);
    vec3 q=p;
    q.y+=age*(radial-.186)*.91;
    q.xz*=1.-age*(.84*p.y-.117);
    q.xz+=.16*rise*heading*(.22-p.y);
    vec3 u=q*scale+advect;
    vec4 base=textureLod(gases,u,0.);
    vec3 warp=.32*(base.arg-.5);
    vec4 cell=textureLod(gases,u*2.72+warp+vec3(.06,-age*.24,0.),0.);
    float bulk=head(p+warp*.54,rise);
    float coarse=noiseAt(base);
    float body=bulk+.85*coarse+.33*noiseAt(cell)-.031;
    if(body<-.155)continue;
    vec4 curl=textureLod(gases,u*7.6+.38*(cell.agb-.5)+vec3(age*.18,-age*.55,.03),0.);
    float detail=dot(curl.arb-.5,vec3(.52,.41,.23));
    float matter=smoothstep(-.092,.158,body+.154*detail)*(1.-smoothstep(.63,.994,r2));
    if(matter<.009)continue;
    float turbulence=detail+.71*(cell.a-.5)-.43*(cell.g-.47);
    float heat=.225+.85*bulk+.77*turbulence+.57*(base.b-.5)+.38*coarse;
    float temp=heat*(.098+.902*fuel)+.219*(1.-age)+.508*exp(-age*13.);
    float burn=smoothstep(.294,.533,temp);
    // One short sunward probe distinguishes exposed folds from the
    // shadow under the cap. Distant events use the local gradient only.
    float exposed=dot(p,sun)*.29;
    if(timing.z>12.&&burn<.99){
      vec4 probe=textureLod(gases,u+lightStep*scale,0.);
      exposed+=.8*(coarse-noiseAt(probe));
    }
    float silver=smoothstep(-.12,.32,exposed-.37*body);
    float pocket=exp(-3.42*max(0.,body));
    vec3 soot=vec3(.013,.012,.021)+sky*max(0.,.05+.081*p.y+.073*detail);
    soot+=beam*silver*(.11+.28*back)*(.29+.71*pocket);
    // Pockets within the dark folds keep catching firelight when the
    // surface has already tipped from yellow to red.
    soot+=vec3(.132,.017,.005)*fuel*max(0.,.48+body+turbulence)*(.86-.52*silver);
    vec3 fire=mix(vec3(.85,.026,.002),vec3(4.38,.67,.047),smoothstep(.42,.914,temp));
    fire+=vec3(4.38,3.85,1.79)*smoothstep(.827,1.22,temp);
    float a=1.-exp(-matter*stepLen*(15.5-7.8*burn)*density);
    float contribution=trans*a;
    front+=(z+t)*min(contribution,max(0.,trans-.925));
    sum+=mix(soot,fire,burn)*contribution;
    trans-=contribution;
  }
  float alpha=1.-trans;
  if(alpha<.005)discard;
  // Test the first visible layer against wings, rubble and hills, not
  // the front of the empty bounding sphere. No writes to the depth map.
  float distanceToSmoke=front/min(.075,alpha);
  float depth=max(.01,depth_to_box*distanceToSmoke/length(sight));
  DEPTH=device_depth(depth,PROJECTION_MATRIX);
  ALBEDO=sum/alpha;
  ALPHA=alpha*smoothstep(1.15,2.36,length(toCenter));
}
