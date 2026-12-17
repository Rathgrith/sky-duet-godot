shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec2 path;
    uniform vec4 link_data; // arc length, closed, recommended, star
    uniform float phase;
    float lace(float d,float r,float aa){
      return (1.-smoothstep(r-aa,r+aa,abs(d)))*min(1.,1.45*r/aa);
    }
    void fragment(){
     const float pi=3.14159265;
     float a=abs(path.x),r=path.y;
     float aa=clamp(.59*fwidth(r),.001,.145);
     float b=link_data.y,star=link_data.w;
     float end=link_data.x-a;
     float w=clamp(.59*fwidth(a),.001,.083);
     float ink=mix(smoothstep(-w,w,end),1.,b);
     float angle=a*pi;
     float drift=phase*1.73;
     float root=.886+.026*cos(2.*angle)+.029*b;
     float v=r-root;
     float tick=abs(fract(a*mix(16.,15.,star)+.5)-.5);
     float way=abs(fract(a*mix(4.,5.,star)+.5)-.5);
     float mount=1.-smoothstep(.057,.113,way);
     float grain=1.-smoothstep(.072,.154,tick);
     float cell=.64+.36*cos(4.*angle-drift);
     float flame=exp(-117.*v*v);
     float trace=lace(v,.031,aa);
     float rim=lace(v-.066,.008,aa);
     float teeth=grain*lace(v+.049,.024,aa);
     float travel=pow(max(0.,cos(phase*2.66-angle*2.)),8.);
     float wave=.114+.032*sin(6.*angle-drift);
     float sliver=lace(v-wave,.014,aa)*smoothstep(.088,.21,way);
     float band=ink*(trace+.8*rim+.87*teeth+.88*sliver);
     float front=length(vec2(end*pi,v));
     float tip=exp(-85.*front*front)*(1.-b);
     // A vermilion lozenge or a long, four-tipped star, repeated on
     // different divisions of the ring. The main cap is at the zenith.
     float major=smoothstep(.86,.97,a);
     float u=way*mix(.76,.465,star);
     float height=(v-.105)*(.66-.19*major);
     float kite=u+abs(height);
     float spark=pow(sqrt(u)+sqrt(abs(height)),2.)*.72;
     float d=mix(kite,spark,star);
     float stone=(1.-smoothstep(.081-aa,.081+aa,d))*b;
     float foil=lace(d-.088,.011,aa)*b;
     float shine=b*mount*exp(-56.*(v-.094)*(v-.094));
     vec3 base=mix(vec3(.034,.94,1.71),vec3(2.32,.924,.141),b);
     vec3 hot=vec3(2.78,2.25,1.48);
     // Resolve the enamel facets only in close-up. At chase distance
     // let their gold setting carry the shape under minification.
     float closeUp=1.-smoothstep(.006,.026,aa);
     float facet=step(abs(height),u);
     vec3 accent=mix(vec3(.86,.005,.055),vec3(.018,.40,.91),star);
     vec3 metal=accent*(.61+.44*facet+.19*sign(height))+.12*step(.052,d);
     float inlay=closeUp*(1.-smoothstep(.053-aa,.053+aa,d))*b;
     vec3 col=mix(vec3(.016,.081,.16),base,min(1.,band));
     col=mix(col,mix(accent,hot,.41),stone);
     col+=hot*(.77*foil+.76*tip+shine*.51+.68*travel*band);
     col+=base*flame*ink*(.3*cell+.13);
     col=mix(col,metal+hot*.73*lace(d,.009,aa),inlay);
     col*=1.-.32*closeUp*band*(1.-stone);
     float strength=.5+.36*b+.14*link_data.z;
     // Preserve a fine dark lip against sunlit cloud, even without bloom.
     float border=lace(v,.067,aa)*ink;
     float alpha=max(max(band,stone+foil),.61*border+.22*flame*ink)+tip+shine*.24;
     alpha=clamp(alpha,0.,1.)*smoothstep(0.,.07,link_data.x);
     if(alpha<.004)discard;
     ALBEDO=col*strength; ALPHA=alpha*(.78+.21*b);
    }
void vertex(){ path=UV; }
