// Clip both endpoints in view space. A ribbon remains finite even when
// only the muzzle end is behind the cockpit camera.
varying vec2 q;
varying float fade;
varying float power;
varying float progress;

void vertex(){
	vec3 d = INSTANCE_CUSTOM.xyz;
	vec3 a=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz-.5*d,1.)).xyz;
	vec3 b=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+.5*d,1.)).xyz;
	fade=step(min(a.z,b.z),-.43);
	if(a.z>-.4 && b.z<-.4)a=mix(a,b,(-.4-a.z)/(b.z-a.z));
	if(b.z>-.4 && a.z<-.4)b=mix(b,a,(-.4-b.z)/(a.z-b.z));
	vec2 front=b.xy*abs(a.z)-a.xy*abs(b.z);
	vec2 axis=vec2(-front.y,front.x)/max(.00001,length(front));
	q=VERTEX.xy;
	progress=q.x*.5+.5;
	vec3 v=mix(a,b,progress);
	float width=mix(MODEL_MATRIX[0].x,MODEL_MATRIX[1].y,progress);
	float pixel=max(.000001,-2.*v.z/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])));
	float r=min(max(width,pixel*1.17),pixel*VIEWPORT_SIZE.y*.19);
	v.xy+=q.y*axis*r;
	POSITION=PROJECTION_MATRIX*vec4(v,1.);
	fade*=clamp(width/pixel*2.41,.35,1.)*exp(min(.0,v.z*.000076));
	power=MODEL_MATRIX[2].z;
}
