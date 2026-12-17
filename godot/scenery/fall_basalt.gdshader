shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform float time;
uniform float moonlight;
varying vec3 p;

void vertex(){
	p=VERTEX;
}

void fragment(){
	vec3 sun = vec3(.381,.247,-.892);
	vec3 normal=normalize(cross(dFdx(p),dFdy(p)));
	normal*=sign(dot(normal,INV_VIEW_MATRIX[3].xyz-(MODEL_MATRIX*vec4(p,1.)).xyz));
	vec2 st=p.xz+vec2(.43,.83)*p.y;
	float n=texture(rock,st/127.).r;
	float sediment=texture(rock,vec2(p.x+p.z,p.y*4.3+n*24.)/174.).r;
	vec3 stone=mix(vec3(.018,.023,.043),vec3(.116,.084,.090),smoothstep(.29,.678,.42*n+.58*sediment));
	vec3 wet=vec3(.051,.077,.113)*smoothstep(.47,.68,n)*smoothstep(.03,.72,normal.y);
	vec3 col=stone*(vec3(.42,.5,.68)+vec3(1.68,.95,.53)*max(.0,dot(normal,sun)))+wet;
	col=mix(col,vec3(.215,.154,.22),min(.69,.000115/FRAGCOORD.w));
	if(moonlight>.5)col*=vec3(.089,.184,.332);
	if(p.y< -512.){
		float f=texture(rock,p.xz/103.+vec2(.016,-.019)*time).r;
		float wash=(1.-smoothstep(.2,4.,p.y+575.-f*f*6.))*smoothstep(.32,.64,.71*f+.29*n);
		col=mix(col,mix(vec3(.12,.29,.34),vec3(.026,.071,.111),moonlight),wash*.42);
	}
	ALBEDO=col*(.4+.46*n);
	ALBEDO=valley_paint(ALBEDO);
}
