shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, fog_disabled;
uniform float remaining;
uniform float clock;
uniform float quiet;
varying vec3 dome;
varying vec3 eye;
varying vec3 normal_world;
varying float camera_range;

void vertex(){
	dome=VERTEX;
	eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world=normalize(MODEL_MATRIX[0].xyz*NORMAL.x/(32.*32.)+
		MODEL_MATRIX[1].xyz*NORMAL.y/(51.*51.)+
		MODEL_MATRIX[2].xyz*NORMAL.z/(117.*117.));
	camera_range=length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
}

void fragment(){
	// A travelling ribbon traces the hull on repair. The long-lived ward
	// stays on its rim so cabin numbers and damage remain legible.
	float altitude=dome.y*51.+11.;
	if(altitude<0.)discard;
	float elapsed=max(.0,13.-remaining);
	float facet=abs(dot(normalize(normal_world),normalize(eye)));
	float edge=pow(max(.0,1.-facet),2.9);
	float rim=smoothstep(.61,.97,edge);
	float envelope=smoothstep(.0,.93,remaining)*smoothstep(.0,.18,elapsed);
	float entrance=1.-smoothstep(.14,2.,elapsed);
	float front=clamp(elapsed*.72,.0,1.)*2.5-1.22;
	float moving=exp(-12.8*abs(dome.z-front))*entrance*(1.-quiet);
	float aura=pow(1.-smoothstep(.0,8.,abs(altitude-4.)),2.);
	float distance_fade=1.-smoothstep(6300.,12300.,camera_range);
	float pulse=.70+.25*cos(clock*3.7+dome.z*3.9);
	// Thin intersecting strips on the outer skin. Fade the pattern rather
	// than letting its subpixel lines crawl during a long-distance flyby.
	vec2 lane=vec2(dome.z*9.,(dome.y+.21)*3.85);
	vec2 q=fract(vec2(lane.x+lane.y,lane.x-lane.y))-.5;
	float band=1.-smoothstep(.0,.08,min(abs(q.x),abs(q.y)));
	float detail=1.-smoothstep(610.,1600.,camera_range);
	float glass=.008+.017*entrance+.027*detail*band;
	float strength=glass+.26*edge+.27*rim+.096*aura;
	strength+=moving*(.18+.35*band);
	strength*=envelope*distance_fade*(.51+.49*pulse+.61*entrance);
	vec3 light=mix(vec3(.023,.41,1.51),vec3(.16,1.63,1.08),clamp(dome.y+.37+moving,.0,1.));
	if(OUTPUT_IS_SRGB){
		light=sqrt(light);
		strength=pow(max(strength,.0),.74);
	}
	ALBEDO=light;
	ALPHA=strength;
}
