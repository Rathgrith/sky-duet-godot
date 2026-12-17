extends Node3D
## Original crew geometry. All pivot measurements are in cockpit coordinates.
const LEGENDS := [
	preload("res://cockpit/legend_flanker.res"), preload("res://cockpit/legend_hornet.res"),
	preload("res://cockpit/legend_tomcat.res"), preload("res://cockpit/legend_rafale.res")
]
const CLOTH := [Color("a2b5d6"),Color("bac3a7"),Color("b4ad8e"),Color("a2a8cd")]
const GARMENT := """
shader_type spatial;
render_mode cull_disabled;
uniform int part;
uniform vec3 dye;
uniform mat3 lever;
uniform float length_m;
uniform float rudder;
uniform float load_g;
void vertex(){
	if(part==1){
		// The UV2 weights preserve the stitched cuff and expand the folds.
		VERTEX.z += UV2.x*(length_m-.36);
	} else if(part==2){
		float w=smoothstep(.061,.209,VERTEX.y);
		VERTEX=mix(VERTEX,lever*VERTEX,w);
		NORMAL=normalize(mix(NORMAL,lever*NORMAL,w));
	} else if(part==3){
		float toe=smoothstep(.42,1.31,-VERTEX.z);
		float travel=-sign(VERTEX.x)*rudder;
		VERTEX.z+=.102*toe*travel;
		VERTEX.y+=(.035*travel-.0032*load_g)*sin(3.14159*toe);
	}
}
void fragment(){
	vec3 ink=pow(COLOR.rgb,vec3(2.18));
	if(part==1 || part==3) ink*=dye;
	ALBEDO=ink;
	ROUGHNESS=clamp(UV.x,.24,.94);
	METALLIC=clamp(UV.y,0.,.75);
	EMISSION=ink*.1;
}
"""
const WATCH := """
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D dial : source_color, filter_linear_mipmap;
uniform float seconds;
varying flat float marker;
varying vec2 disc;
varying vec3 eye;
void vertex(){
	marker=UV2.x;
	if(marker>.5){
		float period=marker>2.5 ? 60. : (marker>1.5 ? 3600. : 43200.);
		float a=6.28318530718*mod(seconds,period)/period;
		vec2 q=VERTEX.xz;
		VERTEX.x=q.x*cos(a)-q.y*sin(a);
		VERTEX.z=q.x*sin(a)+q.y*cos(a);
	}
	disc=VERTEX.xz*vec2(.02,-.02);
	eye=normalize(-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz*mat3(MODELVIEW_MATRIX));
}
void fragment(){
	vec3 ink=marker>.5 ? COLOR.rgb : texture(dial,UV).rgb;
	float r2=dot(disc,disc);
	float arc=dot(disc,vec2(-.54,.84))+.19*r2+.29*(eye.x-eye.z);
	float band=.032*smoothstep(.44,1.09,arc)+.039*exp(-145.*(arc-.9)*(arc-.9));
	float sheen=(band+.014*smoothstep(.89,1.,r2))*(1.+.84*(1.-abs(eye.y)));
	ALBEDO=ink+vec3(.52,.76,1.)*sheen;
}
"""
const PRINT := """
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D labels : source_color,filter_linear_mipmap;
uniform vec3 glow;
uniform float backlight;
void fragment(){
	vec4 tex=texture(labels,UV);
	ALBEDO=vec3(.12,.2,.25)*COLOR.r+glow*COLOR.g*backlight*.42;
	ALPHA=tex.a*.76*(COLOR.b>0. ? .48*COLOR.b : 1.);
}
"""

var stick: MeshInstance3D
var throttle: MeshInstance3D
var gaiter: MeshInstance3D
var legs: MeshInstance3D
var right: MeshInstance3D
var left: MeshInstance3D
var watch: MeshInstance3D
var dial: MeshInstance3D
var letters: MeshInstance3D
var yoke := Vector2.ZERO
var rudder := 0.
var power := 0.
var level := 1.
var brightness := 1
var flash := 0.
var held := 0
var panel_file := ""

func _object(parent:Node3D, mesh:Mesh, shader:Shader, part := -1) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = shader
	if part >= 0:
		material.set_shader_parameter("part",part)
		material.set_shader_parameter("dye",Vector3.ONE)
	obj.material_override = material
	parent.add_child(obj)
	return obj

func _ready():
	var fabric := Shader.new()
	fabric.code = GARMENT
	stick = _object(self,preload("res://cockpit/stick.res"),fabric,0)
	stick.position = Vector3(0,-1.36,-.78)
	gaiter = _object(self,preload("res://cockpit/gaiter.res"),fabric,2)
	gaiter.position = stick.position
	throttle = _object(self,preload("res://cockpit/throttle.res"),fabric,0)
	right = _object(self,preload("res://cockpit/sleeve_r.res"),fabric,1)
	left = _object(self,preload("res://cockpit/sleeve_l.res"),fabric,1)
	for sleeve in [left,right]:
		sleeve.custom_aabb = AABB(Vector3(-.3,-.3,-.1),Vector3(.6,.6,1.6))
	legs = _object(self,preload("res://cockpit/pedals.res"),fabric,3)
	watch = _object(self,preload("res://cockpit/watch.res"),fabric,0)
	var clock := Shader.new()
	clock.code = WATCH
	dial = _object(watch,preload("res://cockpit/watch_face.res"),clock)
	dial.position.y = .5
	dial.material_override.set_shader_parameter("dial",preload("res://cockpit/dial.res"))
	var ink := Shader.new()
	ink.code = PRINT
	letters = _object(self,null,ink)
	letters.material_override.set_shader_parameter("labels",preload("res://cockpit/labels.res"))

func _arm(sleeve:MeshInstance3D,wrist:Vector3,elbow:Vector3):
	var along := elbow-wrist
	sleeve.transform = Transform3D(Basis(Quaternion(Vector3.BACK,along.normalized())),wrist)
	sleeve.material_override.set_shader_parameter("length_m",along.length())

func pose(g,plane:int,dt:float,daylight:float,tint:Color):
	if letters.mesh != LEGENDS[plane]:
		letters.mesh = LEGENDS[plane]
		var dye: Color = CLOTH[plane]
		for piece in [left,right,legs]:
			piece.material_override.set_shader_parameter("dye",Vector3(dye.r,dye.g,dye.b))
		letters.material_override.set_shader_parameter("glow",Vector3(tint.r,tint.g,tint.b))
	if panel_file.is_empty():
		panel_file = g.host.profile+".panel"
		if FileAccess.file_exists(panel_file):
			var pref := ConfigFile.new()
			if pref.load(panel_file)==OK:
				brightness = clampi(int(pref.get_value("panel","brightness",1)),0,2)
	var buttons := int(Input.is_key_pressed(KEY_BRACKETRIGHT))-int(Input.is_key_pressed(KEY_BRACKETLEFT))
	if buttons and buttons != held:
		brightness = clampi(brightness+buttons,0,2)
		flash = 1.7
		var pref := ConfigFile.new()
		pref.set_value("panel","brightness",brightness)
		pref.save(panel_file)
	held = buttons
	flash = maxf(0.,flash-dt)
	level = lerpf(level,[.34,.8+.21*daylight,1.35][brightness],1.-exp(-12.*dt))
	letters.material_override.set_shader_parameter("backlight",level)
	var target := Vector2(Input.get_axis("roll_left","roll_right"),Input.get_axis("pitch_down","pitch_up"))
	yoke = yoke.lerp(target,1.-exp(-24.*dt))
	rudder = lerpf(rudder,Input.get_axis("yaw_left","yaw_right"),1.-exp(-18.*dt))
	power = lerpf(power,Input.get_axis("brake","speed_up"),1.-exp(-12.*dt))
	stick.basis = Basis(Vector3.RIGHT,.26*yoke.y)*Basis(Vector3.BACK,-.29*yoke.x)
	gaiter.material_override.set_shader_parameter("lever",stick.basis)
	throttle.position = Vector3(-1.075,-1.008,-.567-.182*power)
	legs.material_override.set_shader_parameter("rudder",rudder)
	legs.material_override.set_shader_parameter("load_g",clampf(g.gforce,-3.,9.))
	var wrist := stick.transform*Vector3(.079,.344,.168)
	_arm(right,wrist,Vector3(.19+.18*(wrist.x-.079),-.441,.316+.59*(wrist.z+.612)))
	wrist = throttle.transform*Vector3(.037,.283,.165)
	_arm(left,wrist,Vector3(-.731,-.63,.47+.64*(wrist.z+.4)))
	# The wristwatch source uses millimetres. The mount rolls with the forearm.
	watch.transform = left.transform*Transform3D(Basis(Vector3.BACK,-.38).scaled(Vector3.ONE*.001),Vector3.BACK*.078)
	dial.material_override.set_shader_parameter("seconds",g.time)
