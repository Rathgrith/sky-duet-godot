shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
uniform vec3 knots[60];
uniform vec3 port[60];
uniform int used;
uniform float head;
uniform float age;
uniform float charge;
varying vec4 trail;

void vertex(){
	int j=min(int(VERTEX.y+.25),used-1);
	float strip=floor(VERTEX.z+.25);
	float side=mod(strip,2.)*2.-1.;
	float channel=floor(strip*.5);
	float along=max(0.,float(j-1)+head);
	float width=smoothstep(.1,9.,along);
	float f=along*.168-age*.59;
	vec3 axis=port[j];
	vec3 dr=knots[min(j+2,used-1)]-knots[max(j-1,0)];
	vec3 up=cross(dr,axis);
	up*=inversesqrt(.000001+dot(up,up));
	float sash=width*(sin(f)*.42+.19*sin(2.13*f+side*.62));
	vec3 span=cos(sash)*axis+sin(sash)*up;
	vec3 fold=up*cos(sash)-axis*sin(sash);
	float bell=width*sin(f*1.77+.35);
	float spread=11.7+width*(126.+16.*cos(f));
	float half_width=.72+width*26.;
	vec3 base=knots[j]+span*side*spread+fold*(12.*bell-1.);
	float twist=side*.42+.49*cos(1.87*f+side*.31);
	vec3 normal=span*sin(twist)+fold*cos(twist);
	if(channel>1.5){
		// Flashes run down the centre in the direction of travel.
		base=knots[j]+span*side*(5.+14.*width)+fold*(-1.+12.*bell-50.*width);
		normal=span;
		half_width=2.+15.*width;
	}else if(channel>.5){
		base+=side*width*(span*12.+fold*(36.+13.*cos(2.38*f)));
		normal=span*cos(twist)+fold*sin(twist);
		half_width=.42+6.*width;
	}
	base+=dr*inversesqrt(.000001+dot(dr,dr))*(1.-smoothstep(0.,1.8,along))*8.6;
	float ease=smoothstep(0.,3.5,float(used-1-j));
	ease*=smoothstep(3.,46.,distance(CAMERA_POSITION_WORLD,base));
	trail=vec4(VERTEX.x*side,along,channel,ease);
	VERTEX=base+normal*VERTEX.x*half_width;
}

void fragment(){
	float x=trail.x;
	float t=trail.y;
	float flow=t*.207+age*1.55;
	float fleck=pow(max(0.,cos(flow*1.47-x*2.)),16.);
	float fin=abs(x);
	float aa=clamp(fwidth(x)*.66,.018,.24);
	float rim=1.-smoothstep(.69-aa,.83+aa,fin);
	float fringe=1.-smoothstep(.79-aa,1.+aa,fin);
	float line=(1.-smoothstep(.02+aa,.076+aa,abs(fin-.63)))*.87;
	float streamer=pow(max(.0,cos(6.28318*flow*.16)),7.);
	vec3 flame=mix(vec3(1.,.066,.022),vec3(.68,.004,.048),x*.5+.5);
	vec3 gilt=mix(vec3(1.36,.61,.048),vec3(1.65,1.14,.44),charge+.1*streamer);
	vec3 c=mix(flame,gilt,clamp(line+streamer*.27+.32*fleck,.0,1.));
	float a=.33*rim+.44*line+.17*streamer+.23*fleck;
	if(trail.z>1.5){
		float chevron=abs(fract(t*.144+age*.93-.136*x)-.5);
		float mask=1.-smoothstep(.053,.111,chevron);
		c=gilt;
		a=mask*(.63+.27*charge)*smoothstep(0.,3.,t);
	}else if(trail.z>.5){
		c=gilt;
		a=.23+.26*rim+.33*fleck;
	}else{
		float weave=pow(max(0.,sin(flow*3.1-abs(x+.19)*7.)),27.);
		a+=.16*weave+.27*pow(max(0.,1.-abs(x-.82)*15.),2.);
		c=mix(c,gilt,weave*.74);
		c=mix(c,gilt,smoothstep(.73,.92,fin));
	}
	ALBEDO=OUTPUT_IS_SRGB?sqrt(c):c;
	ALPHA=clamp(a*.96*fringe*trail.w,.0,.95);
}
