shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D beauty : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler3D wind : filter_linear, repeat_enable;
uniform vec4 plumes[2];
uniform vec4 jetSpan[2];
uniform float clock;
uniform float heat;
uniform vec3 motion;
uniform vec4 shock;
uniform float aspect = 1.7777778;

vec3 world_at(vec2 uv){
	return textureLod(beauty,vec2(uv.x,1.-uv.y),0.).rgb;
}
// Advect the two distortion fields down each projected axis. Both
// scales share the existing noise volume. Keep the lip itself sharp.
vec2 shimmer(vec2 uv,vec4 emitter,vec4 width,float seed){
  if(width.x<=0.)return vec2(0.);
  vec2 p=(uv-emitter.xy)*vec2(aspect,1.);
  vec2 ray=emitter.zw*vec2(aspect,1.);
  float len=max(.0001,length(ray));
  vec2 axis=ray/len;
  float along=dot(p,axis);
  float s=along/len;
  if(s<=0.||s>=1.)return vec2(0.);
  vec2 side=vec2(-axis.y,axis.x);
  float radius=mix(width.x,width.y,s);
  float across=dot(p,side);
  if(abs(across)>radius)return vec2(0.);
  float depth=mix(width.z,width.w,s);
  float energy=smoothstep(.72,1.74,along/width.x)*(1.-smoothstep(.57,1.,s));
  energy*=1.-smoothstep(.14,1.,abs(across)/radius);
  vec2 q=vec2(across/radius,s*width.w/depth);
  vec3 base=vec3(q*vec2(.235,.91),seed)+clock*vec3(.0,-.68,.13);
  vec3 slow=textureLod(wind,base,0.).rag-.5;
  vec3 roll=texture(wind,base*vec3(2.1,2.62,1.1)+.16*slow.gbr,0.).arb-.5;
  vec2 drift=slow.xy+.43*roll.xy;
  float amount=min(.010,radius*.27)*energy;
  return (side*drift.x+axis*drift.y*.72)*amount;
}

void fragment(){
	// Web flight vectors use the lower left as the origin.
	vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
	vec2 sampleAt=uv;
	if(heat>0.){
		vec2 offset=shimmer(uv,plumes[0],jetSpan[0],.14)+shimmer(uv,plumes[1],jetSpan[1],.63);
		sampleAt+=offset*heat*vec2(1./aspect,1.);
	}
	if(shock.w>0.){
		vec2 dir=(uv-shock.xy)*vec2(aspect,1.);
		float radial=length(dir);
		float dist=(radial-shock.z)/max(.002,.135*shock.z);
		float wave=dist*exp(-dist*dist*1.78)*2.9;
		sampleAt+=dir/max(.0001,radial)*vec2(1./aspect,1.)*wave*shock.w;
	}
	vec3 color=world_at(sampleAt);
	vec2 v=uv-.5;
	float edge=dot(v,v);
	float loadFactor=motion.y*smoothstep(.061,.39,edge);
	float spin=clamp(motion.z*.31,-1.,1.);
	float blur=motion.x*.59*smoothstep(.052,.4,edge)+loadFactor*.51;
	if(blur>.002){
		vec2 off=blur*v*.0088+loadFactor*spin*vec2(-v.y,v.x)*.0025;
		color+=world_at(uv-off)+world_at(uv-off*2.)+world_at(uv-off*3.);
		color*=.25;
		color.rb=mix(color.rb,vec2(world_at(uv+off*.78).r,world_at(uv-off*3.8).b),.54);
	}
	COLOR=vec4(color,1.);
}
