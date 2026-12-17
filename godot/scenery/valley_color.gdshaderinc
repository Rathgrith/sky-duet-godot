// The valley textures store linear pigment, even on Compatibility.
// Convert exactly once at the material boundary. Lighting, haze, cliff
// shadows, bloom thresholds and noise samples remain in linear space.
vec3 valley_paint(vec3 rgb){
	if(!OUTPUT_IS_SRGB)return rgb;
	vec3 v=max(rgb,vec3(0.));
	return mix(12.92*v,1.055*pow(v,vec3(1./2.4))-.055,step(vec3(.0031308),v));
}
