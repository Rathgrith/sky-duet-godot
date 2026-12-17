shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;
uniform sampler3D field : filter_linear, repeat_enable;
uniform mat3 frame;
uniform vec2 lens;
uniform vec3 eye;
uniform float distance_to_view;
uniform vec3 key;
uniform float wide;
uniform float floorY;

void vertex(){
 POSITION=vec4(VERTEX.xy,0.000001,1.);
}
float grid(vec2 q){
 vec2 f=abs(fract(q-.5)-.5)/max(fwidth(q),vec2(.0001));
 return 1.-smoothstep(.06,1.12,min(f.x,f.y));
}
void fragment(){
 vec2 uv=2.*vec2(SCREEN_UV.x,1.-SCREEN_UV.y)-1.;
 vec3 d=normalize(frame*vec3(lens*uv,-1.));
 float y=d.y,down=max(.035,-y);
 float rim=pow(1.-min(abs(y),1.),6.);
 float l=max(0.,dot(d,key));
 vec3 sky=mix(vec3(.075,.202,.37),vec3(.48,.72,.85),exp(-max(y,0.)*6.));
 sky+=vec3(.42,.14,.07)*rim+vec3(.82,.34,.1)*pow(l,12.)+.64*pow(l,510.);
 vec3 sea=vec3(.035,.12,.22)+vec3(.17,.26,.37)*exp(-down*4.)+vec3(.33,.19,.11)*pow(l,7.);
 vec3 fog=sea;
 // Sample a slanted column of the existing three-dimensional turbulence
 // volume, weighting the illuminated rim and letting nearer banks occlude.
 if(y<0.){
  vec3 start=vec3(eye.x*.000105,.35,eye.z*.000105);
  vec3 march=.0051*d/down;
  float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
  for(int i=0;i<14;i++){
   float layer=float(i)+jitter;
   vec3 p=start+march*(37.-layer);
   vec4 a=textureLod(field,p*1.27,0.);
   vec4 b=textureLod(field,p*5.5+a.agr*.075,0.);
   vec4 curl=textureLod(field,p*17.3+b.agr*.09,0.);
   float dens=a.r*.89+b.r*.33+a.g*.37+b.g*.16+curl.r*.13-.72-layer*.03;
   float lit=smoothstep(-.1,.12,.053-dens)*.21+.065*layer+.15*curl.r;
   float alpha=smoothstep(-.045,.065,dens)*.65;
   vec3 top=mix(vec3(.49,.69,.87),vec3(1.2,.87,.65),.25+.75*pow(l,3.));
   fog=mix(fog,mix(sea*.85,top,lit),alpha);
  }
 }
 vec3 col=mix(sky,fog,1.-exp(-max(0.,-y)*12.));
 if(wide>.5){
  col=col*.34+vec3(.008,.045,.093);
  float pitch=exp2(floor(log2(distance_to_view*.16)));
  vec2 coord=(eye.xz+d.xz*(eye.y-floorY)/down)/pitch;
  float ink=grid(coord)*.52+grid(coord*.25);
  col+=vec3(.12,.33,.43)*ink*smoothstep(.015,.24,-y)*.58;
 }
 col*=1.-.25*smoothstep(.36,1.4,length(uv));
 ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
}
