// Quads are transformed in view space after computing the physical depth
// of their centre. The min-pixel radius keeps distant embers visible.
uniform float moment;
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying vec2 q;
varying float depth;
varying float style;
varying float seed;
varying float energy;
varying float radius;

void vertex(){
	vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz,1.);
	depth = -center.z;
	float pixel = 2.*max(depth,.0)/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
	float full = max(.0001,MODEL_MATRIX[0].x);
	radius = clamp(full, INSTANCE_CUSTOM.y*pixel, VIEWPORT_SIZE.y*.29*pixel);
	float aspect = MODEL_MATRIX[1].y/full;
	float angle = INSTANCE_CUSTOM.z;
	vec2 axis = vec2(cos(angle),sin(angle));
	q=VERTEX.xy;
	center.xy += mat2(axis,vec2(-axis.y,axis.x))*(q*vec2(1.,aspect))*radius;
	POSITION = PROJECTION_MATRIX*center;
	style = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.w;
	energy = MODEL_MATRIX[2].z;
}

// Depth-test first, then soften the contact with a wing, a hull or a hill.
// Godot 4.5 uses reversed depth, which ranges from 0 to 1 on Mobile.
// GLES declares built-in samplers after shader functions. Sample in fragment.
float contact(vec2 uv, mat4 inv, float z) {
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.-1.;
	#endif
	vec4 point=inv*vec4(uv*2.-1.,z,1.);
	float behind=-point.z/max(.0000001,point.w);
	return smoothstep(.0,max(.12,.29*radius),behind-depth);
}

// Local fBm matches the original particle shader's moving noise field.
float hash21(vec2 p){
	vec3 a=fract(p.xyx*vec3(.1077,.1131,.0973));
	a+=dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z);
}
float wave(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f*=f*(3.-2.*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
float fnoise(vec2 p){return wave(p)*.62+wave(p*2.29)*.25+wave(p*5.37)*.13;}
