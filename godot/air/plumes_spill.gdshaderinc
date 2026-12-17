// Two small moving returns on the lower hull and a third from the pod.
// World-space positions and reciprocal squared radii are shared by every
// piece of the player's finish. Unlit gallery aircraft keep a zero feed.
uniform vec4 jet_feed[6];
vec3 jet_lobe(vec4 source,vec3 flux,vec3 eye,vec3 n,vec3 reflected,
              vec3 paint,float rim,float gloss,mat4 cam){
	vec3 l=(cam*vec4(source.xyz,1.)).xyz-eye;
	float d2=dot(l,l);
	l*=inversesqrt(max(d2,.00001));
	float incidence=smoothstep(-.62,.72,dot(n,l));
	float glint=1./(1.+gloss*(1.-min(dot(l,reflected),1.)));
	float radiance=1./(1.+source.w*d2);
	return flux*radiance*incidence*(paint+.176*rim+.265*glint*glint);
}

vec3 jet_spill(vec3 surface,vec3 eye,vec3 normal,vec3 view_dir,vec3 paint,float rough,mat4 cam){
	vec3 spill=vec3(0.);
	float end=jet_feed[2].w;
	vec3 reflected=reflect(-view_dir,normal);
	if(jet_feed[4].w>0. && abs(surface.z-1.6)<6. && abs(surface.x)<5.){
		vec3 ray=(cam*vec4(jet_feed[4].xyz,1.)).xyz-eye;
		float d2=dot(ray,ray);
		ray*=inversesqrt(max(.005,d2));
		float fall=1.-smoothstep(1.8,24.,d2);
		float diffuse_pod=smoothstep(0.,.79,dot(ray,normal));
		float arch=dot(ray,reflected)-.91;
		float crest=1./(1.+254.*arch*arch);
		vec3 pod=vec3(.043+.161*crest*crest)+.32*paint;
		spill+=jet_feed[5].rgb*jet_feed[4].w*fall*fall*diffuse_pod*pod;
	}
	if(end>.5 && surface.z>end-5.){
		float rear=smoothstep(end-5.,end-.61,surface.z);
		float facing=1.-clamp(dot(normal,view_dir),0.,1.);
		float edge=facing*facing;
		float spread=mix(32.,5.,clamp(rough,0.,1.));
		vec3 enamel=vec3(.032)+.195*paint;
		spill+=rear*(jet_lobe(jet_feed[0],jet_feed[2].rgb,eye,normal,reflected,enamel,edge,spread,cam)
			+jet_lobe(jet_feed[1],jet_feed[3].rgb,eye,normal,reflected,enamel,edge,spread,cam));
	}
	return spill;
}
