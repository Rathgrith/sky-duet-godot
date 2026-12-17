// Observer-relative scattering, matching src/shaders/sky.glsl.
// The moving silhouette never enters the wind-advected history buffer.
uniform vec4 caster;
uniform mat3 silhouette;
uniform float incident=0.;
uniform float reuse=0.;
float capsule(vec3 p,vec3 a,vec3 b,float width){
  vec3 d=b-a;
  return length(p-a-d*clamp(dot(p-a,d)/max(.00001,dot(d,d)),0.,1.))-width;
}
// Optical depth selects the receiving layer. This approximation loses its
// outline very quickly as the finite solar disc broadens the penumbra.
float cloudShadow(vec3 rd,float t){
  vec3 delta=caster.xyz+rd*t;
  float path=-dot(delta,sun);
  float span=caster.w;
  float reach=span>5.?42.:86.;
  if(path<.3*span||path>span*reach)return 0.;
  vec3 p=(delta+sun*path)/span;
  if(dot(p,p)>.74)return 0.;
  float d;
  if(span>5.){
    d=capsule(p,-.43*silhouette[2],.41*silhouette[2],.066);
    d=min(d,capsule(p,-.04*silhouette[2],.33*silhouette[0]+.168*silhouette[2],.066));
    d=min(d,capsule(p,-.04*silhouette[2],-.33*silhouette[0]+.168*silhouette[2],.066));
    d=min(d,capsule(p,.19*silhouette[0]+.34*silhouette[2],-.19*silhouette[0]+.34*silhouette[2],.04));
    d=min(d,capsule(p,.34*silhouette[2],.32*silhouette[2]+.147*silhouette[1],.038));
  }else{
    d=capsule(p,-.32*silhouette[1],.292*silhouette[1],.124);
    d=min(d,capsule(p,.262*silhouette[0],-.262*silhouette[0],.078));
  }
  float blur=.042+path*.0049/span;
  return (1.-smoothstep(-blur,blur,d))*smoothstep(.3,1.9,path/span)
    *(1.-smoothstep(4.,reach,path/span))/(1.+blur*3.4);
}
vec3 backscatter(float mu){
  float angle=sqrt(max(0.,2.+2.*mu));
  vec3 band=vec3(angle)-vec3(.067,.056,.045);
  vec3 primary=exp(-band*band*5300.);
  float wash=exp(-angle*angle*118.);
  return (primary-.63*dot(primary,vec3(.333)))*.38+wash*.047;
}

vec3 sunlit_rings(vec3 light,vec3 ray,float mu,float receiver,vec4 field){
	if(incident<=.001 || field.a<=.38 || receiver>=4500.)return light;
	// The packed field stores the direct integral, including silver
	// edges. Recover an exposure-squared estimate from the quartic lobe.
	float exposed=sqrt(clamp(field.r*.94,0.,1.));
	float power=incident*field.a*exposed*smoothstep(.38,.87,field.a);
	if(receiver<950.)light*=1.-.91*power*cloudShadow(ray,receiver);
	if(mu < -.988){
		float veil=smoothstep(22.,112.,receiver)*(1.-smoothstep(1500.,4500.,receiver));
		light*=vec3(1.)+power*veil*backscatter(mu);
	}
	return light;
}
