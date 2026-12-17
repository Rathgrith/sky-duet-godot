shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// A small sea patch in the same local coordinates as the ships.
uniform sampler2D spray : repeat_enable, filter_linear_mipmap;
uniform vec3 key;
uniform float moment;
uniform float harbor;
uniform float night;
varying vec3 at;
void vertex(){
	at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 uv=(at.xz+vec2(moment*.61,moment*.94))*.0061;
	vec2 a=texture(spray,uv*vec2(.52,1.3)).xy-.5;
	vec2 b=texture(spray,uv*vec2(1.48,4.73)+a*.013-vec2(0.,moment*.018)).zw-.5;
	vec3 norm=normalize(vec3(.12*a.x+.053*b.x,1.,.18*a.y+.091*b.y));
	vec3 eye=normalize(CAMERA_POSITION_WORLD-at);
	float incidence=1.-clamp(dot(eye,norm),0.,1.);
	float fresnel=incidence*incidence;
	float shine=clamp(dot(key,reflect(-eye,norm)),0.,1.);
	float foam=pow(shine,120.)+.05*pow(shine,12.);
	vec3 ocean=mix(vec3(.008,.061,.087),vec3(.018,.035,.069),harbor);
	vec3 sky=mix(vec3(.29,.46,.62),vec3(.33,.24,.39),harbor);
	vec3 col=mix(ocean,sky,fresnel*.76)+foam*vec3(.85,.77,.69);
	float crest=smoothstep(.14,.54,a.y*.91+b.x*.62);
	col+=vec3(.056,.10,.14)*crest*(.32+fresnel);
	col*=mix(vec3(1.),vec3(.144,.124,.245),night);
	float edge=max(abs(at.x)-12.,abs(at.z)-134.);
	ALBEDO=col*(.52+.48*smoothstep(5.,37.,edge));
}
