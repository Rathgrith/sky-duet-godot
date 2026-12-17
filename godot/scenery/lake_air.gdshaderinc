// The two channels cover different distances. Only the foreground is
// sampled for contact, so the caldera never follows the pilot into the lake.
uniform sampler2D basin : repeat_enable, filter_linear;
uniform sampler3D lake_noise : repeat_enable, filter_linear;
float lake_sat(float x){return clamp(x,0.,1.);}
vec2 lakeUV(vec2 p){return p/24000.+.5;}
float lakeHeight(vec2 p){return (texture(basin,lakeUV(p)).r*255.-58.)*3.125;}
float highland(vec2 p){return texture(basin,p/44000.+.5).g*7650.;}
vec3 normalAt(vec2 p,bool farField){
  vec2 o=vec2(farField?31.:16.,0.);
  vec2 slope=farField?vec2(highland(p-o)-highland(p+o),highland(p-o.yx)-highland(p+o.yx)):
                        vec2(lakeHeight(p-o)-lakeHeight(p+o),lakeHeight(p-o.yx)-lakeHeight(p+o.yx));
  return normalize(vec3(slope.x,2.*o.x,slope.y));
}
