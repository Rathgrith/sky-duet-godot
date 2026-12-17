shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

// Both spells are surfaces in world space. A shallow folded ridge picks up
// the light on each feather; eclipse texture is in a separate circular UV.
uniform float clock;
uniform float gain;
uniform float amount;
uniform float face;
uniform bool solar;

float hash(float n) { return fract(41.51*sin(39.841*n+76.95)); }
float line(float x,float width) { return 1.0-smoothstep(width,width+max(.002,fwidth(x)),abs(x)); }

void vertex(){
	if (!solar) {
		float t=(VERTEX.x*.5+.5)*face;
		float kink=abs(fract(t*11.)-.5);
		VERTEX.z+=kink*6.;
	}
}

void fragment(){
	vec2 p=2.*UV-1.;
	vec3 color;
	float a;
	if(solar) {
		float r=length(p);
		float theta=atan(p.y,p.x);
		float waves=sin(theta*9.+clock*3.)*.27+sin(theta*19.-clock*7.)*.125;
		float inner=.17+amount*.30;
		float outer=.47;
		float drift=abs(r-outer);
		float w=.033+.019*sin(7.*theta-2.*clock);
		float stream=.5+.5*sin(135.*r+7.*waves-7.*clock);
		float arc=exp(-drift*17.)*(.82+waves);
		float flare=exp(-drift*4.)*smoothstep(outer-.01,outer+.06,r);
		float plumes=smoothstep(.0,.8,stream)*flare;
		float light=(1.-smoothstep(.01,.025,drift))+line(abs(theta)*.61,r*.006)*arc;
		vec3 fire=mix(vec3(.9,.045,.017),vec3(2.,.66,.029),.45+waves);
		float cap=smoothstep(inner-.006,inner+.006,r);
		vec3 dusk=mix(vec3(.004,.008,.028),vec3(.11,.016,.026),pow(clamp(r/inner,0.,1.),4.));
		vec3 disc=mix(dusk,fire*(.44+w+stream*.6),cap);
		color=disc+fire*(arc*1.34+plumes)+light*vec3(1.,1.26,.66);
		a=clamp(1.-smoothstep(outer,outer+.018,r)+arc+flare*.31+plumes,.0,.86);
		a*=1.-smoothstep(.76,1.,r);
	} else {
		float x=p.x*face*.5+.5;
		float id=floor(x*11.);
		float q=fract(x*11.);
		float y=p.y*.5+.5;
		float crest=.5+.135*sin(x*3.15+clock*1.4);
		float shape=abs(y-crest);
		float inside=(.44+hash(id)*.07)-.22*abs(q-.5);
		float shard=1.-smoothstep(inside-.02,inside,shape);
		float sheen=sin(y*14.+clock*2.+hash(id)*3.)*.38+.52;
		float fold=abs(q-.5);
		float frost=line(fold-.5,.006)+line(fold,.003)+line(3.*(shape-inside),.015);
		float split=line(fold-.47+.47*shape*2.,.012)+line(fold-shape*.64,.003);
		float glint=1.-smoothstep(.002,.13,abs(y-.48+.11*sin(x*5.+clock*2.)));
		color=mix(vec3(.018,.086,.33),vec3(.085,.64,.94),hash(id)*.55+.28*step(.5,q)+sheen*.14);
		color+=vec3(.39,1.,1.35)*(.95*frost+.32*split+.63*glint);
		color+=vec3(.37,.72,.91)*pow(abs(q-.5)*2.,4.);
		a=shard*clamp(.29+.2*sheen+.42*frost+.19*split+.2*glint,0.,.93);
	}
	ALBEDO=color;
	ALPHA=a*gain;
}
