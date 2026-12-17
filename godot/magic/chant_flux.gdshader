shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;
// A capped cone, subdivided near the seal. Measure each visible ray
// against the finite beam, leaving the selected contact readable.
uniform float span;
uniform float gain;
uniform float age;
uniform float aim;
uniform float opacity;
varying vec3 spot;
varying vec3 eye;
float radiusAt(float z){return (.36+62.*(1.-exp(-.00125*z)))*gain;}
void vertex(){
 float f=VERTEX.y+.5;
 float z=span*f*f*f;
 spot=vec3(VERTEX.xz*radiusAt(z)*1.64,z);
 vec3 local_eye=-MODELVIEW_MATRIX[3].xyz*mat3(MODELVIEW_MATRIX);
 eye=vec3(local_eye.xy,-local_eye.z);
 VERTEX=vec3(spot.xy,-z);
}

   vec3 spectrum(float u){
    vec3 hue=abs(fract(u+vec3(0.,.66667,.33333))*6.-3.)-1.;
    return pow(clamp(hue,0.,1.),vec3(1.7));
   }
   void fragment(){
    vec3 ray=normalize(spot-eye);
    float along=-dot(eye.xy,ray.xy)/max(.0000001,dot(ray.xy,ray.xy));
    float z=clamp(eye.z+ray.z*max(0.,along),0.,span);
    vec3 offset=vec3(0.,0.,z)-eye;
    float r=length(cross(ray,offset))/max(.001,radiusAt(z));
    float aa=clamp(fwidth(r),.005,.15);
    float phase=log(1.+z*.32)*8.-age*10.;
    float wave=sin(phase+.6*sin(phase*.48));
    float v=r+.026*wave;
    float core=1.-smoothstep(.19,.37+aa,v);
    float band=1.-smoothstep(.85,1.05+aa,v);
    float glint=1.-smoothstep(.003,.021+aa,abs(v-.97-.046*sin(phase*.76)));
    float veil=exp(-abs(v-.89)*6.);
    float hue=.79-.825*smoothstep(.24,1.,v)+.025*wave;
    vec3 hueLight=spectrum(hue);
    float wisp=pow(.5+.5*cos(51.*v+sin(phase)),7.)*(1.-smoothstep(.035,.14,aa));
    vec3 color=hueLight*(.76+.87*band+.51*glint+.32*wisp)+vec3(.048,.015,.106);
    color+=vec3(2.55,2.33,2.14)*core+vec3(.25,.43,.82)*exp(-4.7*v);
    color+=vec3(.91,.47,.24)*glint;
    // Leave the target visible looking down the axis. This also works
    // with a moving photo camera and a target behind the caster.
    vec3 target=vec3(0.,0.,aim)-eye;
    float miss=length(cross(ray,target))/max(.01,length(target));
    float clear=dot(ray,target)<0.?1.:mix(.12,1.,smoothstep(.019,.114,miss));
    float density=.82*band+.37*veil+.4*core+.42*glint;
    ALBEDO=color; ALPHA=opacity*min(1.,density)*clear*smoothstep(.45,3.,length(spot-eye));
   }
