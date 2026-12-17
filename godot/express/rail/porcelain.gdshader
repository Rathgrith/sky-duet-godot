shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://scenery/valley_color.gdshaderinc"
uniform float clock;
uniform float night;
uniform float hit;
varying vec3 p;
varying vec4 ink;
void vertex(){
	p=VERTEX;
	ink=COLOR;
}
void fragment(){
	vec3 n=normalize(cross(dFdy(p),dFdx(p)));
	vec3 v=normalize((inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-p);
	if(dot(n,v)<0.)n=-n;
	vec3 ray=reflect(-v,n);
	vec3 sun=normalize(vec3(.41,.42,-.69));
	float gloss=pow(max(0.,dot(ray,sun)),32.);
	vec3 paper=vec3(.82,.88,.77);
	vec3 jade=vec3(.005,.16,.154);
	vec3 gold=vec3(1.,.58,.126);
	vec3 pigment=ink.rgb*ink.rgb;
	float x=mod(p.x+35.,70.)-35.;
	float rail=pow(.5+.5*cos(p.x*.133+clock*14.),8.);
	if(ink.r>ink.g*2.){
		pigment=ink.r>.6?paper:jade*.65;
		if(p.y<6.2){
			float seam=p.y+.024*abs(x);
			pigment=mix(jade,gold,smoothstep(5.57,5.65,seam)-smoothstep(5.81,5.89,seam));
		}
	}
	if(ink.r>.93 && ink.g>.82) pigment=jade;
	vec3 sky=mix(vec3(.45,.68,.91),vec3(.14,.25,.49),night);
	vec3 shade=sky*(.71+.34*n.y)+mix(vec3(1.53,1.2,.77),vec3(.38,.57,.83),night)*(.26+max(0.,dot(n,sun)));
	vec3 col=pigment*shade;
	col+=.06*sky*max(.0,ray.y)+gloss*.69;
	if(p.y>3.9&&p.y<5.5&&abs(p.z)>6.1){
		float braid=sin(x*3.1+p.y*6.28);
		col+=gold*.23*smoothstep(.94,.98,braid)*(1.-smoothstep(4.93,5.2,p.y));
	}
	if(abs(p.x)>236.&&p.y>8.66&&p.y<10.){
		// Gold chevrons inlaid in a celadon bonnet.
		float nose=abs(p.x)+.63*abs(p.z);
		if(n.y>.45){
			col=mix(vec3(.013,.174,.17),vec3(.042,.31,.29),smoothstep(0.,3.2,abs(p.z)));
			float border=smoothstep(.0,.076,abs(nose-239.6))*(1.-smoothstep(.13,.21,abs(nose-239.6)));
			col+=gold*border*.98;
		}
	}
	if(abs(p.x)>244.5&&p.y<9.){
		float d=abs(p.y-6.34)+abs(p.z);
		if(d<.85) col=mix(vec3(.013,.08,.127),vec3(.17,2.4,1.5),1.-smoothstep(.2,.54,d));
		if(abs(p.z)<3.1&&p.y<5.28&&p.y>4.22){
			col*=.16+.35*smoothstep(.76,1.,sin(18.*p.y));
		}
	}
	if(p.y>9.59 && abs(p.x)>232. && abs(p.z)<3.65 && ink.b>ink.r){
		vec3 glass=vec3(.004,.014,.043);
		col=glass+vec3(.038,.126,.217)*smoothstep(.43,.98,ray.y);
		col+=.15*sky*smoothstep(.3,.39,ray.y)*(1.-smoothstep(.55,.61,ray.y));
		float seam=abs(p.z);
		float h=p.y-10.;
		float scroll=mod(clock*6.+.74*p.z+.7*h,6.);
		float cables=smoothstep(.0,.35,scroll)*(1.-smoothstep(.4,.49,scroll));
		col+=vec3(.049,.094,.133)*cables;
		col+=vec3(.34,.21,.09)*pow(max(.0,cos(2.6*p.z+.68*sin(clock))),6.)*(1.-smoothstep(.18,.5,h));
		if(seam<.127||seam>3.33||h<.07||h>3.04)col=glass;
		if(abs(h-1.37*(seam-.51))<.04&&seam<2.35)col=glass;
	}
	if(ink.a>.8){
		col=ink.rgb*ink.rgb*mix(2.35,3.6,night);
		if(abs(p.z)>6.26 && p.y<11.){
			float edge=smoothstep(.0,.65,1.7-abs(p.y-9.02));
			col*=.14+.47*edge*mix(.42,1.,night);
			col+=.076*vec3(.26,.6,.87)*(1.+sin(p.x*.26));
			float seat=mod(x+21.9,5.04)-2.5;
			col*=.16+.84*smoothstep(.12,.43,length(vec2(seat,p.y-8.36))-.25);
		}
	}
	if(abs(p.z)>6.15 && p.y<3.8)col+=vec3(.12,1.,.91)*(.45+2.*rail);
	ALBEDO=valley_paint(col+hit*vec3(1.,.5,.167));
}
