shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://scenery/valley_color.gdshaderinc"
#include "res://scenery/surface.gdshaderinc"
#include "res://scenery/valley_light.gdshaderinc"

uniform sampler2D rock : filter_linear_mipmap, repeat_enable;
uniform sampler2D basalt : filter_linear_mipmap, repeat_enable;
uniform sampler2D canopy : filter_linear_mipmap, repeat_disable;
#include "res://scenery/pass_light.gdshaderinc"
varying vec3 world;
varying float column;
varying vec3 slope;
varying vec2 light_map;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec4 sample_at=relief_at(world.xz);
	column=water_level<800. && VERTEX.y>100.?1.:0.;
	world.y=mix(elevation(sample_at),world.y,column);
	VERTEX.y=world.y;
	light_map=mix(sample_at.ba,vec2(.36,COLOR.r),column);
	vec2 dx=vec2(64.,0.);
	slope=normalize(vec3(elevation(relief_at(world.xz-dx))-elevation(relief_at(world.xz+dx)),128.,
		elevation(relief_at(world.xz-dx.yx))-elevation(relief_at(world.xz+dx.yx))));
	slope=mix(slope,NORMAL,column);
}

void fragment(){
	vec3 anchor=vec3(0.,water_level+575.,water_level>800.?1050.:-2740.);
	vec3 p=world-anchor;
	vec3 eye=CAMERA_POSITION_WORLD-anchor;
	vec2 center=p.xz+vec2(0.,3900.);
	float radius=length(center);
	float span_m=1./FRAGCOORD.w;
	// The distant ring is rendered separately. Keep the collision surface
	// under the aircraft even when it leaves the mission's main basin.
	float outer=length(world.xz-vec2(0.,anchor.z));
	if(outer>12000. && distance(world.xz,CAMERA_POSITION_WORLD.xz)>10900.)discard;
	vec3 N=normalize(cross(dFdx(world),dFdy(world)));
	N=normalize(mix(N*sign(N.y),slope,.61+.39*column));
	float sky=clamp(light_map.y,.31,1.);
	// Blend three projections so the cliff keeps its strata on both
	// walls of the gorge. The broad strata and chips have independent
	// periods. Tint sheltered joints differently from the exposed lips.
	vec2 uv=p.xz+vec2(.16,.54)*p.y;
	float cloud_grain=texture(rock,uv/2780.).r;
	float rubble=texture(rock,uv/227.).r;
	float fault=texture(rock,vec2(p.x+p.z*.31,p.y*.6-p.z)/1380.).r;
	vec3 w=pow(abs(N),vec3(4.));
	w/=max(.0001,w.x+w.y+w.z);
	vec3 crag=(p+vec3(fault*59.,cloud_grain*122.,cloud_grain*61.))*vec3(.0041,.0033,.00385);
	crag.y+=crag.x*.085-crag.z*.117;
	vec4 a=texture(basalt,crag.zy);
	vec4 b=texture(basalt,crag.xz);
	vec4 c=texture(basalt,crag.xy);
	vec4 ledges=a*w.x+b*w.y+c*w.z;
	vec2 chips=vec2(crag.x-crag.z*.83,crag.y+.37*(crag.x+crag.z))*3.13;
	vec4 micro=texture(basalt,chips);
	vec3 slopeX=vec3(0.,a.g-.5,a.r-.5);
	vec3 slopeY=vec3(b.r-.5,0.,b.g-.5);
	vec3 slopeZ=vec3(c.r-.5,c.g-.5,0.);
	vec3 bump=slopeX*w.x+slopeY*w.y+slopeZ*w.z;
	vec3 chip=vec3(micro.r-.5,micro.g-.5,.5-micro.r);
	vec3 face=normalize(N+1.51*bump+.48*chip);
	float ledge=ledges.a+.39*(micro.a-.45);
	float cavity=ledges.b*.76+.24*micro.b;
	float slate=texture(rock,vec2(uv.x-.74*uv.y,p.y*1.79+.45*uv.y+65.*fault)/458.).r;
	float grain=texture(rock,(uv+vec2(1.27,-.59)*p.y)/41.).r;
	float warm=smoothstep(.29,.72,fault*.61+.39*slate+.34*(ledge-.45));
	vec3 stone=mix(vec3(.109,.118,.154),vec3(.273,.199,.157),warm);
	float relief=(.28+.97*cavity)*(.55+.98*ledge);
	stone*=relief*(.77+.52*grain);
	float forest=smoothstep(.47,.87,N.y+.48*rubble-.21+.14*(ledge-.44));
	float autumn=smoothstep(.312,.711,cloud_grain+.46*rubble-.198);
	vec3 moss=mix(vec3(.018,.056,.037),vec3(.216,.058,.019),autumn);
	moss+=vec3(.13,.065,.012)*smoothstep(.52,.69,rubble)*autumn;
	vec2 at=center/13312.+.5;
	vec3 canopyShade=texture(canopy,at).rgb;
	float trees=max(canopyShade.g,canopyShade.b);
	vec3 duff=mix(vec3(.019,.046,.024),vec3(.134,.037,.009),canopyShade.b);
	moss=mix(moss,duff,trees);
	float cover=max(forest,trees*smoothstep(.15,.51,N.y+grain*.39));
	cover=max(cover,.55*smoothstep(.27,.78,face.y)*(1.-smoothstep(.36,.62,ledge)));
	vec3 albedo=mix(stone,moss*(.42+.49*relief+.94*(grain-.42)),cover);
	float frost=smoothstep(5880.,7600.,-p.z+670.*(cloud_grain-.5))*smoothstep(-494.,-115.,p.y);
	float snowpack=frost*smoothstep(.32,.77,N.y+.53*(ledge-.5)+.21*(rubble-.5));
	albedo=mix(albedo,vec3(.63,.75,.89)*(.65+.23*grain+.12*slate),snowpack);
	float shore=1.-smoothstep(4.,51.,abs(p.y+575.)+37.*(slate-.52));
	albedo=mix(albedo,vec3(.122,.124,.118)*(.54+ledge),shore*smoothstep(.44,.78,N.y));
	float beam=light_map.x;
	if(water_level<800.){
		vec2 coords=pass_uv(p.xz);
		float daylight=pass_visibility(p,textureLod(pass_light,coords,0.).ba);
		beam=mix(beam,daylight,pass_weight(coords));
	}
	float direct=max(0.,dot(face,sun))*beam;
	vec3 bounce=mix(vec3(.21,.23,.33),vec3(.54,.64,.86),sky)*(.74+.31*face.y);
	bounce*=mix(vec3(.72,.83,1.04),vec3(1.06,1.04,1.),beam);
	vec3 col=albedo*(bounce+vec3(1.84,1.075,.66)*direct*(.47+sky*.53));
	float shadow=texture(canopy,at+sun.xz*.0019).r;
	col*=1.-(.55*canopyShade.r+.29*shadow)*(1.-.77*column);
	if(water_level<800.){
		float pass=pass_weight(pass_uv(p.xz));
		col*=mix(vec3(1.),vec3(.88,.88,1.028),pass);
	}
	float breeze=texture(rock,(p.xz+wind*vec2(13.,4.))/2910.).r;
	// A grazing moon catches the edges of spurs and the damp ledges
	// above the channel. Lantern light falls across the same strata.
	float facet=max(0.,dot(face,normalize(vec3(-.69,.49,.54))));
	float wet=smoothstep(15.,473.,-p.y);
	float wash=1.-smoothstep(3400.,9100.,span_m);
	col+=night*vec3(.047,.112,.179)*facet*sky*relief*wash*(.21+.78*wet);
	col=gorge_sky(col,p.y,span_m,breeze-.46,night);
	// Below the old high-water mark, the rough stone holds moisture
	// along its joints. Cool light from the pool catches uneven lips,
	// while the rock in contact with the water remains the darkest.
	float h=p.y+575.;
	float wall=1.-smoothstep(.38,.91,N.y);
	float reach=(1.-smoothstep(121.,146.,h))*wall*wash;

	if(reach>.001){
	  float share=smoothstep(0.,1.,.56+1.45*(slate-.5)+.73*(cloud_grain-.5));
	  float soaked=1.-smoothstep(9.+30.*share,31.+35.*share,h);
	  float contact=1.-smoothstep(0.,13.+14.*share,h);
	  float rim=1.-clamp(dot(face,normalize(eye-p)),0.,1.);
	  col*=1.-reach*(soaked*vec3(.59,.47,.39)+contact*.24);
	  col+=mix(vec3(.038,.084,.11),vec3(.005,.024,.058),night)*reach*cavity*rim*rim;
	}
	col+=lantern_bounce(p,span_m,night)*relief*(.3+.43*max(0.,face.y)+.33*cavity);
	// Tiny lantern constellations on terraces below the forest. Filter
	// each footprint at grazing angles to avoid blinking during a bank.
	vec2 block=mat2(vec2(.8,-.6),vec2(.6,.8))*p.xz/43.;
	float footprint=min(.55,length(fwidth(block)));
	float terrace=smoothstep(.77,.96,N.y)*smoothstep(146.,366.,-p.y)
			   *(1.-smoothstep(4660.,7150.,radius))*smoothstep(.53,.62,cloud_grain);
	if(terrace>.003){
	  vec3 cell=fract(floor(block).xyx*vec3(.1031,.103,.0973));
	  cell+=dot(cell,cell.yzx+33.33);
	  cell=fract((cell.xxy+cell.yzz)*cell.zyx);
	  float d=length(fract(block)-.5+(cell.xy-.5)*.56);
	  float s=.011+.29*footprint*footprint;
	  float lamp=exp(-d*d/s)*(.011/s)+.066*exp(-d*d*12.);
	  col+=vec3(3.25,1.34,.32)*lamp*terrace*smoothstep(.24,.84,cell.z);
	}
	col=gorge_scatter(col,p,eye,beam,breeze,night);
	ALBEDO=col;
	ALBEDO=valley_paint(ALBEDO);
}
