shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler3D wind : filter_linear, repeat_enable;
uniform vec3 shade;
uniform vec3 silver;
uniform vec3 light_dir;
uniform float amount;
uniform float age;
varying vec2 local;
varying vec3 roll;
varying float opacity;
varying float scatter;

void vertex(){
    // A world-space tile travels with the same wind as the cloud bank.
    // Vanish inside the inscribed sphere so no wrapping edge is visible.
    vec4 seed=INSTANCE_CUSTOM;
    vec3 drift=vec3(-9.,0.,-2.)*age;
    vec3 w=mod(seed.xyz+drift-CAMERA_POSITION_WORLD+108.,216.)-108.;
    float r=length(w);
    vec3 ray=w/max(.001,r);
    float vanish=smoothstep(16.,39.,r)*(1.-smoothstep(67.,105.,r));
    opacity=vanish*amount*(.83+.23*seed.w);
    if(opacity<.003){
        POSITION=vec4(3.,3.,3.,1.);
    }else{
        vec3 side=normalize(cross(ray,vec3(.0001,1.,0.)));
        vec3 up=cross(side,ray);
        float slope=.46*sin(seed.x*7.)+.083*cos(seed.z+age*.38);
        vec2 span=vec2(12.+14.*seed.w,4.+6.2*fract(seed.z*12.3));
        local=VERTEX.xy;
        vec2 tangent=mat2(vec2(cos(slope),sin(slope)),vec2(-sin(slope),cos(slope)))*(local*span);
        vec3 offset=side*tangent.x+up*tangent.y;
        vec3 p=mat3(VIEW_MATRIX)*(w+offset);
        roll=seed.xyz*.076+offset*.024+vec3(.012,-.018,.004)*age;
        scatter=pow(max(0.,dot(ray,light_dir)),4.);
        POSITION=PROJECTION_MATRIX*vec4(p,1.);
    }
}

void fragment(){
    // Leave a clear sight line even while rolling across the wind.
    vec2 lens=SCREEN_UV*2.-1.;
    float margin=smoothstep(.072,.83,dot(lens,lens));
    float r2=dot(local,local);
    if(r2>1.||margin<.003)discard;
    vec3 a=texture(wind,roll).rgb-.5;
    vec3 b=texture(wind,roll*2.43+.23*a.bgr).rgb-.5;
    float foam=dot(a,vec3(.46,.64,.29))+dot(b,vec3(.20,.31,.18));
    float band=local.y+.38*a.x+.29*b.g;
    float taper=1.-smoothstep(.32,1.,r2);
    float body=smoothstep(-.19,.53,foam+.24-.34*r2-.28*abs(band));
    float wisp=smoothstep(.1,.43,abs(band+foam))*(1.-body);
    float sun=smoothstep(-.21,.46,band+.45*b.r-.56*a.g);
    vec3 light=mix(shade,silver,.16+.76*sun+.15*scatter);
    #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    light=pow(max(vec3(0.),light),vec3(.454545));
    #endif
    ALBEDO=light;
    ALPHA=(body*.85+.15*wisp)*taper*opacity*margin;
}
