// 14 m projection of the river, stone stacks and horizon from the pass.
// R stores height, G signed distance to the bank. B and A are the sun's
// interception height and distance along a light column.
uniform sampler2D pass_light : filter_linear, repeat_disable;
vec2 pass_uv(vec2 p){
	return ((p+vec2(0.,1375.))/14.+vec2(476.,364.))/vec2(448.,576.);
}
float pass_weight(vec2 uv){
	return 1.-smoothstep(.428,.499,max(abs(uv.x-.5),abs(uv.y-.5)));
}
float pass_visibility(vec3 p,vec2 field){
	float margin=p.y+1020.-1020.*field.x;
	float radius=8.+104.*field.y;
	return .07+.93*smoothstep(-radius,radius,margin+8.);
}
