shader_type spatial;
render_mode cull_disabled, unshaded;

// The VRM maps are opaque. The original shade and base colour share the
// same UVs, so a single texture lookup serves both halves of the toon ramp.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 lit_tint = vec3(.8);
uniform float shade_ratio = .64;
uniform bool lining = false;
uniform bool cloth = true;
// RGB irradiances for key, return and sky. The fourth is ground bounce.
uniform mat3 lights;
uniform vec3 bounce;
uniform vec3 edge_tint;
uniform vec3 kick;
uniform float moon;
uniform float scarlet;
uniform float spell;
uniform vec3 cast_tint;
uniform bool studio;
uniform bool paired;
uniform bool viewing=false;
uniform vec2 levels;
uniform bool filmic;

vec3 graded(vec3 scene){
	vec3 x = max(vec3(.0),scene*.94);
	vec3 col = pow(clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.),vec3(1./2.2));
	col = (col-.42)*1.065+.414;
	float l = dot(col,vec3(.2126,.7152,.0722));
	col+=vec3(-.008,.011,.025)*(1.-smoothstep(.08,.53,l));
	col+=vec3(.018,.008,-.015)*smoothstep(.55,.96,l);
	col=clamp(mix(vec3(l),col,1.047-.068*scarlet),0.,1.);
	return OUTPUT_IS_SRGB ? col : mix(col/12.92,pow((col+.055)/1.055,vec3(2.4)),step(vec3(.04045),col));
}
void fragment(){
	if(lining && !FRONT_FACING)discard;
	vec3 albedo=texture(atlas,UV).rgb;
	if(OUTPUT_IS_SRGB)albedo=mix(albedo/12.92,pow((albedo+.055)/1.055,vec3(2.4)),step(vec3(.04045),albedo));
	vec3 pigment=lit_tint*albedo;
	vec3 normal=normalize(NORMAL);
	if(dot(normal,VIEW)<.0)normal=-normal;
	vec3 world=mat3(INV_VIEW_MATRIX)*normal;
	vec3 sun=studio?normalize(vec3(-.46,.82,-.34)):normalize(vec3(.381,.247,-.892));
	vec3 back=paired?normal:world;
	vec3 hemi=mix(bounce,lights[2],.5+.5*world.y);
	vec3 return_dir=kick;
	vec3 return_color=lights[1];
	// The night pause softbox orbits with the camera. The moon and
	// the hemisphere remain fixed in world space.
	if(viewing && moon>.5){
		back=normal;
		return_dir=normalize(vec3(.65,.76,.24));
		return_color=vec3(.45+.36*scarlet,.74-.33*scarlet,1.)*((levels.y+.57)/PI);
		hemi=mix(vec3(.31,.35,.59),vec3(.37,.53,.95),.5+.5*world.y)*((levels.x+.32)/PI);
	}
	// Both source VRMs use zero shift and a toony factor of .9.
	float key=mix(shade_ratio,1.,clamp(.5+5.*dot(world,sun),0.,1.));
	float fill=mix(shade_ratio,1.,clamp(.5+5.*dot(back,return_dir),0.,1.));
	vec3 ambient=hemi+lights[0]*key+return_color*fill;
	vec3 color=pigment*ambient;
	float facing=max(0.,dot(normal,VIEW));
	if(cloth){
		float trim=smoothstep(.19,.53,min(pigment.r,min(pigment.g,pigment.b)));
		float skin=smoothstep(.44,.65,pigment.r)*smoothstep(.12,.26,pigment.g);
		float room=1.-smoothstep(.38,.83,max(color.r,max(color.g,color.b)));
		vec3 rim=mix(vec3(1.),lights[0]+return_color+hemi,.11);
		color+=edge_tint*rim*pow(clamp(1.015-facing,0.,1.),2.7)*room*(1.-max(trim,skin));
	}
	if(paired){
		// Light scattered across the cover by the sun in front of the lens.
		vec2 d=(SCREEN_UV-vec2(.576,.151))*vec2(1.77778,1.);
		color += vec3(.267,.112,.05)*exp(-length(d)*4.)*(1.-moon);
	}
	color+=cast_tint*spell*(.036+.12*pow(1.-facing,2.)+.21*pigment);
	if(filmic){
		ALBEDO=graded(color);
	}else{
		// Flight and hangar cameras already apply ACES. Compensate only
		// for the steeper native shadow toe, leaving HDR light intact.
		vec3 tuned=color*(.968+.37/(1.+19.*color));
		ALBEDO=OUTPUT_IS_SRGB ? mix(tuned*12.92,1.055*pow(tuned,vec3(1./2.4))-.055,step(vec3(.0031308),tuned)) : tuned;
	}
}
