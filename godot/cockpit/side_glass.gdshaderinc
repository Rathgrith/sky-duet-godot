// A very mild change of curvature towards the side rails. Sample only
// the change in world radiance, keeping cloud haze and bloom intact.
// Neither the cockpit nor the mirrors participate in this refraction.
vec3 flankGlass(vec3 sky,vec2 uv,vec3 n,vec3 view,float gleam){
  vec3 normal=n*vec3(1.13,1.,.71)+vec3(0.,.085,0.);
  vec3 bend=transpose(headFrame)*normal;
  vec2 slope=bend.xy+view.xy*bend.z;
  #if CURRENT_RENDERER != RENDERER_COMPATIBILITY
  if(rainState.w>.5){
    vec2 offset=.0034*slope*vec2(1./aspect,-1.);
    vec3 delta=pow(textureLod(world,uv+offset,0.).rgb,vec3(2.2))-pow(textureLod(world,uv,0.).rgb,vec3(2.2));
    sky=max(vec3(0.),sky+.38*clamp(delta,vec3(-.16),vec3(.16)));
  }
  #endif
  // Long, cool grazing highlight on the rolled lower edge. This is in
  // airframe space so it does not follow the horizon through a turn.
  float skirt=smoothstep(.0,.46,-n.y)*abs(n.x);
  float glancing=clamp(2.8*dot(slope,slope),0.,1.);
  float edge=.23+.46*skirt+.31*glancing;
  float light=.12+.51*cabinLight.y+.37*cabinLight.x;
  sky*=1.-vec3(.093,.037,.015)*edge;
  sky+=edge*(vec3(.006,.012,.016)*light+vec3(.024,.03,.035)*gleam*gleam+
             vec3(.014,.026,.04)*cabinLight.w);
  return sky;
}
// Approximate the inner laminate with a stretched bubble, centred below
// and behind the eye. Use the actual virtual eye offset for parallax.
uniform sampler2D sheenImage: filter_linear, repeat_disable;
uniform mat3 sheenRotate;
uniform vec3 sheenOrigin;
uniform float sheenGain;
vec3 lining(vec3 sky,vec3 dir){
  float across=smoothstep(.285,.62,abs(dir.x));
  float weight=across*sheenGain*(1.-smoothstep(.46,.75,abs(dir.y)));
  if(weight<.001)return sky;
  vec3 extent=vec3(.679,.498,.233);
  vec3 localEye=(cabin.yzw+vec3(0.,.58,-.63))*extent;
  vec3 path=dir*extent;
  float a=dot(path,path),b=dot(localEye,path);
  float t=(sqrt(max(0.,b*b+a*(1.-dot(localEye,localEye))))-b)/a;
  vec3 where=cabin.yzw+t*dir;
  vec3 normal=normalize((localEye+t*path)*extent);
  vec3 bounce=reflect(dir,normal);
  // A reflected ray can reach either the sloping dashboard or the two
  // consoles. Only accept intersections on the inside of the carriage.
  // Laminated glass tapers into the seal. The outer edge scatters
  // light over a broader band than the inset bond next to it.
  float z=where.z;
  float height=where.y+.54+.23*max(0.,-z-1.28);
  float edge=1.-smoothstep(.012,.24,abs(height));
  float span=smoothstep(-1.82,-1.17,z)*(1.-smoothstep(3.25,3.85,z));
  float px=max(.001,fwidth(height));
  if(span*edge>.0001){
    float lip=thinLine(height-.048,.0028,px);
    float bond=thinLine(height-.064,.0015,px);
    float fade=span*edge*weight;
    float glint=pow(max(.0,dot(normal,pane.xyz)),6.)*pane.w;
    vec3 edgeLight=vec3(.034,.074,.096)*(.075+cabinLight.y*(1.-moonlight*.92))+
                   vec3(.67,.53,.32)*glint+vec3(.15,.37,.56)*cabinLight.w;
    sky*=1.-fade*(vec3(.22,.12,.075)+vec3(.21,.16,.12)*lip);
    sky+=fade*(.29+.86*bond+.24*lip)*edgeLight;
  }
  float floorHit=(where.y+.946)/max(.012,-bounce.y);
  float dashHit=(where.z+1.994)/max(.012,-bounce.z);
  vec3 hit=where+bounce*min(floorHit,dashHit);
  vec2 at=.5+(sheenRotate*(hit-sheenOrigin)).xy*vec2(1.,-1.)/3.28;
  vec2 bounds=smoothstep(vec2(.01),vec2(.104),min(at,1.-at));
  weight*=bounds.x*bounds.y*smoothstep(-.28,.12,where.z+1.86);
  weight*=1.-smoothstep(-.51,-.25,hit.y);
  weight*=smoothstep(-.56,-.32,where.y);
  weight*=1.-(1.-smoothstep(.52,.97,abs(hit.x)))*smoothstep(-.32,.33,hit.z);
  if(weight>.001){
    // SubViewport textures have no mip chain. Average the two shoulders
    // and centre of the original footprint in linear colour space.
    vec2 shape=vec2(.0018,.0037);
    vec3 image=pow(textureLod(sheenImage,at,0.).rgb,vec3(2.2))*.5;
    image+=.25*(pow(textureLod(sheenImage,at+shape,0.).rgb,vec3(2.2))+
                pow(textureLod(sheenImage,at-shape,0.).rgb,vec3(2.2)));
    vec3 glass=vec3(.64,.88,1.);
    float grazing=1.-clamp(dot(dir,normal),.0,1.);
    float fresnel=.145+.43*grazing*grazing;
    float background=max(sky.r,max(sky.g,sky.b));
    // Low contrast on the sunlit side, enough response to see dimmed
    // instruments in the dark without creating legible duplicate digits.
    vec3 light=min(vec3(.4),.45*image+.44*sqrt(max(vec3(.0),image)))*fresnel;
    light*=.35+1.24*smoothstep(.015,.42,background);
    sky+=weight*(light*glass-sky*fresnel*.25);
  }
  return sky;
}
