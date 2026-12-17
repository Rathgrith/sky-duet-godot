shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;

uniform sampler2D panorama : source_color, filter_linear, repeat_disable;
uniform vec2 lean;
uniform vec2 glint;
uniform float inset;
uniform float daylight;
uniform vec3 transmission;
varying float side;

void vertex(){
	side=sign(VERTEX.x);
}

void fragment(){
	// The port glass reads the right half of the aft-facing camera. Godot
	// textures start at the top, while the shell coordinates start below.
	vec2 p=UV*2.-1.;
	vec2 curved=p*(.923+.051*dot(p,p));
	vec2 sample_at=vec2(.5-inset*side-.23*curved.x+lean.x,.49-.467*curved.y-lean.y);
	vec2 d=vec2(.6156)/vec2(textureSize(panorama,0));
	vec2 e=vec2(d.x,-d.y);
	vec3 rear=texture(panorama,sample_at).rgb*.52;
	rear+=.12*(texture(panorama,sample_at+d).rgb+texture(panorama,sample_at-d).rgb
			+texture(panorama,sample_at+e).rgb+texture(panorama,sample_at-e).rgb);
	vec2 gap=(1.-abs(p))*vec2(.184,.089);
	float cut=side*p.x<0. && p.y<0.? .0284:.019;
	float lip=min(min(gap.x,gap.y),.7071*(gap.x+gap.y-cut));
	vec2 look=normalize(VERTEX).xy;
	float grazing=dot(look,look);
	float shade=1.-smoothstep(.0,.009+.01*grazing,lip);
	float bevel=1.-smoothstep(.0004,.002+fwidth(lip)*.5,lip);
	vec2 radial=p+look*.27-lean*.8;
	float falloff=1.-(.048+.052*grazing)*dot(radial,radial);
	vec3 mirror=rear*vec3(.835,.94,.968)*falloff*(1.-shade*.245);
	float shine=daylight*pow(max(.0,glint.y+glint.x*side),4.);
	float sky=smoothstep(.28,1.1,p.y+.29*look.x*p.x);
	mirror+=vec3(.27,.42,.54)*sky*(.004+.024*daylight+.082*shine);
	mirror+=vec3(.58,.76,.8)*bevel*(.016+.061*daylight+.19*shine)*(.74+.26*p.y);
	// The exterior camera has already applied the world's night exposure.
	ALBEDO=mirror*transmission;
}
