// The outer light on a familiar or on a silk mote is a second, additive
// sprite in the original renderer. Keep its centre behind the gem's depth.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_add;
uniform bool motes=false;
uniform bool witch=false;
uniform bool broom=false;
// x rotation, y cast, z opening flash, w speed
uniform vec4 pulse;
varying vec2 q;
varying vec4 tint;
varying float card;
varying float distance_to_eye;

void vertex(){
	vec4 point=MODELVIEW_MATRIX[3];
	distance_to_eye=-point.z;
	card=INSTANCE_CUSTOM.y;
	tint=COLOR;
	q=VERTEX.xy*2.;
	float radius=length(MODEL_MATRIX[0].xyz);
	float ratio=1.;
	float angle=0.;
	if(motes){
		// Share the strip's existing point transforms and opacity.
		radius*=(card>.5?2.26:4.)/2.48;
		ratio=card>.5?1.:1.21;
		angle=INSTANCE_CUSTOM.z;
	}else if(broom){
		ratio=1.1;
		angle=pulse.x;
	}
	radius=min(radius,.58*max(.0,distance_to_eye)/abs(PROJECTION_MATRIX[1][1]));
	point.xy+=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*(q*radius*vec2(1.,ratio));
	POSITION=PROJECTION_MATRIX*point;
}

float soft(vec2 p){
	float rr=dot(p,p);
	return max(0.,exp(-rr*5.8)-.003)+exp(-rr*29.)*.78;
}
vec3 spark(vec2 p,vec3 pigment,float strength){
	float rr=dot(p,p);
	float stars=exp(-abs(p.x*p.y)*152.)*pow(max(0.,1.-sqrt(rr)),1.87);
	return (pigment*1.89+3.*exp(-rr*28.))*min(1.,strength*(stars+exp(-rr*13.)));
}

void fragment(){
	if(distance_to_eye<.32)discard;
	vec3 gold=vec3(1.,.514918,.072272);
	vec3 light;
	if(motes){
		vec3 c=pow(max(vec3(.0),tint.rgb),vec3(2.2));
		light=card>.5?c*1.86*soft(q)*tint.a*.34:spark(q,c,.63*tint.a);
	}else if(broom){
		light=spark(q,gold,.19+.34*pulse.w);
	}else{
		vec3 pigment=witch?gold:vec3(1.,.00605,.04519);
		light=pigment*1.86*soft(q)*(.159+.15*pulse.y);
		if(witch){
			vec2 uv=mat2(vec2(cos(pulse.x),-sin(pulse.x)),vec2(sin(pulse.x),cos(pulse.x)))*q;
			light+=spark(uv*vec2(1.,1./1.2)*(.43/.317),vec3(1.,.847,.386),.19);
		}
		if(pulse.z>.51)light+=spark(q*(.43/.235),vec3(1.,.913,.644),.35*pulse.z);
	}
	ALBEDO=light;
	ALPHA=1.;
}
