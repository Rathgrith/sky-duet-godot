extends SubViewport
## The follow camera has its own environment and immutable flight textures.
## Both passes redraw on demand, including a seek while the sortie is held.
const PANEL := Vector2i(1089, 464)
const SUN := Vector3(.381, .247, -.892)
const MOON := Vector3(.65, .21, -.66)
var cam := Camera3D.new()
var origin := Vector3.ZERO
var _key := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _fill := ProceduralSkyMaterial.new()
var _sky := SubViewport.new()
var _back := ShaderMaterial.new()
var _resolve := ShaderMaterial.new()
var _previous := []
var _night := -1.

func setup(b):
	own_world_3d = true
	gui_disable_input = true
	size = PANEL
	render_target_update_mode = UPDATE_DISABLED
	cam.near = .09
	cam.far = 16000.
	cam.fov = 37.
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = _fill
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_exposure = .82
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_fill.sun_angle_max = .01
	cam.environment = env
	add_child(cam)
	cam.current = true
	add_child(_key)
	add_child(_rim)
	_sky.disable_3d = true
	_sky.gui_disable_input = true
	_sky.render_target_update_mode = UPDATE_DISABLED
	add_child(_sky)
	var volume: ShaderMaterial = b.game.sky._cloud
	var deck: Vector2 = volume.get_shader_parameter("deck")
	origin = Vector3(deck.x, -float(volume.get_shader_parameter("lift")), deck.y)
	_back.shader = Shader.new()
	_back.shader.code = CLOUDS
	_back.set_shader_parameter("field",volume.get_shader_parameter("detail"))
	_back.set_shader_parameter("banks",volume.get_shader_parameter("volume"))
	_back.set_shader_parameter("ridge",float(b.game.sky._area == 6))
	var sky_quad := ColorRect.new()
	sky_quad.material = _back
	_sky.add_child(sky_quad)
	sky_quad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resolve.shader = Shader.new()
	_resolve.shader.code = RESOLVE
	_resolve.set_shader_parameter("scenery",_sky.get_texture())
	var backplane := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * 2.
	backplane.mesh = plane
	backplane.position.z = -2.
	backplane.material_override = _resolve
	backplane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(backplane)

func _lighting(night: float):
	_night = night
	var dark := night > .5
	_key.basis = Basis.looking_at(-(MOON if dark else SUN), Vector3.UP)
	_key.light_color = Color("bedaff" if dark else "ffe2bb")
	_rim.light_color = Color("b2dcff" if dark else "fff6eb")
	var exposure := .83 * (.94 if dark else .72)
	_key.light_energy = (1.87 if dark else 3.39) * exposure
	_rim.light_energy = (1.35 if dark else 1.55) * exposure
	_fill.sky_top_color = Color("8d9dea" if dark else "c1e4ff")
	_fill.ground_bottom_color = Color("695f9b" if dark else "9dadd8")
	_fill.sky_horizon_color = _fill.sky_top_color.lerp(_fill.ground_bottom_color,.5)
	_fill.ground_horizon_color = _fill.sky_horizon_color
	_fill.sky_energy_multiplier = .51 if dark else .89
	_fill.ground_energy_multiplier = _fill.sky_energy_multiplier
	cam.environment.ambient_light_energy = (1.15 if dark else 1.65) * exposure / PI
	_back.set_shader_parameter("night",night)
	_back.set_shader_parameter("key",(MOON if dark else SUN).normalized())

func light(b, clock: float, night: float, pivot: Vector3):
	var span := Vector2i(b.get_viewport().get_visible_rect().size) if b.hidden else PANEL
	var quality := clampi(b.host.quality,0,2)
	var state := [b.cursor,clock,night,cam.transform,cam.fov,pivot,origin,span,quality]
	if state == _previous: return
	_previous = state
	if _night != night: _lighting(night)
	if size != span: size = span
	msaa_3d = Viewport.MSAA_2X if quality > 0 else Viewport.MSAA_DISABLED
	var scale_factor: float = [.54,.64,.73][quality]
	var reduced := Vector2i((Vector2(span)*scale_factor).ceil())
	if _sky.size != reduced: _sky.size = reduced
	var rim := cam.basis * Vector3(-.69,.56,.23)
	_rim.basis = Basis.looking_at(-rim,cam.basis.y)
	var aperture := tan(deg_to_rad(cam.fov * .5))
	_back.set_shader_parameter("frame",cam.basis)
	_back.set_shader_parameter("lens",Vector2(Vector2(span).aspect(),1.) * aperture)
	_back.set_shader_parameter("origin",origin)
	_back.set_shader_parameter("clock",clock)
	_back.set_shader_parameter("eye",cam.position)
	_back.set_shader_parameter("quality",float(quality))
	_resolve.set_shader_parameter("closeup",1.-smoothstep(6.,18.,cam.position.distance_to(pivot)))
	_sky.render_target_update_mode = UPDATE_ONCE
	render_target_update_mode = UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(_sleep):
		RenderingServer.frame_post_draw.connect(_sleep,CONNECT_ONE_SHOT)

func _sleep():
	# UPDATE_ONCE is consumed on the render thread. Reflect that state on
	# both scene nodes as soon as their textures have been produced.
	render_target_update_mode = UPDATE_DISABLED
	_sky.render_target_update_mode = UPDATE_DISABLED

const RESOLVE = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;
uniform sampler2D scenery : filter_linear, repeat_disable;
uniform float closeup;
void vertex(){
 POSITION=vec4(VERTEX.xy,.000001,1.);
}
void fragment(){
 vec2 p=SCREEN_UV;
 vec2 px=mix(.41,.97,closeup)/vec2(textureSize(scenery,0));
 vec2 axis=vec2(-px.x,px.y);
 vec3 c=texture(scenery,p).rgb*.24;
 c+=.19*(texture(scenery,p+px).rgb+texture(scenery,p-px).rgb+
    texture(scenery,p+axis).rgb+texture(scenery,p-axis).rgb);
 c*=1.-.11*dot(p-.5,p-.5);
 c=(c-.43)*1.055+.43;
 float l=dot(c,vec3(.21,.72,.07));
 c=mix(vec3(l),c,1.06)+vec3(.018,.006,-.015)*smoothstep(.65,.99,l);
 ALBEDO=OUTPUT_IS_SRGB?c:pow(max(c,vec3(0.)),vec3(2.2));
}
"""

const CLOUDS = """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Replay is drawn directly to the canvas. These colours are display
// values, independent of the live sky's exposure and history buffers.
uniform sampler3D field : filter_linear, repeat_enable;
uniform mat3 frame;
uniform vec2 lens;
uniform vec3 eye;
uniform vec3 key;
uniform float night;
uniform float clock;
uniform float ridge;
uniform float quality;

vec3 noiseAt(vec3 p){return textureLod(field,p,0.).rgb;}

// The equal-area map stays continuous through a roll. Integrate each
// star over the ray footprint so the small ones fade instead of popping.
vec3 stars(vec2 uv,float scale,float pixel){
 vec2 p=uv*scale;
 vec3 h=fract(floor(p).xyx*vec3(.1031,.103,.0973));
 h+=dot(h,h.yzx+33.33);
 h=fract((h.xxy+h.yzz)*h.zyx);
 vec2 delta=fract(p)-.18-.64*h.xy;
 float size=scale*(.00024+.00059*h.z*h.z);
 float blur=min(.13,.37*scale*pixel);
 float area=size*size+blur*blur;
 float x=dot(delta,delta)/area;
 float light=(exp(-.61*x)+.043*exp(-.068*x))*size*size/area;
 return mix(vec3(.44,.69,1.),vec3(1.,.81,.63),h.x)*light*smoothstep(.69,1.,fract(h.y*21.2));
}

vec3 heavens(vec3 d,vec3 sun,float pixel,float angle,vec3 horizon,vec2 drift){
 float h=max(0.,d.y);
 vec3 high=mix(vec3(.065,.218,.47),vec3(.014,.021,.078),night);
 vec3 blue=mix(vec3(.24,.54,.86),vec3(.068,.085,.216),night);
 vec3 sky=mix(high,blue,exp(-2.12*h));
 sky=mix(sky,horizon,exp(-9.5*h));
 if(night>.5){
   vec3 dust=noiseAt(d*.84+.13);
   vec3 knots=noiseAt(d*3.73+dust.brg*.15);
   float belt=dot(d,normalize(vec3(.48,.79,.37)))+.13*(dust.x-.5);
   float veil=exp(-29.*belt*belt)*(.32+.68*knots.x);
   float rift=belt+.062*(knots.y-.5);
   vec3 galaxy=mix(vec3(.038,.071,.164),vec3(.19,.116,.204),dust.z);
   vec2 polar=d.xz*inversesqrt(1.+h);
   vec3 points=stars(polar+1.03,38.,pixel)+.56*stars(polar+2.31,87.,pixel);
   sky+=(galaxy*veil*(1.-.81*exp(-692.*rift*rift))+points*(.76+.44*veil))
     *smoothstep(.035,.21,h)*smoothstep(.071,.26,angle);
   float radius=.057;
   float edge=max(0.,angle-radius);
   vec3 silver=vec3(.55,.69,1.);
   sky+=silver*(.13*exp(-4.7*edge)+.16*exp(-17.*edge)+.18*exp(-104.*edge));
   if(angle<radius+2.*pixel){
     vec3 local=(d-sun)/radius;
     float limb=sqrt(max(0.,1.-dot(local,local)));
     vec3 sphere=local-limb*sun;
     vec3 sea=noiseAt(sphere*.42+.35);
     vec3 stone=noiseAt(sphere*1.74+.11*sea.gbr);
     float maria=smoothstep(.39,.64,sea.x+.34*(stone.y-.5));
     vec3 moon=mix(vec3(.59,.67,.8),vec3(.97,.973,1.),maria);
     moon*=.81+.15*limb+.1*stone.r;
     sky=mix(sky,moon,1.-smoothstep(radius-pixel,radius+pixel,angle));
   }
 }else{
   sky+=vec3(.77,.54,.29)*(.41*exp(-2.9*angle)+.74*exp(-11.*angle));
   sky+=vec3(.92,.81,.61)*(.33*exp(-54.*angle)+1.-smoothstep(.008,.012+pixel,angle));
 }
 // High, sheared ice plumes. Use a real plane with a long horizon fade
 // rather than offsetting the noise by a fraction of the camera turn.
 if(h>.022&&eye.y<10600.){
   vec2 q=(eye.xz+drift*1.8+d.xz*((10600.-eye.y)/h))*.000018;
   vec3 a=noiseAt(vec3(q,.53));
   q.y+=q.x*.16+.13*(a.x-.5);
   vec3 b=noiseAt(vec3(q*vec2(1.47,8.51),.13));
   float detail=noiseAt(vec3(q*vec2(4.,24.)+b.r*.045,.76)).g;
   float plume=smoothstep(.69,1.17,.77*a.r+.26*a.b+.38*b.r+.17*detail);
   float opacity=plume*smoothstep(.025,.26,h)*smoothstep(.044,.135,angle);
   vec3 ice=mix(vec3(.94,.958,.998),vec3(.36,.405,.607),night);
   sky=mix(sky,ice,opacity*mix(.58,.32,night));
 }
 return mix(horizon,sky,smoothstep(0.,.046,h));
}

vec3 surface(vec3 d,vec3 sun,vec3 horizon,float down){
 vec2 p=eye.xz+d.xz*(max(3.,eye.y)/max(.012,down));
 vec3 wave=noiseAt(vec3(p*vec2(.00042,.00163),clock*.006));
 float gleam=max(0.,dot(reflect(d,vec3(0.,1.,0.)),sun));
 vec3 water=mix(vec3(.028,.186,.315),vec3(.014,.032,.094),night);
 water+=mix(vec3(.094,.155,.18),vec3(.009,.024,.046),night)*wave.r;
 water+=mix(vec3(1.,.83,.61),vec3(.48,.62,1.),night)*
   (.19*pow(gleam,34.)+pow(gleam,224.)*smoothstep(.34,.86,wave.g+.18*wave.r));
 return mix(horizon,water,1.-exp(-5.*down));
}

// Distant silhouettes use different world-space depths. The nearer
// ridgeline crosses the far one as the recording turns into the valley.
vec3 peaks(vec3 sky,vec3 d,vec3 horizon){
 for(int i=2;i>=0;i--){
   float layer=float(i),range=4900.+5350.*layer;
   vec2 q=(eye.xz+d.xz*range)*.000071;
   vec3 mass=noiseAt(vec3(q,.24+.21*layer));
   vec3 rock=noiseAt(vec3(4.2*q+.12*mass.rg,.28));
   float crest=450.+layer*570.+1990.*smoothstep(.23,.88,.72*mass.r+.54*mass.g+.22*rock.r-.18);
   float depth=crest-eye.y-d.y*range;
   vec3 rockColor=mix(vec3(.13,.238,.36),vec3(.037,.05,.12),night);
   rockColor+=vec3(.08,.088,.135)*rock.g*(1.-.6*night);
   vec3 colour=mix(rockColor,horizon,.08+.24*layer);
   sky=mix(sky,colour,smoothstep(-19.,29.,depth)*(1.-smoothstep(.24,.53,abs(d.y))));
 }
 return sky;
}

// Read the same pre-lit, eroded cloud banks as the original sortie.
// This pass reads no live camera history. Distance samples grow gradually
// instead of changing size when an orbit crosses the far end of the deck.
uniform sampler3D banks : filter_linear, repeat_enable;
uniform vec3 origin;
vec4 bank(vec3 p){
 return textureLod(banks,vec3(p.xz/26000.+.5,(p.y-720.)/5700.),0.);
}
float billow(vec4 a){return dot(a-.49,vec4(.24,.43,.305,.112));}
vec3 clouds(vec3 sky,vec3 d,vec3 sun,float mu,vec3 horizon,vec2 drift,float jitter){
 vec3 eyeAir=eye+origin+vec3(clock*9.,0.,clock*2.);
 float dy=abs(d.y)<.0001?.0001:d.y;
 vec2 cuts=(vec2(727.,6410.)-eyeAir.y)/dy;
 float t=max(260.,min(cuts.x,cuts.y)),end=min(18400.,max(cuts.x,cuts.y));
 if(end<=t)return sky;
 vec3 shade=mix(vec3(.13,.234,.396),vec3(.029,.032,.12),night);
 vec3 lit=mix(vec3(.988,.925,.835),vec3(.385,.482,.76),night);
 vec3 edge=mix(vec3(1.,.831,.651),vec3(.595,.619,.95),night);
 float glow=pow(mu,13.);
 float budget=2.58-.69*quality;
 vec3 accum=vec3(0.);
 float trans=1.;
 for(int i=0;i<59;i++){
   if(t>=end||trans<.009)break;
   float stride=budget*(65.+t*.039);
   vec3 p=eyeAir+d*(t+stride*jitter);
   vec4 f=bank(p);
   float threshold=.228+.12*ridge;
   if(f.r<threshold-.08){t+=stride;continue;}
   stride*=.72;
   p=eyeAir+d*(t+stride*jitter);
   f=bank(p);
   t+=stride;
   float fine=1.-smoothstep(2840.,12400.,t);
   vec3 flow=vec3(-.03,clock*.001,0.);
   vec4 n=textureLod(field,p/1440.+flow,0.);
   float rough=billow(n);
   if(fine>0.){
     vec4 sub=textureLod(field,p.zxy/358.+(n.arg-.5)*.092+clock*.001,0.);
     rough+=dot(sub-.49,vec4(.044,.129,.065,.07))*fine;
   }
   rough*=.43+.57*fine;
   float shell=f.r-threshold;
   float mass=shell+min(rough,.045+.8*max(0.,shell+.045));
   if(mass<.001)continue;
   float thickness=smoothstep(0.,.44,mass);
   float alpha=1.-exp(-thickness*.016*stride);
   alpha*=smoothstep(260.,1140.,t)*(1.-smoothstep(14900.,18400.,t));
   float local=billow(textureLod(field,(p+sun*86.)/1440.+flow,0.));
   float rim=clamp((rough-local)*1.36,-.35,.41)*fine;
   float sunward=clamp(f.g+rough*.26+rim*.68-.065,0.,1.);
   float top=sunward*sunward*(.63+.37*sunward);
   float opening=1.-smoothstep(.038,.44,mass);
   vec3 base=shade*(.66+.56*f.b+.34*f.a+.28*rim);
   vec3 colour=mix(base,lit,.19*f.b+.79*top);
   colour+=edge*(top*(.13+.32*glow)*opening+.07*f.a*max(0.,rim));
   float air=smoothstep(2100.,18700.,t);
   colour=mix(colour,horizon,.72*air);
   accum+=trans*alpha*colour;
   trans*=1.-alpha;
 }
 return accum+trans*sky;
}

void fragment(){
 vec2 uv=vec2(UV.x,1.-UV.y)*2.-1.;
 vec3 d=normalize(frame*vec3(uv*lens,-1.)),sun=normalize(key);
 float pixel=max(.0001,max(length(dFdx(d)),length(dFdy(d))));
 float angle=length(d-sun),mu=clamp(dot(d,sun),0.,1.);
 vec2 drift=clock*vec2(10.7,-6.1);
 vec3 horizon=mix(vec3(.76,.824,.91),vec3(.248,.281,.454),night);
 horizon+=mix(vec3(.224,.103,.025),vec3(.092,.068,.096),night)*pow(mu,4.);
 vec3 colour=d.y>0.?heavens(d,sun,pixel,angle,horizon,drift):surface(d,sun,horizon,-d.y);
 if(ridge>.5&&abs(d.y)<.53)colour=peaks(colour,d,horizon);
 float noise=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
 colour=clouds(colour,d,sun,mu,horizon,drift,.29+.42*noise);
 colour*=1.-.119*smoothstep(.45,1.42,length(uv));
 COLOR=vec4(clamp(colour+(noise-.5)/255.,0.,1.),1.);
}
"""
