shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
uniform float strength;
uniform bool transport;
uniform vec2 loss;
varying float gain;
void vertex(){
	vec4 p=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 tangent=mat3(MODELVIEW_MATRIX)*NORMAL;
	vec2 across=vec2(-tangent.y,tangent.x);
	gain=1.-mix(loss.x,loss.y,UV2.y);
	float width=UV2.x*(1.+step(.48,UV2.x)*.54*smoothstep(280.,1300.,-p.z));
	if(transport){
		// A thin trail projects to subpixel width outside the formation.
		float pixel=max(.000001,-2.*p.z/(VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])));
		width=min(max(UV2.x,pixel*.94),pixel*VIEWPORT_SIZE.y*.19);
		gain*=clamp(UV2.x/pixel*2.41,.35,1.);
		across=vec2(-1.,1.)*(tangent.yx*abs(p.z)+p.yx*tangent.z);
	}
	p.xy+=across/max(.01,length(across))*UV.x*width;
	POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
	float fade=(1.-UV.y)*(1.-UV.y);
	float edge=1.-abs(UV.x);
	ALBEDO=tint*1.8;
	ALPHA=fade*edge*strength*gain;
	if(transport){
		float band=abs(UV.x);
		float shape=.73*(1.-smoothstep(0.,.93,band))+.27*(1.-smoothstep(0.,.34,band));
		ALBEDO=tint*1.82;
		ALPHA=pow(max(0.,1.-UV.y),1.43)*shape*strength*gain;
	}
}
