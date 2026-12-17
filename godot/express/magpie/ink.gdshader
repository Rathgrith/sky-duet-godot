shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 deck_fill=vec3(0.);
uniform float shine=0.;
varying vec3 p;

void vertex(){
	p=VERTEX;
}

float ribbon(float x,float width){
	float aa=clamp(fwidth(x)*.54,.003,.58);
	return (1.-smoothstep(width-aa,width+aa,abs(x)))*min(1.,width*1.9/aa);
}

void fragment(){
	float x=abs(p.x);
	float z=p.z;
	vec3 onyx=vec3(.009,.019,.046);
	vec3 pearl=vec3(.77,.85,.91);
	vec3 silk=vec3(.006,.24,.265);
	vec3 edge=vec3(.21,.98,.91);
	float fres=1.-abs(dot(VIEW,NORMAL));
	float sweep=z-.91*x;
	vec3 ink=mix(onyx,vec3(.025,.13,.22),.18+.39*pow(fres,2.));
	float plume=smoothstep(1.55,2.4,x)*(1.-smoothstep(5.89,6.48,x));
	float arc=sweep+1.41+.76*sin(1.06*x);
	float panel=sin(floor(x*1.25)*2.97+floor(sweep*1.38)*.773);
	ink=mix(ink,silk,ribbon(arc-.3,1.2)*plume);
	ink=mix(ink,pearl,ribbon(arc,.61)*plume);
	ink=mix(ink,pearl,ribbon(arc-1.22,.094)*plume);
	ink=mix(ink,pearl,ribbon(x-5.91,.128));
	float fold=ribbon(x-.72-.082*z,.072)*(1.-smoothstep(1.,3.6,z));
	float bars=ribbon(arc+.83,.052)*plume+fold;
	float join=ribbon(fract(sweep*1.38)-.5,.014)*.13+ribbon(fract(x*1.25)-.5,.012)*.2;
	ink*=1.-join+.071*panel;
	// Pale bib and a diamond clasp on each dark, canted fin.
	if(p.y>.52 && z>3.14 && x>1.4){
		vec2 t=vec2(z-5.54+(p.y-1.52)*.10,p.y-1.52);
		float jewel=abs(t.x)*.84+abs(t.y);
		ink=mix(onyx,pearl,smoothstep(2.46,2.49,p.y));
		ink=mix(ink,silk,ribbon(jewel,.54));
		bars=ribbon(jewel-.57,.054)+ribbon(jewel,.22);
	}
	float along=(z+5.12)*.59;
	float dome=max(length(vec2(x/.45,along))-1.,(.59+.073*along-p.y)*2.8);
	float window=1.-smoothstep(-.044,.018,dome);
	vec3 glass=mix(vec3(.009,.023,.04),vec3(.25,.68,.79),smoothstep(-.1,.38,reflect(-VIEW,NORMAL).y));
	ink=mix(ink,glass,window);
	ink=mix(ink,edge,clamp(bars,.0,1.));
	ALBEDO=OUTPUT_IS_SRGB?sqrt(ink):ink;
	EMISSION=ink*(.095+deck_fill)+edge*bars*(.48+1.25*shine)+window*glass*.28;
	METALLIC=.47+.21*window;
	ROUGHNESS=.36-.21*window;
}
