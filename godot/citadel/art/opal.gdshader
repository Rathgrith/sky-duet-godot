shader_type spatial;
render_mode unshaded;
varying vec3 radial;
void vertex(){
	radial=NORMAL;
}

// Two currents of light under a dark glass shell. Use local normals so that
// the pattern turns with the vessel and survives a cut to the opposite side.
uniform float clock;
uniform float impact;
uniform vec3 tint;



void fragment(){
 vec3 n=normalize(radial),v=VIEW,norm=normalize(NORMAL);
 float rim=1.-max(0.,dot(v,norm));
 vec2 uv=n.xy;
 float r=length(uv);
 // A rotating split in the enamel beneath the glass. The two circular
 // arcs are tangent at their join. Keep the specular highlight in view
 // space so that it slides over the enamel on a camera orbit.
 float phase=.54*clock;
 vec2 q=mat2(vec2(cos(phase),-sin(phase)),vec2(sin(phase),cos(phase)))*uv;
 float aa=clamp(fwidth(r),.002,.063);
 float far=smoothstep(.046,.146,fwidth(r));
 float upper=length(q-vec2(0.,.366)),lower=length(q+vec2(0.,.366));
 float seam=min(max(q.x,.366-upper),lower-.366);
 float silk=smoothstep(-aa,aa,seam);
 float pupil=min(upper,lower);
 float dotInk=1.-smoothstep(.091-aa,.091+aa,pupil);
 silk=mix(silk,1.-silk,dotInk);
 float a=atan(q.y,q.x+.00001);
 float flow=sin(3.*a-8.*r+clock*.83+1.38*sin(11.*r-clock));
 float band=.5+.5*cos(6.*a-27.*r+1.17*flow-clock);
 float disc=1.-smoothstep(.732-aa,.732+aa,r);
 vec3 gold=vec3(1.8,1.23,.49);
 vec3 dark=vec3(.012,.004,.033)+tint*(.024+.04*band);
 vec3 pale=vec3(.84,.61,.48)+tint*(.27+.09*flow);
 vec3 under=mix(dark,mix(tint*(.17+.084*flow),pale,silk),disc);
 float line=min(abs(seam),abs(pupil-.098));
 float trim=1.-smoothstep(.01,.013+aa,min(abs(r-.735),abs(r-.897)));
 float edge=disc*(1.-smoothstep(.005,.012+aa,line));
 under+=gold*(.87*trim+.65*edge)+tint*pow(band,4.)*(.124+.61*(1.-disc));
 under=mix(under,tint*.491+vec3(.14,.043,.057),far);
 under+=rim*rim*(tint*.54+vec3(.32,.25,.37));
 vec3 shine=reflect(-v,norm);
 under+=vec3(.44,.53,.73)*smoothstep(.49,.89,shine.y)*(.21+.74*rim);
 under+=vec3(2.76,2.57,2.28)*pow(max(0.,dot(shine,normalize(vec3(-.47,.74,.53)))),65.);
 ALBEDO=under+impact*vec3(1.6,.94,.69);
}
