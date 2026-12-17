extends RefCounted
## Native model factory. Positions and effects use metres, +Y up, -Z forward.
## GLB meshes share materials. Only the transform rig is unique to each unit.

const AIRFRAMES := [
	preload("res://assets/units/flanker.glb"),
	preload("res://assets/units/hornet.glb"),
	preload("res://assets/units/tomcat.glb"),
	preload("res://assets/units/rafale.glb"),
	preload("res://assets/units/felon.glb"),
	preload("res://assets/units/raptor.glb")
]
const PILOTS := [
	preload("res://assets/units/wing_red.glb"),
	preload("res://assets/units/wing_gold.glb")
]
const CARDS := [preload("res://assets/ui/reimu-flight.png"),preload("res://assets/ui/marisa-flight.png")]
const POD_HEIGHT := [2.31, 2.28, 2.05, 2.26, 2.28, 2.17]
const POD_DEPTH := [1.65, 1.54, 1.88, 1.60, 1.66, 1.58]
# Authored local sockets. W is the exhaust radius.
const PORTS := [
	Vector4(1.193,-.178,8.93,.476), Vector4(.49,-.02,8.21,.264),
	Vector4(1.475,-.44,9.04,.507), Vector4(.789,-.05,6.69,.361),
	Vector4(1.48,-.07,9.06,.41), Vector4(1.05,-.07,7.85,.35)
]
const TIPS := [
	Vector3(7.32,.46,5.86), Vector3(6.73,-.032,3.72),
	Vector3(5.90,-.01,7.49), Vector3(5.46,-.464,5.10),
	Vector3(7.46,.034,4.96), Vector3(6.72,-.398,3.77)
]
static var _materials := {}
static var _meshes := {}
static var _shaders := {}

class Unit extends Node3D:
	var pilot := false
	var index := 0
	var time := 0.0
	var thrust := 0.0
	var turn := 0.0
	var docked := false
	var seal := 0.0
	var wings: Array[Node3D] = []
	var flames: Array[Node3D] = []
	var flare: Array[Node3D] = []
	var beacons: Array[ShaderMaterial] = []
	var rig: Skeleton3D
	var joints := {}
	var face := []
	var body: Node3D
	var broom: Node3D
	var bubble: MeshInstance3D
	var glyph: Node3D
	var grip: Vector3
	var cast := 0.0
	var spell:=0.
	var casting := false
	var actor_pose
	var finish_fx
	var reflection
	var wear
	var context:Dictionary={}


static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]


static func _part(parent: Node3D, shape: Mesh, material: Material, location: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = location
	parent.add_child(node)
	return node


static func pod_position(index: int) -> Vector3:
	var i := posmod(index, AIRFRAMES.size())
	return Vector3(0.0,POD_HEIGHT[i],POD_DEPTH[i])


## The F-14's vapour trail and navigation light share the moving wingtip.
static func wingtip(jet: Node3D, side: int) -> Vector3:
	var u := jet as Unit
	var local: Vector3 = TIPS[u.index]
	local.x *= side
	for hinge in u.wings:
		if signf(hinge.position.x)==side:
			return hinge.transform*(local-hinge.position)
	return local


static func _air_paint(index: int, team: int, original: StandardMaterial3D, distant: bool) -> Material:
	var key := "%d_%d_%s" % [index,team,original.resource_name]
	if _materials.has(key):
		return _materials[key]
	if distant:
		var far := StandardMaterial3D.new()
		far.albedo_color = [Color("778699"),Color("71869b"),Color("545663")][team]
		far.cull_mode = BaseMaterial3D.CULL_DISABLED
		far.roughness = .69
		_materials[key] = far
	elif original.resource_name == "Crown":
		var paint := ShaderMaterial.new()
		paint.shader = _shader("crown", CROWN)
		paint.set_shader_parameter("felon",float(index==4))
		_materials[key] = paint
	else:
		var paint := original.duplicate() as StandardMaterial3D
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if original.resource_name == "Glass":
			paint.rim_enabled = true
			paint.rim = .46
			paint.rim_tint = .42
		elif paint.albedo_texture:
			paint.albedo_color *= [Color("cad7e6"),Color("a1c5ee"),Color("ad8c87")][team] if index!=0 else [Color("edf6ff"),Color("b6d7f6"),Color("c09d96")][team]
		_materials[key] = paint
	return _materials[key]


# Metallic midnight camouflage, bevel-sized panel joints, gold piping and
# chevrons are projected onto the two originally untextured ace meshes.
const CROWN := """
shader_type spatial;
render_mode cull_disabled;
uniform float felon;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec3 q = local;
	float edge = abs(q.x);
	vec2 st = vec2(edge, q.z-edge*.82);
	vec2 cell = st*vec2(.93,1.28);
	cell.y += .42*mod(floor(cell.x),2.);
	float patch = sin(1.72*floor(st.y)+3.14*floor(st.x*1.7));
	vec2 seam = abs(fract(cell+.5)-.5);
	vec2 feather = max(fwidth(cell),vec2(.001));
	float joint = min(smoothstep(.0, .012+feather.x, seam.x),smoothstep(.0, .012+feather.y, seam.y));
	vec3 paint = mix(vec3(.018,.026,.048),vec3(.094,.128,.17),.38+.17*patch)*(.58+.42*joint);
	float red = 1.-smoothstep(.11,.16,abs(edge-4.98));
	vec3 gold = vec3(.94,.53,.12);
	paint = mix(paint, vec3(.68,.012,.028), red);
	float stripe = min(abs(edge-4.58),abs(edge-5.22));
	paint = mix(paint, gold, 1.-smoothstep(.036,.081,stripe));
	float chevron = abs(abs(st.y+1.63-.47*abs(edge-3.38))-.129);
	paint = mix(paint, gold*.78, (1.-smoothstep(.024,.068,chevron))*(1.-smoothstep(.71,1.14,abs(edge-3.38))));
	if(q.y>1.12 && edge>1.1) {
		float cap = mix(2.84,2.54,felon)-q.y;
		paint = cap<.14 ? gold : cap<.25 ? vec3(.62,.024,.051) : vec3(.017,.021,.035);
		float h = q.y-mix(1.43,1.38,felon);
		float badge = abs(q.z-mix(5.54,6.97,felon)-.49*h);
		float peak = min(.63,max(.63-1.7*badge, .04+1.01*badge));
		if (h>.03 && h<peak && badge<.31+.22*h) {
			paint = gold;
			if (abs(h-.19)+badge<.076) paint=vec3(.69,.013,.025);
		}
		if (h>-.082 && h<-.018 && badge<.325) paint=gold;
	}
	float along = (q.z+mix(5.12,5.86,felon))/mix(1.67,1.38,felon);
	float rim = max(length(vec2(edge/.46,along))-1.,(mix(.58,1.018,felon)+.073*along-q.y)*2.7);
	float glass = 1.-smoothstep(-.09,.0,rim);
	float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	paint = mix(paint, vec3(.12,.25,.37)+fresnel*vec3(.87,.58,.19),glass);
	ALBEDO = paint;
	ROUGHNESS = mix(.43,.16,glass);
	METALLIC = .52;
	EMISSION = paint*(.09+glass*.22)+.16*fresnel*vec3(.31,.51,.79);
}
"""

const FlightDetail = preload("res://hangar/flight_detail.gd")
const EXHAUST := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 tint : source_color;
varying float along;
void vertex(){
	along = clamp(VERTEX.y+.5,0.,1.);
	float wave = sin(8.*TIME+VERTEX.x*2.+VERTEX.z*5.);
	VERTEX.xz *= 1.+.047*wave+.094*cos(16.*along);
}
void fragment(){
	float q=along;
	float core=pow(.5+.5*cos(17.0*q-TIME*3.),5.);
	vec3 light=mix(tint,vec3(1.,.58,.19),(.55+.18*core)*(1.-q));
	ALBEDO=light*.73;
	ALPHA=(1.-smoothstep(.03,1.,q))*(.27+.23*core);
}
"""

const GLOW := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 tint : source_color;
uniform float brightness=1.;
uniform float beacon=-1.;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.),
	vec4(INV_VIEW_MATRIX[1].xyz*length(MODEL_MATRIX[1].xyz),0.),
	INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.-1.;
	if(beacon>=0.){
		// The wing lamp uses the same six radial stops as the original
		// additive sprite, with a separate depth-tested coloured lens.
		float r=length(p);
		float intensity=1.-.06*clamp(r/.07,0.,1.)
			-.31*clamp((r-.07)/.1,0.,1.)-.36*clamp((r-.17)/.14,0.,1.)
			-.189*clamp((r-.31)/.29,0.,1.)-.081*clamp((r-.6)/.4,0.,1.);
		ALBEDO=tint;
		ALPHA=1.45*beacon*max(0.,intensity);
	}else{
		float glow=pow(max(1.-length(p),0.),3.);
		float streak=pow(max(1.-length(p*vec2(.87,14.)),0.),2.);
		ALBEDO=tint+vec3(.35,.15,.04)*glow;
		ALPHA=(glow*.21+streak*.055)*brightness;
	}
}
"""


static func _glow(key: String, tint: Color, flame := false) -> Material:
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = _shader("fire",EXHAUST) if flame else _shader("glow",GLOW)
		mat.set_shader_parameter("tint",tint)
		_materials[key] = mat
	return _materials[key]


static func make_jet(index: int, team: int) -> Node3D:
	var i := posmod(index, AIRFRAMES.size())
	var u := Unit.new()
	u.index = i
	u.name = ["Su35","FA18F","F14","Rafale","Su57","F22"][i]
	var model: Node3D = AIRFRAMES[i].instantiate()
	u.add_child(model)
	var lod := 450.0 if team == 0 else 285.0
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var distant := part.name == &"Silhouette"
		if distant:
			part.visibility_range_begin = lod
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			part.visibility_range_end = lod
		for s in range(part.mesh.get_surface_count()):
			part.set_surface_override_material(s, _air_paint(i,team,part.mesh.surface_get_material(s),distant))
		if part.name in [&"Port",&"Starboard"]:
			u.wings.append(part)
	if not _meshes.has("exhaust"):
		var cone := CylinderMesh.new()
		cone.top_radius = .13
		cone.bottom_radius = 1.
		cone.height = 1.
		cone.radial_segments = 16
		cone.rings = 14
		_meshes.exhaust = cone
		_meshes.glow = QuadMesh.new()
	var port: Vector4 = PORTS[i]
	var tint: Color = [Color("f76b28"),Color("ffab64"),Color("ff6939")][team]
	if i==4 and team==2:
		tint = Color("ac76ff")
	for side in [-1,1]:
		var mount := Vector3(port.x*side,port.y,port.z)
		if team<2:
			u.flames.append(FlightDetail.jet_art(u,mount,port.w))
		else:
			var jet := _part(u,_meshes.exhaust,_glow("hot"+str(i)+str(team), tint, true), mount)
			jet.rotation.x = PI/2.
			jet.visibility_range_end = lod*2.
			u.flames.append(jet)
		var flare := _part(u,_meshes.glow,_glow("flare"+str(i)+str(team),tint),mount+Vector3.BACK*.24)
		if team<2:
			flare.material_override = flare.material_override.duplicate()
		flare.visibility_range_end = lod*3.
		u.flare.append(flare)
		var tip: Vector3 = TIPS[i]
		var wing: Node3D = u
		tip.x *= side
		for hinge in u.wings:
			if signf(hinge.position.x)==side:
				wing = hinge
				tip -= hinge.position
		var color:=Color("4dffdd") if side>0 else Color("ff3c29")
		var bulb:=_glow("nav"+str(side),color)
		var lamp:=_part(wing,_meshes.glow,bulb,tip)
		if team==0:
			var lens_key:="wing_lens"+str(side)
			if not _materials.has(lens_key):
				var lens:=StandardMaterial3D.new()
				lens.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				lens.albedo_color=color
				_materials[lens_key]=lens
			if not _meshes.has("lens"):
				var shape:=SphereMesh.new()
				shape.radius=1.
				shape.height=2.
				shape.radial_segments=12
				shape.rings=6
				_meshes.lens=shape
			var glass:=_part(wing,_meshes.lens,_materials[lens_key],tip)
			glass.scale=Vector3(.06,.037,.117)
			glass.visibility_range_end=240.
			var beacon:=bulb.duplicate() as ShaderMaterial
			u.beacons.append(beacon)
			lamp.material_override=beacon
			lamp.scale=Vector3.ONE*.83
		else:
			bulb.set_shader_parameter("brightness",4.)
			lamp.scale=Vector3.ONE*.82
		lamp.visibility_range_end = 240.
	animate_unit(u,0.,0.,false)
	return u


static func _jet_pose(u: Unit) -> void:
	var port: Vector4 = PORTS[u.index]
	var pulse := 1.+.038*sin(u.time*83.)+.032*sin(u.time*61.)
	if not u.beacons.is_empty():
		var brightness:=.51+.31*pow(maxf(0.,sin(u.time*5.)),8.)
		for light in u.beacons: light.set_shader_parameter("beacon",brightness)
	var length := port.w * (2.15+7.65*u.thrust)*pulse
	for nozzle in u.flames:
		if not (nozzle is MeshInstance3D):
			FlightDetail.ignite(nozzle,u.time+(.473 if nozzle.position.x>0 else 0.),u.thrust)
			continue
		nozzle.scale = Vector3(port.w,length,port.w)
		nozzle.position.z = port.z + length*.5 - .13
	var detailed := not u.flames.is_empty() and not (u.flames[0] is MeshInstance3D)
	for spot in u.flare:
		if detailed:
			spot.material_override.set_shader_parameter("tint",Color("ff6e2a").lerp(Color("578fff"),u.thrust))
		spot.scale = Vector3.ONE*port.w*(5.8+4.1*u.thrust)*pulse
	for wing in u.wings:
		wing.rotation.y = signf(wing.position.x)*(.39-.38*u.thrust)
		if wing.has_meta("crystal_anchor"):
			wing.get_meta("crystal_anchor").rotation.y = -wing.rotation.y
		if wing.has_meta("astral_anchor"):
			wing.get_meta("astral_anchor").rotation.y = -wing.rotation.y


static func set_docked(pilot: Node3D, docked: bool) -> void:
	var u := pilot as Unit
	if u and u.pilot:
		u.docked = docked


static func set_casting(pilot: Node3D, casting: bool) -> void:
	var u := pilot as Unit
	if u and u.pilot:
		u.casting = casting


static func animate_unit(unit: Node3D, dt: float, bank: float, boost: bool, throttle:float=-1.) -> void:
	var u := unit as Unit
	if not u:
		return
	u.time += dt
	u.thrust = throttle if throttle>=0. else lerpf(u.thrust,float(boost),1.-exp(-6.*dt))
	u.turn = lerpf(u.turn,clampf(bank,-1.2,1.2),1.-exp(-9.*dt))
	if not u.pilot:
		_jet_pose(u)
		return
	u.seal = lerpf(u.seal,float(u.docked),1.-exp(-10.*dt))
	u.cast = lerpf(u.cast,float(u.casting and not u.docked),1.-exp(-10.*dt))
	var state={"active":false,"human":true,"pair":true,"travel":u.thrust,"bank":u.turn,"fire":u.cast,"unfold":1.}
	state.merge(u.context,true)
	pose_pilot(u,dt,state)
	_pod(u)

static func pose_pilot(u: Unit,dt:float,frame:Dictionary):
	var open:float=frame.unfold
	u.body.visible=open>.001
	if u.broom: u.broom.visible=u.body.visible and frame.get("rest",0.)<.5
	u.cast=frame.fire
	u.spell=frame.get("magic",0.)
	if not u.body.visible:
		u.finish_fx.update(u,dt,frame)
		return
	u.body.scale=Vector3.ONE
	if u.broom: u.broom.scale=Vector3.ONE
	u.actor_pose.apply(u,dt,frame)
	u.finish_fx.update(u,dt,frame)
	u.body.scale*=open
	u.body.position*=open
	if u.broom:
		u.broom.flutter(u.time,.7*frame.travel+.3*frame.get("boost",0.))
		u.broom.position*=open
		u.broom.scale=Vector3.ONE*open

const POD := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color;
uniform float strength = 1.;
void fragment(){
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	float line=.5+.5*sin(UV.y*131.-TIME*3.);
	float rim=pow(max(line,0.),19.);
	float longitude=smoothstep(.994,1.,cos(UV.x*50.265+TIME*1.6));
	float band=1.-smoothstep(.001,.0028,abs(abs(UV.y-.50)-.24));
	vec3 glow=mix(tint,vec3(.83,.95,1.),rim*.29+edge*.83);
	ALBEDO=glow*1.28;
	ALPHA=strength*(.015+edge*.52+rim*.042+band*.54+longitude*.079);
}
"""
const SEAL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color;
float stroke(float x,float w){
	float d=max(fwidth(x),.0001);
	return 1.-smoothstep(w,w+d,abs(x));
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float a=atan(p.y,p.x)+TIME*.4;
	float b=a+TIME*-.63;
	float ticks=step(.5,cos(48.*b))*stroke(r-.82,.024);
	float marks=step(.95,cos(8.*b))*stroke(r-.805,.094);
	float thin=stroke(r-.96,.007)+stroke(r-.89,.005)+stroke(r-.713,.01);
	float star=stroke(r*cos(mod(a,1.5708)-.7854)-.49,.009)+stroke(r*cos(mod(a+.7854,1.5708)-.7854)-.49,.009);
	float diamonds=stroke(abs(sin(b*4.))*.18+abs(r-.81)-.084,.009);
	ALBEDO=mix(tint,vec3(1.,.98,.76),.4*thin+.5*marks)*1.7;
	ALPHA=clamp(ticks+thin+star+marks+diamonds,0.,1.);
}
"""


static func _orb_material(key: String, index: int, source: String) -> ShaderMaterial:
	var id := key+str(index)
	if not _materials.has(id):
		var mat := ShaderMaterial.new()
		mat.shader = _shader(key,source)
		mat.set_shader_parameter("tint", Color("ff5173") if index==0 else Color("ffbd3d"))
		_materials[id] = mat
	return _materials[id]


static func make_pilot(index: int) -> Node3D:
	var u := Unit.new()
	u.index = posmod(index, 2)
	u.pilot = true
	u.actor_pose=preload("res://pose/gesture.gd").new()
	u.finish_fx=preload("res://finish/pilot.gd").new()
	u.name = "Reimu" if u.index==0 else "Marisa"
	u.body = PILOTS[u.index].instantiate()
	u.add_child(u.body)
	u.rig = u.body.find_children("*","Skeleton3D",true,false)[0]
	for i in range(u.rig.get_bone_count()):
		var bone := u.rig.get_bone_name(i)
		u.joints[bone] = i
	# Keep the CC0 skeleton for camera, hand, spell and replay anchors.
	# The public edition draws the partner from the flight illustration.
	for part in u.body.find_children("*","MeshInstance3D",true,false):
		part.free()
	var card:=Sprite3D.new()
	card.name="FlightArt"
	card.texture=CARDS[u.index]
	card.pixel_size=2.12/float(card.texture.get_height())
	card.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	card.alpha_cut=SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	card.alpha_scissor_threshold=.26
	card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card.position.y=.06
	u.body.add_child(card)
	if u.index==1:
		u.broom=preload("res://duet/besom.gd").new()
		u.add_child(u.broom)
		for part in u.broom.get_children():part.hide()
	if not _meshes.has("bubble"):
		var shape := SphereMesh.new()
		shape.radius = 1.
		shape.height = 2.
		_meshes.bubble = shape
		var seal := PlaneMesh.new()
		seal.size = Vector2(2.,2.)
		_meshes.seal = seal
	u.bubble = _part(u,_meshes.bubble,_orb_material("pod",u.index,POD).duplicate(),Vector3.ZERO)
	u.glyph = _part(u,_meshes.seal,_orb_material("glyph",u.index,SEAL),Vector3(0,-.89,0))
	animate_unit(u,0.,0.,false)
	return u


static func _rotate(u: Unit, key: String, pitch: float, yaw: float, roll: float, order: EulerOrder = EULER_ORDER_YXZ) -> void:
	if u.joints.has(key):
		var q := Basis.from_euler(Vector3(pitch,yaw,roll),order).get_rotation_quaternion()
		u.rig.set_bone_pose_rotation(u.joints[key],q)


static func _point_limb(rig: Skeleton3D, bone: int, child: int, direction: Vector3) -> void:
	var frame := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
	var local := frame.transposed()*direction.normalized()
	rig.set_bone_pose_rotation(bone,Quaternion(rig.get_bone_rest(child).origin.normalized(),local.normalized()))


# Solve an elbow with a lateral pole. Targets are expressed in the flight
# frame, so the free hand can aim as the shoulders turn independently.
static func _reach(u: Unit, side: String, target: Vector3, pole: Vector3) -> void:
	var arm: int = u.joints[side+"UpperArm"]
	var elbow: int = u.joints[side+"LowerArm"]
	var glove: int = u.joints[side+"Hand"]
	var start := u.rig.get_bone_global_pose(arm).origin
	var delta := u.body.transform.affine_inverse()*target-start
	var a := u.rig.get_bone_rest(elbow).origin.length()
	var b := u.rig.get_bone_rest(glove).origin.length()
	var reach := clampf(delta.length(),absf(a-b)+.003,(a+b)*.995)
	var axis := delta.normalized()
	var parallel := (a*a-b*b+reach*reach)/(2.*reach)
	var normal := u.body.basis.transposed()*pole
	normal = (normal-axis*normal.dot(axis)).normalized()
	var first := axis*parallel+normal*sqrt(maxf(.0,a*a-parallel*parallel))
	_point_limb(u.rig,arm,elbow,first)
	_point_limb(u.rig,elbow,glove,axis*reach-first)


# Keep the right hand in contact with the handle. Lean only as far as
# necessary, then let the neck counter-rotate to keep her gaze on target.
static func _pod(u: Unit):
	var t := u.time
	var witch := u.index==1
	var pulse := sin(2.7*t)
	u.bubble.visible = u.seal>.018
	u.glyph.visible = u.seal>.018
	if u.bubble.visible:
		u.bubble.material_override.set_shader_parameter("strength",u.seal)
	u.bubble.scale = Vector3(.833,1.11,1.42 if witch else 1.11)*(.8+.2*u.seal)
	u.glyph.scale = Vector3.ONE*(.97+.034*pulse)*maxf(.001,u.seal)
	u.glyph.position.y = -.74 if witch else -.944
	u.glyph.rotation.y = t*.32

# Profile swatches 0..2 vary by partner. Swatches 3..6 share the same
# rival artwork and resolve to material IDs 6..9 on every player aircraft.
const RIVAL_BASE := 6
const SWATCHES := 7
static func material_id(swatch: int, pilot: int) -> int:
	if swatch>=3 and swatch<SWATCHES:return RIVAL_BASE+swatch-3
	return posmod(swatch,3)+posmod(pilot,2)*3

static func finish(liveries: Array, plane: int, pilot: int) -> int:
	var slot := 2*plane+pilot if liveries.size()>=8 else plane
	var base := int(liveries[slot]) if slot>=0 and slot<liveries.size() else 0
	return material_id(base if liveries.size()>=8 else posmod(base,3),pilot)


const _PAINT := preload("res://hangar/livery.gdshader")
const _PANELS := [[13,15],[2,13],[0,1,2,4,5,6,8,10,11,34,35,36],[0,1]]
const _DIMS := [Vector2(7.36,10.7),Vector2(6.83,9.05),Vector2(7.66,9.55),Vector2(5.56,7.725)]


# Tail crest centre, rake and wing chord fit. The outer wings of the F-14
# use their fully deployed rest pose, not the moving vertices in world space.
const _CRESTS := [Vector2(6.22,1.87),Vector2(6.1,1.71),Vector2(8.06,1.54),Vector2(5.77,1.9)]
const _RIVAL_FIT := [Vector4(.58,.193,.48,.276),Vector4(.63,.173,.28,.256),Vector4(.72,.335,.56,.362),Vector4(.66,.228,.62,.374)]
const _DISTANT := preload("res://hangar/insignia_far.gdshader")

static func _insignia(material: ShaderMaterial, frame: int, colour: int) -> void:
	var dims: Vector2=_DIMS[frame]
	var crest: Vector2=_CRESTS[frame]
	material.set_shader_parameter("rival_paint",colour-RIVAL_BASE)
	material.set_shader_parameter("rival_fit",Vector4(dims.x,dims.y,crest.x,crest.y))
	material.set_shader_parameter("rival_fin",_RIVAL_FIT[frame])

static func set_livery(hero: Node3D, index: int) -> void:
	var u := hero as Unit
	if not u or u.pilot or u.index>=4:
		return
	var colour := index if index>=RIVAL_BASE and index<RIVAL_BASE+4 else posmod(index,6)
	if u.get_meta("livery_id",-1)==colour:
		return
	var sheet: Texture2D
	if not u.reflection:
		u.reflection = preload("res://hangar/reflection.gd").new()
		u.add_child(u.reflection)
	u.reflection.refresh()
	if not u.wear:u.wear=preload("res://hangar/airwear.gd").new(u.index)
	u.wear.materials.clear()
	var access: Texture2D = load("res://hangar/livery_access_%d.res"%u.index)
	if colour<RIVAL_BASE and colour%3!=2:
		# Keep only visible paint in memory. ResourceLoader shares the current
		# sheet between the actual aircraft and its mirrored hangar display.
		var style := colour-1 if colour>=3 else colour
		sheet = load("res://hangar/livery_%d_%d.res"%[u.index,style])
	var tint: Vector3 = [Vector3(.88,.919,.954),Vector3(.684,.722,.762),Vector3(.925,.975,.985),Vector3(.714,.747,.806)][u.index]
	var finish_surface: Vector2 = [Vector2(.165,.481),Vector2(.104,.499),Vector2(.119,.487),Vector2(.128,.478)][u.index]
	var panel_detail: Vector2 = [Vector2(.5,.82),Vector2(.41,1.12),Vector2(.45,.46),Vector2(.73,1.21)][u.index]
	for part: MeshInstance3D in u.get_child(0).find_children("*","MeshInstance3D",true,false):
		for i in range(part.mesh.get_surface_count()):
			if part.name==&"Silhouette":
				if colour>=RIVAL_BASE:
					if not part.has_meta("base_ink"):part.set_meta("base_ink",part.get_surface_override_material(i))
					var far:=ShaderMaterial.new()
					far.shader=_DISTANT
					_insignia(far,u.index,colour)
					part.set_surface_override_material(i,far)
				elif part.has_meta("base_ink"):
					part.set_surface_override_material(i,part.get_meta("base_ink"))
				continue
			var base := part.mesh.surface_get_material(i) as StandardMaterial3D
			if base and base.resource_name=="Glass":
				part.set_surface_override_material(i,u.reflection.canopy(u.index))
				continue
			if not base or not base.resource_name.begins_with("Paint_"):
				continue
			var panel := base.resource_name.get_slice("_",1).to_int()
			if panel not in _PANELS[u.index] or not base.albedo_texture:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = _PAINT
			if colour>=RIVAL_BASE:_insignia(mat,u.index,colour)
			u.wear.bind(mat)
			mat.set_shader_parameter("paint",base.albedo_texture)
			mat.set_shader_parameter("coated",sheet!=null)
			if sheet: mat.set_shader_parameter("sheet",sheet)
			if base.normal_texture:
				mat.set_shader_parameter("tangent_map",base.normal_texture)
				mat.set_shader_parameter("normal_gain",1.12 if u.index==3 else .86)
			u.reflection.materials.append(mat)
			mat.set_shader_parameter("relief",preload("res://hangar/livery_rivets.res"))
			mat.set_shader_parameter("access",access)
			mat.set_shader_parameter("pivot",part.position)
			mat.set_shader_parameter("hinge",part in u.wings)
			mat.set_shader_parameter("finish_tint",tint)
			mat.set_shader_parameter("finish_surface",finish_surface)
			mat.set_shader_parameter("panel",panel_detail)
			part.set_surface_override_material(i,mat)
	u.set_meta("livery_id",colour)


static func park(jet: Node3D, idle: bool) -> void:
	var u := jet as Unit
	for part in u.flames+u.flare:
		part.visible = not idle

## Observation deck idle. Both rigs retain animated bows, strands and sleeves
## from animate_unit, but the legs and feet are planted instead of flying.
