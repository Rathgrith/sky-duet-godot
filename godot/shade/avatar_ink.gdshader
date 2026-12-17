shader_type spatial;
render_mode unshaded, cull_disabled;

// Keep the sky-facing surfaces cool and preserve the face and iris maps.
// Wing light softly grazes hair tips and the outer edges of clothing.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform bool amber;
uniform bool lining;
uniform bool dress;
uniform bool hair;
uniform bool skin;
uniform vec4 tint=vec4(1.);
uniform vec2 cue;
varying float height;

void vertex(){
	height=VERTEX.y;
}

void fragment(){
	if(lining && !FRONT_FACING)discard;
	vec4 texel=texture(atlas,UV);
	if(texel.a*tint.a<.40)discard;
	vec3 pigment=texel.rgb;
	if(OUTPUT_IS_SRGB)pigment=pow(max(pigment,vec3(0.)),vec3(2.2));
	pigment*=tint.rgb;
	vec3 n=normalize(NORMAL);
	float facing=abs(dot(n,VIEW));
	n*=dot(n,VIEW)>0.?1.:-1.;
	float value=dot(pigment,vec3(.245,.665,.09));
	float warmth=smoothstep(.42,.75,pigment.r)*smoothstep(.29,.52,pigment.g)*smoothstep(.14,.35,pigment.b);
	float shade=1.-smoothstep(.015,.24,value);
	float red=smoothstep(.038,.22,pigment.r-pigment.g)*(1.-smoothstep(.15,.46,pigment.b));
	vec3 accent=amber ? vec3(1.,.54,.095) : vec3(.99,.12,.31);
	vec3 edge=amber ? vec3(1.,.90,.43) : vec3(1.,.34,.52);
	if(dress){
		// Dye the woven cloth, keeping its original seams, floral print and lace.
		if(amber){
			float rose=smoothstep(.025,.15,pigment.b-pigment.g);
			float lavender=smoothstep(.055,.16,pigment.r-pigment.g)*rose;
			float cream=smoothstep(.026,.13,pigment.g-pigment.b)*smoothstep(.30,.70,pigment.b);
			pigment=mix(pigment,pigment*vec3(.48,.37,.76),rose);
			pigment=mix(pigment,pigment*vec3(.51,.36,.69),lavender);
			pigment=mix(pigment,pigment*vec3(.073,.031,.212),cream);
		}else{
			float leaf=smoothstep(.07,.21,pigment.g-pigment.b)*(1.-smoothstep(.02,.15,pigment.r-pigment.g));
			pigment=mix(pigment,pigment.g*vec3(.45,.019,.082),leaf);
		}
	}
	if(hair && amber)pigment*=mix(vec3(.69,.44,.28),vec3(.99,.88,.80),smoothstep(.54,.82,height));
	if(!skin){
		vec3 lacquer=amber ? vec3(.079,.052,.112) : vec3(.093,.008,.048);
		if(!amber){
			pigment=mix(pigment,pigment*vec3(.81,.29,1.07)+vec3(.06,.006,.11),red*.85);
		}
		pigment+=lacquer*shade*(.58+.35*cos(height*6.));
		pigment*=mix(vec3(.88,.93,1.),vec3(1.),warmth);
		pigment+=shade*accent*.076*pow(1.-facing,1.3);
	}
	float soft=clamp(.5+dot(n,normalize(vec3(-.46,.61,.47)))*1.5,.0,1.);
	float turn=smoothstep(.09,.53,dot(n,normalize(vec3(.82,.75,-.16))));
	vec3 light=mix(vec3(.43,.40,.59),vec3(.89,.86,.84),soft)+vec3(.12,.14,.17)*turn;
	float rim=pow(max(.0,1.-facing),2.35);
	float wave=pow(max(.0,.5+.5*cos(height*11.8-cue.x*3.)),6.);
	vec3 col=pigment*light;
	col+=mix(accent,edge,.48*wave)*(.24+.23*cue.y+.12*wave)*rim*(1.-.65*warmth);
	col+=accent*(.025+.049*wave)*cue.y;
	col=clamp(col,vec3(.006),vec3(1.06));
	ALBEDO=OUTPUT_IS_SRGB ? pow(col,vec3(1./2.2)) : col;
}
