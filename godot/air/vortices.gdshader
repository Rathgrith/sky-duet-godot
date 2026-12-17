shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, fog_disabled;
uniform vec3 illumination=vec3(1.);
uniform float clock;
varying vec4 water;
void vertex(){
     vec3 p=(VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
     vec3 v=mat3(VIEW_MATRIX)*NORMAL;
     vec2 d=v.xy*p.z-p.xy*v.z;
     vec2 n=vec2(-d.y,d.x)/max(length(d),.0001);
     float r=min(abs(UV.x),abs(p.z)*.12);
     p.xy+=n*r*sign(UV.x);
     float edge=smoothstep(1.2,5.+UV.y*24.,-p.z);
     water=vec4(sign(UV.x),UV.y,UV2.x*edge,UV2.y);
     POSITION=PROJECTION_MATRIX*vec4(p,1.);
}
void fragment(){
     float x=water.x,t=water.y;
     // Lock the tufts to the instant they left the tip. The slower age
     // term rolls the outer filament around a denser, continuous core.
     float shed=clock-t*1.03;
     float phase=shed*35.+t*7.+water.w*1.63;
     float spread=smoothstep(.0,.093,t);
     float aa=min(.65,fwidth(x));
     float resolved=1.-smoothstep(.14,.65,aa);
     float cloud=sin(phase*.66+.85*sin(phase*.42));
     float coil=phase+.87*cloud;
     float ripple=sin(2.23*phase+1.37*cloud+4.6*x);
     float loose=spread*(.32+.68*resolved);
     float roll=loose*sin(coil);
     float wave=.24*roll+.075*loose*ripple;
     float halo=1.-smoothstep(.0,1.,abs(x));
     float broad=1.-smoothstep(.0,.87,abs(x-wave*.68));
     float radius=.28+.17*t+loose*.064*cloud;
     float d=abs(x-wave);
     float core=(1.-smoothstep(.0,radius+aa*.58,d))*radius/(radius+aa*.58);
     float veil=1.-smoothstep(.0,.20+.19*t,abs(x+.5*roll-.08*loose*ripple));
     float curl=.5+.5*cos(coil);
     float breakup=clamp(1.+loose*(.34*cloud+.24*ripple)-.26*t,.18,1.18);
     float w=(.28*broad+.12*halo+veil*loose*(.1+.31*curl))*breakup;
     w=(w+core*(.46-.18*t))*halo;
     vec3 tint=illumination*(.89+.23*core+.11*curl+.085*loose*ripple);
     ALBEDO=tint;
     ALPHA=min(.8,water.z*w);
}
