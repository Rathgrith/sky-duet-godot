shader_type canvas_item;
render_mode unshaded;
// The mesh stores one quad per segment. Each vertex holds the opposite
// endpoint in UV so the width stays constant as the map turns and zooms.
uniform vec2 center_m;
uniform vec2 axis;
uniform float reach;
uniform float scale_m;
uniform float zoom;
varying vec2 projected;
varying float edge;
varying float width;
varying vec4 ink;

vec2 project_m(vec2 v) {
	vec2 p=center_m+vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
	float d=max(length(p),.001);
	float q=d/scale_m;
	return p*(reach*(q>=1.?q:.6*sqrt(q)+.4*q)/d);
}

void vertex(){
	int layer=int(round(COLOR.r*15.));
	width=.95;
	if(layer<3){
		ink=vec4(layer==0?vec3(.322,.737,.671):layer==1?vec3(.451,.914,.682):vec3(.824,1.,.675),.27+.24*zoom);
		if(layer==2)width=1.15;
	}else if(layer==3){ ink=vec4(.47,.933,.706,.43+.1*zoom); width=.85+.2*zoom; }
	else if(layer==4){ ink=vec4(.133,.62,.584,.24+.07*zoom); }
	else if(layer==5){ ink=vec4(.549,.89,.725,.22*zoom); width=.8; }
	else if(layer==6){ ink=vec4(.502,.894,.698,.4+.08*zoom); width=.85+.28*zoom; }
	else if(layer==7){ ink=vec4(.608,.976,.741,.63); width=1.3+.42*zoom; }
	else if(layer==8){ ink=vec4(.671,.976,.808,.68); width=1.55+.46*zoom; }
	else if(layer==9){ ink=vec4(1.,.855,.549,.86); width=1.45; }
	else ink=vec4(1.,.678,.298,.286);
	projected=project_m(VERTEX);
	edge=0.;
	if(layer!=4 && layer!=10){
		vec2 d=project_m(UV)-projected;
		edge=(COLOR.g*2.-1.)*(width*.5+1.);
		projected+=vec2(-d.y,d.x)*(edge/max(.001,length(d)));
		// At the far endpoint the tangent reverses. Keep the same signed
		// distance on each side of the quad for continuous edge coverage.
		if (d.x<0. || (d.x==0. && d.y<0.)) edge=-edge;
	}else width=0.;
	VERTEX=projected;
}
void fragment(){
	if(dot(projected,projected)>reach*reach) discard;
	float smoothing=clamp(length(vec2(dFdx(edge),dFdy(edge))),.35,2.);
	float alpha=width>0.?clamp(.5+(.5*width-abs(edge))/smoothing,0.,1.):1.;
	COLOR=vec4(ink.rgb,ink.a*alpha);
}
