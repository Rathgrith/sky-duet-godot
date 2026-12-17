shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
#include "res://scenery/valley_light.gdshaderinc"

uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform vec3 shrine;
uniform vec2 reach;
uniform bool twigs;
uniform float night;
varying vec3 leaf;
varying vec3 tint;
varying vec3 p;
varying vec3 crown;
varying vec3 eye;
varying vec4 canopy;
const vec3 sun=vec3(.381,.247,-.892);

void vertex(){
	vec3 stem=MODEL_MATRIX[3].xyz-shrine;
	float height=MODEL_MATRIX[1].y;
	vec2 yaw=MODEL_MATRIX[0].xz;
	float cedar=step(.5,INSTANCE_CUSTOM.x);
	float seed=INSTANCE_CUSTOM.y,sky=INSTANCE_CUSTOM.z,slope=INSTANCE_CUSTOM.w;
	tint=COLOR.rgb;
	mat2 turn=mat2(yaw,vec2(-yaw.y,yaw.x));
	float radius=length(yaw);
	vec3 origin=CAMERA_POSITION_WORLD-shrine;
	float extent=mix(reach.x,reach.y,cedar);
	float detail=1.-smoothstep(.53*extent,extent,length(origin-stem));
	vec3 v=VERTEX;
	vec2 lean=vec2(seed-.5,.5-fract(seed*4.1))*.35;
	float branch=0.,shade=.84;
	if(twigs){
	  vec4 twig=CUSTOM0;
	  branch=1.-step(0.,twig.w);
	  float whorl=fract(1.61*twig.w+seed*7.23);
	  float curl=fract(2.91*twig.w+seed*3.71);
	  float bud=fract(dot(v,vec3(11.3,7.4,5.7))+seed*9.23);
	  if(branch<.5){
	    v.xz*=mix(.19,1.,detail)*(.82+.27*whorl+.14*(bud-.5));
	    v.y+=(curl-.5)*.113+(bud-.5)*.064;
	    v.y=mix(.61,v.y,detail);
	  }else v.xz*=detail;
	  shade=.75+whorl*.34+.16*curl;
	  crown=vec3(0.,twig.y,0.);
	  crown.xz=turn*twig.xz/radius;
	}else{
	  // Tuck this coarse silhouette inside the boughs at low altitude.
	  // Its lower skirt is hidden by the trunk, not cut by the ground.
	  float lobe=fract(36.17*dot(v.xz,vec2(.418,.813))+seed);
	  if(v.y>.01&&v.y<.97){
	    float shoulder=step(.53,v.y);
	    v.xz*=mix(1.,mix(.78,.38,cedar),shoulder)*(.8+.36*lobe);
	    v.xz*=1.-detail*mix(.54,.43,cedar);
	    v.y+=mix(.093,-.01,cedar)+(lobe-.5)*.188;
	    v.y+=detail*(.14-.12*shoulder);
	  }else if(v.y>.97){
	    v.y=mix(1.,1.15,cedar)-.126*detail;
	  }else v.y=.012+detail*.295;
	  crown=vec3(0.,(v.y-.49)*mix(2.14,1.28,cedar),0.);
	  crown.xz=turn*v.xz/radius;
	  shade-=detail*.26;
	}
	v.xz+=lean*max(0.,v.y-.11)*(.49+.51*slope);
	p=stem+vec3(0.,height*v.y,0.);
	p.xz+=turn*v.xz;
	eye=origin-p;

	float sunlit=COLOR.a;
	canopy=vec4(cedar,sunlit,sky,v.y);
	leaf=vec3(branch,shade,detail);

	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p+shrine,1.);
}
void fragment(){
	float span_m=1./FRAGCOORD.w;
	vec3 sight=normalize(eye);
	vec3 N=normalize(crown);
	float cedar=canopy.x,beam=canopy.y,sky=canopy.z,height=canopy.w;
	float sprig=texture(rock,(p.xy+vec2(.29,.67)*p.z)/29.).r-.49;
	float cluster=texture(rock,(p.zy+vec2(-.48,.44)*p.x)/67.).r-.49;
	float tips=texture(rock,(p.xz+vec2(.76,-1.18)*p.y)/8.6).r-.49;
	float tuft=1.27*sprig+1.14*cluster+1.32*tips;
	float rim=1.-clamp(dot(N,sight),0.,1.);
	float near_lod=leaf.z;
	float wood=leaf.x;
	float shelf=cedar*(1.-near_lod)*smoothstep(.09,.44,abs(fract(5.56*height+.64*cluster)-.5));
	if(twigs){
	  float fleck=texture(rock,(p.yz+vec2(.93,-.36)*p.x)/14.7+vec2(cluster,sprig)*.086).r-.49;
	  tuft+=1.51*fleck;
	}
	if(wood<.5){
	  // Resolve leaf gaps at the contour while keeping the interior
	  // solid and the distant silhouette quiet through a banking turn.
	  float border=smoothstep(.71,.99,length(crown));
	  float cut=mix(rim,.64*rim+.58*border,near_lod);
	  float edge=mix(.945,.713,near_lod)+cedar*.045-.16*shelf;
	  if(cut>edge+tuft*(.64+.59*near_lod)||tuft<-.67+.24*near_lod)discard;
	}
	float top=smoothstep(.19,1.07,height+.13*tuft);
	N=normalize(N+vec3(1.8*sprig+.83*tips,tuft*1.14,-1.76*cluster+.96*tips));
	float direct=max(dot(sun,N),0.);
	float back=pow(max(0.,-dot(sun,sight)),4.)*(1.-.74*cedar);
	float exposed=mix(.34,1.,top)*(.78+.22*clamp(N.y+.3,0.,1.));
	vec3 skyLight=mix(vec3(.26,.26,.39),vec3(.59,.68,.89),sky);
	vec3 sunlight=vec3(1.23,.89,.65)*beam*(direct+back*(.23+.52*rim));
	vec3 albedo=mix(vec3(.047,.041,.058),tint,.69+.31*top);
	// Warm leaf tips, cool ambient bounce under the outer boughs.
	vec3 foliage=albedo*(skyLight+sunlight)*leaf.y*exposed*clamp(1.+tuft*1.61-.29*shelf,.29,1.52);
	foliage+=mix(vec3(.11,.052,.019),vec3(.051,.085,.068),cedar)
		 *beam*max(.0,tuft+.11)*top*(.36+.64*rim);
	if(wood>.5){
	  vec3 bark=mix(vec3(.033,.021,.027),vec3(.128,.071,.047),clamp(.52+sprig*2.,0.,1.));
	  foliage=bark*(skyLight*.47+sunlight*.43)*smoothstep(-.14,.32,height);
	}
	float snow=smoothstep(5960.,7640.,-p.z+cluster*460.)*smoothstep(-437.,-62.,p.y);
	snow*=(1.-wood)*smoothstep(.19,.81,N.y+tuft*.89+cedar*.083-.32*shelf)*(.66+.34*top);
	foliage=mix(foliage,vec3(.55,.69,.91)*(skyLight+sunlight)*(.63+.73*tuft),.87*snow);
	// valleyAir applies the night exposure once. The cool facing rim
	// keeps red maples separated in the shadow of a moonlit ridge.
	foliage+=vec3(.037,.063,.134)*night*(.36+.64*rim)*exposed*(1.-wood);
	float haze=.17*smoothstep(560.,3400.,span_m);

	vec3 col=gorge_sky(mix(foliage,vec3(.169,.103,.173),haze),p.y,span_m,cluster,night);
	ALBEDO=gorge_scatter(col,p,p+eye,beam,cluster+.46,night)
		+lantern_bounce(p,span_m,night)*(.31+.44*top+.28*tuft)*leaf.y;
	ALBEDO=valley_paint(ALBEDO);
}
