extends RefCounted
## Original Sky Duet crystal ornaments, baked once into native mesh resources.
## Only the left and right outer ornaments change visibility with gameplay.
const OUTFIT := [
	preload("res://hangar/flight_detail_detail0.res"),
	preload("res://hangar/flight_detail_detail1.res"),
	preload("res://hangar/flight_detail_detail2.res"),
	preload("res://hangar/flight_detail_detail3.res")
]
const STATIONS := [
	Vector4(6.08,.468,4.19,1.05), Vector4(5.72,.01,2.61,1.),
	Vector4(4.71,-.021,5.48,1.), Vector4(4.82,-.48,3.66,.94)
]
const PAINT := """
shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec3 enamel=pow(COLOR.rgb,vec3(2.2));
	ALBEDO=enamel;
	METALLIC=.47;
	ROUGHNESS=.44;
	EMISSION=enamel*(.125+UV.x*2.35);
}
"""
static var material: ShaderMaterial

static func _piece(root: Node3D, shape: Mesh) -> MeshInstance3D:
	if not material:
		material = ShaderMaterial.new()
		material.shader = Shader.new()
		material.shader.code = PAINT
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = material
	piece.visibility_range_end = 420.
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(piece)
	return piece

static func attach(hero: Node3D,plane_id: int) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var index := posmod(plane_id,4)
	var detail:Mesh=OUTFIT[index]
	if hero.has_meta("astral_pair") and index in [0,3]:
		detail=load("res://magic/ordnance/inlay_%d.res"%index)
	_piece(hero,detail)
	var mount: Vector4 = STATIONS[index]
	for side in [-1,1]:
		var anchor := Node3D.new()
		anchor.position = Vector3(side*mount.x,mount.y,mount.z)
		var parent := hero
		if index==2:
			for hinge in hero.wings:
				if signf(hinge.position.x)==side:
					parent = hinge
					anchor.position -= hinge.position
					anchor.rotation.y = -hinge.rotation.y
					hinge.set_meta("crystal_anchor",anchor)
					break
			_piece(anchor,preload("res://hangar/flight_detail_saddle.res"))
		parent.add_child(anchor)
		var crystal := _piece(anchor,preload("res://hangar/flight_detail_crystal.res"))
		crystal.scale = Vector3.ONE*mount.w
		crystal.position.y = -.592*mount.w
		result.append(crystal)
	return result

## Native versions of the project's jet-face and jet-stream shaders.
const CHAMBER := """
shader_type spatial;
render_mode unshaded,cull_disabled;
// A recessed throat on the existing nozzle disc. Intersect the view ray
// with the lining or the luminous back plane, whichever comes first.
varying vec2 point;
varying vec3 viewRay;

 varying vec3 shell;


uniform float t;
uniform float power;
uniform float idle;
float ridge(float r,float center,float width,float aa){
  float blur=width+aa*.5;
  return (1.-smoothstep(.12,1.,abs(r-center)/blur))*width/blur;
}
vec3 chamber(vec2 p,float r,float aa,float aaBack,vec2 stepIn){
  float detail=1.-smoothstep(.068,.28,aa);
  vec3 ray=normalize(viewRay);
  // The projected section opens a little when the blue plume takes over.
  float rim=.841+.035*power;
  float taper=.168;
  float space=max(0.,rim*rim-dot(p,p));
  float edge=dot(p,stepIn)+rim*taper;
  float delta=edge*edge+space*(dot(stepIn,stepIn)-taper*taper);
  // The rationalized root remains finite for a ray parallel to the wall.
  float depth=min(1.,space/max(.00001,edge+sqrt(max(0.,delta))));
  vec2 hit=p+stepIn*depth;
  vec2 q=p+stepIn;
  float R=length(q);
  float aperture=1.-smoothstep(rim-aa,rim+aa,r);
  float back=1.-smoothstep(rim-taper-aaBack,rim-taper+aaBack,R);

  // Overlapping satin panels. Slip a thin specular line along the high
  // edge of each panel and let the lining pick up reflected incandescent light.
  float panel=20.*atan(hit.y,hit.x+.00001);
  float rib=.5+.5*cos(panel);
  float relief=detail*smoothstep(.45,.65,r);
  float seam=relief*smoothstep(.74,.98,rib);
  float facet=.62+relief*(rib-.5)*.65;
  vec2 sky=normalize(vec2(-.39,.82)-.47*ray.xy);
  float up=.5+.5*dot(sky,p);
  float light=.24+up*up;
  float lip=ridge(r,.975,.023,aa)+.66*ridge(r,rim+.026,.013,aa);
  float bevel=1.-smoothstep(.021,.087,abs(r-.917));
  vec3 steel=mix(vec3(.015,.018,.028),vec3(.31,.354,.42),facet*bevel*light);
  steel+=vec3(.35,.38,.42)*light*(lip+.18*seam)*(1.-.79*seam);
  float slot=detail*smoothstep(.45,.65,length(hit))*rib;
  float bands=.68+.32*cos(depth*17.);
  float pulse=.97+.024*sin(31.*t+R*6.)+.028*sin(16.*t+q.y*9.);
  float ignition=smoothstep(.02,.86,power);
  vec3 outer=mix(vec3(1.03,.096,.011),vec3(.074,.17,1.03),ignition);
  vec3 inner=mix(vec3(1.39,.334,.049),vec3(.083,.49,1.58),ignition);
  vec3 hot=mix(vec3(2.14,.869,.171),vec3(.76,1.55,2.02),ignition);
  float energy=(.17+.71*idle+.25*power)*pulse;
  vec3 liner=vec3(.007,.011,.021)+vec3(.038,.048,.079)*bands*facet;
  float returnLight=(.06+.74*depth*depth)*(.18+.41*slot+.34*bands);
  liner+=energy*outer*(returnLight+.123*slot);

  // Dark interruptions remain between the hot rings. Fade sub-pixel
  // detail separately, so small lights do not shimmer in the formation.
  float sharp=detail*smoothstep(.09,.32,R);
  float a=atan(q.y,q.x+.00001);
  float channel=.5+.5*cos(16.*a+1.8*R);
  float wave=sharp*(cos(7.*a+R*5.-t*2.)+cos(3.*a-R*4.+t*2.6));
  float spoke=sharp*smoothstep(.61,.98,channel);
  float annulus=ridge(R,.526+.008*wave,.053,aaBack);
  float bridge=ridge(R,.43,.223,aaBack);
  float band=ridge(R,.324,.039,aaBack);
  float core=exp(-16.*R*R);
  float breaks=1.-.74*spoke;
  vec3 furnace=outer*(.075+.26*bridge+.16*sharp*channel);
  furnace+=inner*(.39*core+.45*band+1.05*annulus*breaks);
  furnace+=hot*(.98*core*core+.24*band+.176*spoke*bridge+.274*annulus);
  furnace*=1.+.137*wave;
  // A distant opening converges to its average colour, not a dark disk.
  furnace=mix(.42*outer+.28*inner,furnace,1.-smoothstep(.24,.72,aaBack));
  vec3 bore=mix(liner,furnace*energy,back);
  vec3 reflected=energy*outer*ridge(r,rim,.027,aa)*(.24+.31*facet);
  return mix(steel,bore,aperture)+reflected;
}


// The cooler outer panels pick up a broad sky reflection and a much
// smaller trace of the hot rim. Keep the panel pitch fixed to the mesh.
vec3 collar(vec2 p,float aa,float dz){
  float z=shell.x;
  float top=clamp(.51+.49*shell.y,0.,1.);
  float theta=atan(p.y,p.x);
  float detail=1.-smoothstep(.065,.22,aa);
  float band=.5+.5*cos(20.*theta);
  float seam=detail*smoothstep(.74,.98,band);
  float facet=1.-.37*seam+.25*detail*(band-.5);
  float joint=ridge(z,.536,.022,dz)+ridge(z,.067,.012,dz);
  float catchLight=ridge(z,.021,.018,dz)+.57*ridge(z,.576,.021,dz);
  float temper=smoothstep(.048,.39,z);
  vec3 metal=mix(vec3(.107,.082,.076),vec3(.059,.071,.103),temper);
  // Use the scene's horizon tint so the sleeve darkens with the
  // environment and the moving reflection never washes out the rim.
  vec3 sky=vec3(.59,.70,.86);

  float horizon=1.-smoothstep(.015,.37,abs(shell.z-.14));
  metal*=facet*(.36+.98*top);
  metal+=sky*facet*(.064*top+.20*horizon*horizon);
  metal+=vec3(.24,.27,.33)*top*top*(catchLight+.16*detail*band);
  metal*=(1.-.76*joint)*(.22+.78*sky);
  vec3 reflected=mix(vec3(1.,.17,.026),vec3(.175,.4,1.),power);
  float flux=(.077+.23*power)*(.7+.3*idle);
  return metal+reflected*flux*exp(-7.*z)*facet;
}


void vertex(){
  point=VERTEX.xy/.406;
  vec3 n=normalize(mat3(MODEL_MATRIX)*NORMAL);
  vec3 eye=normalize((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD);
  shell=vec3(-VERTEX.z,n.y,reflect(eye,n).y);
  viewRay=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz*mat3(MODELVIEW_MATRIX);
}
void fragment(){
  vec2 p=point;
  float r=length(p);
  float aa=max(.003,fwidth(r));
  vec2 stepIn=.771*viewRay.xy/max(.00001,max(.085*length(viewRay),-viewRay.z));
  float aaBack=max(aa,fwidth(length(p+stepIn)));
  vec3 c;

    float dz=max(.002,fwidth(shell.x));
    if(shell.x>.00001)c=collar(p,aa,dz);
    else

  c=chamber(p,r,aa,aaBack,stepIn);
  ALBEDO=c;
}
"""
const STREAM := """
shader_type spatial;
render_mode unshaded,depth_draw_never,blend_premul_alpha,cull_back;
// Integrate a finite glowing stream inside a closed cylinder. Distances
// are local to the emitter. Front, rear and side views sample one field.
varying vec3 point;
varying vec3 viewRay;
uniform float t;
uniform float power;
uniform float idle;
uniform float reach;
void vertex(){
  VERTEX.z*=reach;
  point=VERTEX;
  viewRay=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz*mat3(MODELVIEW_MATRIX);
}
void fragment(){
  vec3 d=normalize(viewRay);
  float A=max(.000001,dot(d.xy,d.xy));
  float B=dot(point.xy,d.xy);
  float C=dot(point.xy,point.xy)-.7056;
  float edge=(sqrt(max(.0,B*B-A*C))-B)/A;
  float axial=(d.z>.0?reach-point.z:point.z)/max(.000001,abs(d.z));
  float travel=max(.0,min(edge,axial));
  vec3 start=point;
  // Keep small column silhouettes readable as the flame rotates from
  // side-on to a direct rear view, without blowing out the face texture.
  float facing=abs(d.z);
  float side=smoothstep(.09,.53,length(d.xy));
  float blend=smoothstep(.02,.88,power);
  vec3 color=mix(vec3(1.75,.31,.042),vec3(.038,.286,1.31),blend);
  vec3 flame=mix(vec3(2.25,.86,.10),vec3(.067,.87,2.27),blend);
  vec3 tail=mix(vec3(.84,.087,.042),vec3(.207,.055,.91),blend);
  vec3 diamonds=mix(vec3(1.48,.49,.085),vec3(.72,.63,1.76),blend);
  float flow=t*21.5;
  float spacing=11.5+power*21.;
  float phase=.18*sin(9.*t);
  float cap=travel/14.;
  float filterWidth=cap*abs(d.z)*spacing/reach;
  float contrast=1.-smoothstep(1.18,3.9,filterWidth);
  vec3 emitted=vec3(0.);
  float haze=0.;
  for(int i=0;i<14;i++){
    vec3 p=start+d*(cap*(float(i)+.5));
    float f=clamp(p.z/reach,0.,1.);
    float life=1.-f;
    vec2 drift=sin(vec2(3.37,4.31)*p.z-vec2(.71,.82)*flow+vec2(.0,3.07));
    vec2 u=p.xy+drift*(.012+.078*f*f);
    float cell=(.86+.19*f)*f*spacing+phase;
    float lobe=cos(cell);
    float band=.5+.5*lobe*contrast;
    float fall=smoothstep(.04,.34,f);
    // Narrow axial ribbons drift independently of the softer sheath.
    // Interleave two converging bands instead of painting floating dots.
    vec2 waves=sin(vec2(dot(u,vec2(31.,-27.)),dot(u,vec2(24.,34.)))+
      vec2(2.6,4.1)*p.z-flow*vec2(.47,.73));
    float streak=1.+(.23*waves.x+.16*waves.y)*contrast;
    float radius=(.36-.065*f)*(.87+.13*band);
    float r2=dot(u,u)/(radius*radius);
    float r=sqrt(r2);
    float stripe=abs(fract(cell*.15915+.5)-.5);
    float contour=abs(r-1.48*stripe);
    float edgeLight=exp(-28.*contour*contour)*contrast;
    float core=exp(-5.7*r2);
    float body=1.-smoothstep(.37,1.16,r);
    float wide=exp(-.96*r2);
    vec3 warm=mix(color,tail,fall);
    vec3 light=warm*(wide*.37+body*.19)*streak;
    light+=flame*(body*(.24+.31*band)+core*.67)*life;
    light+=diamonds*(.14+fall*.89)*(1.39*edgeLight+1.82*band*band*core)*streak;
    haze+=(1.23*wide+.72*body)*life*streak;
    emitted+=light*life*life;
  }
  float gain=.028+.14*idle+.70*power;
  float depth=travel/(1.+.54*travel*facing);
  // Retain just enough extinction to separate the cool jet from a sunlit
  // cloud. Premultiplied emission is independent of the background loss.
  float opacity=1.-exp(-haze*depth*(.016+.72*power)/14.);
  ALBEDO=emitted*(depth/14.)*gain*mix(.41,1.15,side);
  ALPHA=opacity;
}
"""
static var chamber_shader: Shader
static var stream_shader: Shader

static func jet_art(parent:Node3D,where:Vector3,radius:float) -> Node3D:
	if not chamber_shader:
		chamber_shader=Shader.new()
		chamber_shader.code=CHAMBER
		stream_shader=Shader.new()
		stream_shader.code=STREAM
	var nozzle := Node3D.new()
	parent.add_child(nozzle)
	nozzle.scale=Vector3.ONE*radius/.43
	nozzle.position=where+Vector3.BACK*(-.038 if is_equal_approx(radius,.476) else .011)*radius/.43
	for j in 2:
		var part := MeshInstance3D.new()
		part.mesh=preload("res://hangar/flight_detail_aperture.res") if j==0 else preload("res://hangar/flight_detail_vessel.res")
		var mat := ShaderMaterial.new()
		mat.shader=chamber_shader if j==0 else stream_shader
		mat.set_shader_parameter("idle",1.)
		part.material_override=mat
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end=470. if j==0 else 245.
		if j==1:
			part.position.z=.006
			part.extra_cull_margin=9.
		nozzle.add_child(part)
	return nozzle

static func ignite(nozzle:Node3D,clock:float,power:float):
	var pulse := 1.+.032*sin(clock*29.)+.017*cos(clock*41.)
	for i in 2:
		var mat: ShaderMaterial = nozzle.get_child(i).material_override
		mat.set_shader_parameter("t",clock)
		mat.set_shader_parameter("power",power)
		if i==1:
			mat.set_shader_parameter("reach",(2.19+6.24*power)*pulse)
