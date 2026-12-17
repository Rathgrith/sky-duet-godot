shader_type spatial;
render_mode cull_disabled,depth_draw_never,depth_test_disabled,unshaded,fog_disabled;

// Daytime return shot above the final front. Reuse the live volume and
// project the high, streaky cirrus in world space at its original altitude.
uniform sampler2D layer : filter_linear,repeat_disable;
uniform sampler2D distance_buffer : hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler3D detail : filter_linear,repeat_enable;
uniform vec3 sun;
uniform vec3 iris;
uniform float moment;
uniform float gold;
uniform bool ridge;

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

vec3 high_sky(vec3 rd,float mu,vec3 eye){
	float h=max(.0,rd.y);
	vec3 color=mix(vec3(.041,.058,.105),vec3(.33,.123,.096),pow(1.-h,3.16));
	color+=vec3(.998,.491,.24)*(exp(-h*14.)+.195*pow(mu,10.));
	vec3 veil_cloud=vec3(0.);
	vec3 clear=mix(vec3(.011,.054,.166),vec3(.393,.177,.109),pow(1.-h,3.16));
	clear+=vec3(.998,.491,.157)*(exp(-h*14.)+.35*pow(mu,10.));
	if(h>.015){
		vec2 p=eye.xz+(ridge?vec2(-6400.,10600.):vec2(9600.,-10400.));
		vec2 q=(p+rd.xz*((10400.-eye.y)/rd.y))*.000021+moment*.00027;
		vec2 veil=textureLod(detail,vec3(q*vec2(.62,1.21),.14),0.).rg;
		q.y+=(veil.r-.5)*.122+q.x*.084;
		float n=veil.r*.82+veil.g*.17;
		n+=textureLod(detail,vec3(q*vec2(1.4,8.9),.14),0.).g*.224;
		n+=textureLod(detail,vec3(q*vec2(4.,21.),.31),0.).b*.116;
		float edge=smoothstep(.02,.38,h);
		vec3 ice=vec3(1.16,.65,.29);
		vec3 cirrus=ice*smoothstep(.692,1.18,n)*edge;
		color+=cirrus*.24;
		clear+=cirrus*.39;
		if(ridge){
			float streak=textureLod(detail,vec3(q.x*.56,q.y*7.+n*.66,.37),0.).y;
			float ribbon=smoothstep(.74,1.13,n*.73+streak*.49);
			veil_cloud=vec3(.84,.29,.35)*smoothstep(.692,1.18,n)*edge*.4
				+vec3(.41,.042,.064)*ribbon*edge*.93;
		}
		// The ice-crystal arc is in world space and occluded by low cloud.
		if(mu>.871&&mu<.96){
			float angle=(.927184-mu)*2.669;
			vec3 band=vec3(angle)+vec3(.006,0.,-.009);
			vec3 dist=band*mix(vec3(94.),vec3(35.),smoothstep(vec3(-.004),vec3(.012),band));
			float spill=max(.0,angle-.014);
			vec3 halo=exp(-dist*dist)+.33*exp(-spill*spill*310.)*smoothstep(-.018,.019,angle);
			float dy=(rd.y-sun.y)*19.;
			float plate=exp(-dy*dy);
			float crystals=smoothstep(.34,.92,n)*(.32+.68*smoothstep(.37,.77,veil.r));
			halo*=mix(vec3(1.,.89,.78),ice,.41)*(.117+.255*plate)*crystals*edge;
			clear+=halo;
			color+=halo*.44;
			veil_cloud+=halo;
		}
	}
	// Keep the cooler upper sky outside the warm low-angle solar beam.
	color*=mix(vec3(.76,.82,1.19),vec3(.565,.731,1.075),smoothstep(.025,.26,h));
	color=mix(color,clear*mix(vec3(1.65,1.42,.72),vec3(1.07,.99,.87),smoothstep(.001,.105,h)),gold);
	if(ridge){
		color=mix(vec3(.023,.017,.093),vec3(.26,.082,.193),pow(1.-h,3.16));
		color+=vec3(.637,.165,.084)*(exp(-h*14.)+.14*pow(mu,10.))+veil_cloud;
		color*=vec3(1.17,1.12,1.11);
	}
	color+=vec3(.055,.026,.021)*exp(-abs(rd.y+.04)*28.);
	float a=max(.000001,1.-mu);
	color+=vec3(1.29,.65,.23)*((.00109+.00045*gold)/(.0031+a)+.00017/(a+.000029));
	color+=vec3(36.,30.,19.)*(1.-smoothstep(.000033,.000069,a));
	return color;
}

vec3 diffraction(vec2 p,float r){
	vec2 v=mat2(vec2(.9914,.1305),vec2(-.1305,.9914))*p;
	vec4 gap=vec4(v.yx,vec2(v.x-v.y,v.x+v.y)*.707107)/(.00128+.006*r);
	vec4 lobes=exp2(-r*vec4(14.,23.,31.,19.))/(1.+gap*gap);
	return mix(vec3(1.93,1.69,1.38),vec3(.74,.49,.25),smoothstep(.03,.25,r))
		*dot(lobes,vec4(1.,.81,.69,.72));
}

vec3 reflection(vec2 p,vec2 s,float k,float scale){
	vec2 q=(p-s*k)*scale;
	float side=clamp(.51+dot(q,s)*1.34,.06,1.);
	vec3 ring=dot(q,q)+vec3(-.12,0.,.12);
	return side*(.14+.86*smoothstep(vec3(.12),vec3(.65),ring))
		*(1.-smoothstep(vec3(.55),vec3(1.21),ring));
}

vec3 flare(vec2 v,vec2 resolution,float mask){
	vec2 aspect=vec2(resolution.x/resolution.y,-1.);
	vec2 p=v*aspect;
	vec2 s=(iris.xy-.5)*aspect;
	vec2 delta=p-s;
	float radius=length(delta);
	float clear=1.-smoothstep(.000012,.00016,mask);
	vec3 glow=mix(vec3(.14,.075,.077),vec3(.328,.175,.039),gold)*exp(-radius*3.62);
	if(radius<.42)glow+=diffraction(delta,radius)*(1.-smoothstep(.27,.42,radius))*1.6;
	vec3 ghosts=vec3(.24,.155,.073)*reflection(p,s,.61,49.);
	ghosts+=vec3(.052,.119,.137)*reflection(p,s,-.56,18.);
	ghosts+=vec3(.059,.041,.071)*reflection(p,s,-1.17,6.36);
	glow+=ghosts*smoothstep(.003,.051,dot(s,s));
	return glow*clear*.61*iris.z;
}

void fragment(){
	float z=textureLod(distance_buffer,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
	vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 point=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float behind=length(point.xyz)/max(.000001,point.w);
	vec3 rd=mat3(INV_VIEW_MATRIX)*normalize(point.xyz);
	float mu=clamp(dot(rd,sun),0.,1.);
	vec2 v=SCREEN_UV-.5;
	float loss=dot(v,v)*.58;
	vec3 radiance=vec3(.0);
	float opacity=.0;
	if(behind>1000.){
		// A short depth-of-field kernel resolves the low-res cumulus, with
		// no samples of the sharp cockpit, wings or pilot in the convolution.
		vec2 d=vec2(1.0)/vec2(textureSize(layer,0));
		vec4 field=.10*textureLod(layer,SCREEN_UV,0.);
		for(int j=0;j<12;j++){
			float a=.28+float(j)*2.399963;
			float ring=.68+.19*float(j);
			field+=.075*textureLod(layer,SCREEN_UV+d*ring*vec2(cos(a),sin(a)),0.);
		}
		field.r=min(1.,1.6*field.r/max(.001,field.a));
		float front=25000.*field.b*field.b;
		float phase=.53+.13*mu*mu+.25*pow(mu,5.)+.092/(1.062-mu);
		vec3 ambient=mix(vec3(.192,.27,.65),vec3(.356,.37,.718),gold);
		vec3 direct=mix(vec3(1.38,1.015,.72),vec3(2.13,1.38,.552),gold);
		if(ridge){
			ambient=vec3(.235,.226,.694);
			direct=vec3(1.75,.95,.69);
		}
		vec3 shade=field.g*ambient+direct*(field.r*phase+.006+.05*pow(mu,14.));
		vec3 haze=vec3(.173,.155,.23)+vec3(.571,.43,.395)*(.47+.36*mu);
		haze+=gold*vec3(.41,.135,-.092);
		// A thinning crown and low-angle backlight illuminate the upper turrets.
		float rim=smoothstep(-.14,.08,rd.y)*(1.-smoothstep(.15,.39,rd.y));
		vec3 cloud=mix(shade,haze,1.-exp(-.000028*front));
		cloud+=rim*mix(vec3(.36,.23,.18),vec3(.51,.35,.20),gold);
		if(ridge){
			cloud=mix(shade,vec3(.576,.27,.414),1.-exp(-.000051*front));
			cloud+=rim*vec3(.335,.253,.219);
		}
		float transition=159.+front*.154;
		float overlap=smoothstep(front-transition,front+transition,behind);
		float alpha=field.a*(ridge?1.:mix(overlap,1.,smoothstep(-.16,-.08,rd.y)));
		float bank=smoothstep(12500.,23500.,behind);
		vec3 air=high_sky(rd,mu,CAMERA_POSITION_WORLD);
		// The far shore remains visible through gaps in the descending cloud deck.
		bank=ridge?1.:bank*(.66+.34*smoothstep(-.38,-.08,rd.y));
		opacity=mix(bank,1.,alpha);
		if(ridge)air=mix(air,vec3(.38,.188,.31),smoothstep(.0,.14,-rd.y));
		radiance=mix(air*bank,cloud,alpha);
	} else {
		// Warm aerial perspective across the distant V, never on the hero.
		float jet=smoothstep(8.,20.,behind)*(1.-smoothstep(50.,92.,behind));
		opacity=.44*smoothstep(220.,490.,behind)+.085*jet;
		radiance=opacity*mix(vec3(.145,.053,.068),vec3(.243,.13,.108),gold);
	}
	vec3 scatter=iris.z>.0?flare(v,VIEWPORT_SIZE,textureLod(distance_buffer,iris.xy,0.).r):vec3(.0);
	scatter*=.17+.83*smoothstep(30.,650.,behind);
	if(ridge)scatter*=vec3(1.55,.96,1.02);
	float alpha=max(.0001,opacity+(1.-opacity)*loss);
	ALBEDO=(radiance+scatter)*(1.-loss)/alpha;
	ALPHA=alpha;
}
