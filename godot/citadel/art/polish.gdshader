shader_type spatial;
render_mode cull_disabled;
varying vec3 turned;

void vertex(){
	turned=VERTEX;
}

void fragment(){
	vec3 base=COLOR.rgb*COLOR.rgb;
	float radius=length(turned.xy);
	float detail=1.-smoothstep(.002,.016,fwidth(radius));
	float brass=step(.19,base.g)*step(base.b,base.g*.75);
	float grain=cos(radius*563.+.36*sin(turned.z*163.));
	float recess=smoothstep(.19,.54,turned.z);
	ALBEDO=base*(.79+.22*recess+.09*detail*grain);
	METALLIC=.39;
	ROUGHNESS=.47-.14*brass-.045*grain*detail;
	vec3 ray=reflect(-VIEW,NORMAL);
	float sky=smoothstep(.2,.65,ray.y);
	float silk=pow(max(0.,dot(ray,normalize(vec3(-.61,.59,.5)))),18.);
	EMISSION=(.19+.81*recess)*(vec3(.032,.041,.082)*sky+
		mix(vec3(.074,.074,.107),vec3(.83,.53,.22),brass)*silk);
	if(COLOR.a>.01){
		EMISSION=base*COLOR.a*4.;
		ALBEDO=vec3(0.);
	}
}
