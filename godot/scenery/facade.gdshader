shader_type spatial;
render_mode unshaded;
varying vec3 p;
varying vec3 outward;
uniform float dusk = 0.;

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	outward = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 n = normalize(outward);
	vec3 rd = normalize(p-CAMERA_POSITION_WORLD);
	vec3 sun = normalize(vec3(.381,.247,-.892));
	float key = max(0.,dot(sun,n));
	vec2 uv = vec2(p.x*n.z-p.z*n.x,p.y);
	float range = distance(CAMERA_POSITION_WORLD,p);
	float near = 1.-smoothstep(190.,1380.,range);
	float corrugation = sin(uv.x*10.)*.042;
	float panels = .09*smoothstep(.89,1.,sin(uv.x*1.56));
	float joints = .11*smoothstep(.935,.98,sin(p.y*2.3));
	float glazing = smoothstep(.08,.19,COLOR.b-COLOR.r)*step(.32,COLOR.b);
	vec3 finish = COLOR.rgb*COLOR.rgb;
	// Corrugated cladding, sill lines and reflected light in the glazing.
	if (n.y<.35) {
		finish *= 1.+near*(corrugation-panels-joints);
		finish *= .70+.27*smoothstep(.0,1.,UV.y);
	} else {
		finish *= .91+.09*sin(p.x*.44)*sin(p.z*.81);
	}
	vec3 bounce = mix(vec3(.405,.51,.63),vec3(.413,.301,.454),dusk);
	vec3 daylight = mix(vec3(1.11,.965,.81),vec3(1.55,.72,.46),dusk);
	vec3 color = finish*(bounce*(.76+.22*n.y)+daylight*(.12+key)*.77);
	vec3 reflect_dir = reflect(rd,n);
	float lobe = pow(max(.0,dot(reflect_dir,sun)),45.);
	vec3 glass = mix(vec3(.019,.038,.061),vec3(.18,.29,.38),smoothstep(-.07,.21,reflect_dir.y));
	glass += daylight*lobe*.77;
	glass *= 1.-.37*near*smoothstep(.89,1.,sin(uv.x*2.14));
	ALBEDO = mix(color,glass,glazing);
}
