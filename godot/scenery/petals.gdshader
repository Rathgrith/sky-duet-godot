// Batched drifting blossoms. Motion uses simulation time, so pausing or
// composing a photograph freezes every petal exactly where it was.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float clock;
uniform float night;
uniform float autumn;
varying float glimmer;
varying float fade;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	float seed=INSTANCE_CUSTOM.x;
	float phase=seed*61.+clock*(.58+INSTANCE_CUSTOM.y*.82);
	float travel=fract(INSTANCE_CUSTOM.w+clock*(.018+.027*seed));
	p+=vec3(sin(phase)*13.+cos(phase*.73)*21.,137.-travel*284.,cos(phase*.61)*18.);
	glimmer=.31+.65*abs(sin(phase*2.11));
	float range=distance(CAMERA_POSITION_WORLD,p);
	fade=smoothstep(.0,.07,travel)*(1.-smoothstep(.91,1.,travel))*(1.-smoothstep(870.,2250.,range));
	float size=clamp(.0028*range,.12,2.31)*(.5+INSTANCE_CUSTOM.z);
	vec2 q=VERTEX.xy*vec2(1.29,glimmer)*size;
	vec2 roll=vec2(cos(phase),sin(phase));
	q=vec2(dot(roll,q),dot(vec2(-roll.y,roll.x),q));
	POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(p,1.)+vec4(q,0.,0.));
}
void fragment(){
	vec2 q=2.*UV-1.;
	float lobes=.79+.14*cos(5.*atan(q.y,q.x));
	float r=length(q);
	float silhouette=1.-smoothstep(lobes-.19,lobes,r);
	ALBEDO=mix(vec3(1.72,.738,1.13),vec3(1.18,.242,.047),autumn)*(.52+glimmer)*(1.-night*.37);
	ALPHA=fade*silhouette;
}
