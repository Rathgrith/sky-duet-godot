shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
uniform float beat=0.;
uniform bool in_shadow=false;
float slit(float d,float w){
	float aa=clamp(fwidth(d)*.54,.001,.034);
	return (1.-smoothstep(w-aa,w+aa,abs(d)))*min(1.,w*1.83/aa);
}
float noise2(vec2 uv){
	vec3 p=fract(vec3(uv.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float sea(vec2 p){
	vec2 k=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(noise2(k),noise2(k+vec2(1.,0.)),f.x),mix(noise2(k+vec2(0.,1.)),noise2(k+vec2(1.)),f.x),f.y);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float tilt=r-.603;
	float phase=beat*2.72;
	float warning=smoothstep(.75,.91,beat)*(in_shadow ? .0 : 1.);
	vec3 ray=mix(vec3(.94,.76,1.79),vec3(1.92,.26,.52),warning);
	ray=in_shadow ? vec3(.26,1.68,1.55) : ray;
	float rift=slit(tilt,.011);
	float halo=exp(-abs(tilt)*12.5);
	float spoke=slit(sin(a*6.+phase),.063)*slit(r-.775,.092);
	float tick=slit(tilt-.146,.004)+slit(tilt-.178,.009)*slit(sin(a*36.+phase*2.),.38);
	float lozenge=slit(abs(sin(a*6.+phase))*.124+abs(r-.791)-.053,.01);
	float flame=rift+spoke+tick+lozenge+.76*halo;
	float surface=.65*sea(p*8.)+.25*sea(p*21.)+.1*sea(p*57.);
	float rock=.26+.82*smoothstep(.27,.7,surface);
	vec3 silver=vec3(.87,.81,.94)*rock+ray*.33;
	float body=1.-smoothstep(.596,.61,r);
	vec2 dark=p+vec2(.29*pow(1.-beat,1.45)+.066,-.037);
	float cover=1.-smoothstep(.56,.59,length(dark));
	vec3 disk=mix(silver,vec3(.026,.014,.088)+vec3(.101,.063,.196)*surface,cover);
	float flare=smoothstep(.93,1.,beat);
	float star=exp(-abs(p.x)*83.-abs(p.y)*7.)+exp(-abs(p.x)*5.-abs(p.y)*116.);
	vec3 c=mix(ray,disk,body)+ray*(flame+star*(.23+1.63*flare)+flare*.51);
	ALBEDO=c;
	ALPHA=max(body,min(.98,flame+star))*(1.-smoothstep(.92,1.,r));
}
