shader_type canvas_item;
render_mode unshaded;
uniform vec2 panel;
uniform vec2 origin;
uniform float radius;
uniform float seconds;
uniform float extended;
uniform bool animate;

vec4 over(vec4 base, vec4 top){
	float a=base.a*(1.-top.a);
	return vec4((base.rgb*a+top.rgb*top.a)/max(.0001,a+top.a),a+top.a);
}
void fragment(){
	vec2 p=UV*panel-origin;
	float r=length(p)/radius;
	vec4 board=mix(vec4(0.,.098,.078,.722),vec4(0.,.086,.059,.89),UV.x);
	board.a*=extended;
	if (r<=1.) {
		vec4 dial=mix(vec4(.024,.18,.153,.675),vec4(.016,.133,.11,.714),min(1.,r/.74));
		dial=mix(dial,vec4(0.,.102,.094,.8),max(0.,(r-.74)/.26));
		board=over(board,dial);
		if(abs(p.x)<-p.y*.6265) board=over(board,vec4(.42,1.,.635,.024-.184*p.y/radius));
		if(animate){
			float a=mod(seconds*1.92-atan(p.y,p.x+.00001),6.2831853);
			board=over(board,vec4(.55,1.,.694,.204*max(0.,1.-a/1.00531)));
		}
	}
	COLOR=board;
}
