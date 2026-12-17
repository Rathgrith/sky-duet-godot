// Both coarse and detailed samples use metres in world space. Coordinates
// of the moving noise volume would cause the corridors to drift with wind.
uniform vec4 lane_axis;
uniform vec4 lane_params;

float shaped_cloud(float raw,vec2 point){
	if(lane_params.x<=0.)return raw;
	vec2 offset=point-lane_axis.xy;
	if(lane_params.w>1.5){
		vec2 q=vec2(dot(offset,lane_axis.zw),dot(offset,lane_axis.wz*vec2(-1.,1.))*lane_params.z)/lane_params.y;
		return raw-.73*lane_params.x*(1.-smoothstep(.20,1.37,dot(q,q)));
	}
	float edge=(lane_params.w>.5?length(offset):abs(dot(offset,lane_axis.zw)))-lane_params.y;
	float clearing=1.-smoothstep(-550.,510.,edge);
	float bank=lane_params.z*smoothstep(-430.,695.,edge)*(1.-smoothstep(1260.,3820.,edge))*smoothstep(.022,.19,raw);
	return raw+lane_params.x*(bank-.85*clearing);
}
