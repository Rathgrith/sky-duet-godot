shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 tint;
void vertex(){tint=INSTANCE_CUSTOM.rgb;}
void fragment(){ALBEDO=tint;}
