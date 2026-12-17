shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Eight positions on the original wing and fin sheet. The slot belongs
// to the pilot and never changes if another member leaves the formation.
uniform sampler2D falcon_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int slot;
varying vec3 point;
void vertex(){ point=VERTEX; }
void fragment(){
	vec3 p=point;
	vec3 n=normalize(cross(dFdx(p),dFdy(p)));
	// Raster Y changes sign across Godot renderers. Orient the facet
	// toward the eye before choosing the left- or right-facing fin code.
	n*=sign(dot(mat3(VIEW_MATRIX*MODEL_MATRIX)*n,VIEW));
	vec2 cell=vec2(float(slot%4)*512.,float(slot/4)*1024.);
	vec2 wing=clamp(vec2(256.,352.)+p.xz*32.,vec2(3.),vec2(509.,701.));
	vec2 fin=clamp((vec2(p.z,-p.y)+vec2(-3.25,4.25))*56.,vec2(3.),vec2(253.));
	fin+=vec2(256.*step(0.,n.x),704.);
	float tail=smoothstep(3.21,3.78,p.z)*smoothstep(.29,.59,p.y)*smoothstep(.22,.57,abs(n.x));
	vec4 coat=mix(texture(falcon_sheet,(cell+wing)/2048.),texture(falcon_sheet,(cell+fin)/2048.),tail);
	vec3 base=texture(skin,UV).rgb*vec3(.88,.919,.954);
	float lum=dot(base,vec3(.25,.62,.13));
	float enamel=clamp(.65+.58*sqrt(lum),.3,1.17);
	float mask=coat.a*mix(smoothstep(.001,.023,lum),1.,tail);
	ALBEDO=mix(base,coat.rgb*enamel,mask);
	ROUGHNESS=.481;
	METALLIC=.165;
}
