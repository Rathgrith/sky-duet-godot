shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float phase = 0.;
varying vec3 point;
void vertex(){point=VERTEX;}
void fragment(){
	vec3 v=normalize(point)*6.;
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float sum=0.;
	for(int i=0;i<5;i++){
		v+=.91*cos(v.yzx+v.zxy*.32+phase*(.83+.5*float(i)));
		sum+=sin(v.x+v.y*.83+v.z)*.22;
		v=v.zxy*1.39;
	}
	vec3 plasma=mix(vec3(.94,.094,.003),vec3(1.92,.83,.11),smoothstep(-.49,.43,sum));
	ALBEDO=plasma+vec3(.82,.82,.62)*rim;
}
