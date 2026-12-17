extends RefCounted
## Only the visual child changes. The root contact is retained when a
## relay unveils its crest or a surviving Prism takes over a tow point.
const Models=preload("res://contacts/models.gd")
const Regalia=preload("res://solstice/raptor/regalia.gd")
const Lacquer=preload("res://solstice/wings/lacquer.gdshader")
const Trim=preload("res://solstice/wings/trim.gdshader")
const PLUME=preload("res://solstice/wings/plume.res")
const TALON=preload("res://solstice/wings/talon.res")
const YOKE=preload("res://solstice/wings/yoke.res")
const WHEEL=preload("res://solstice/wings/wheel.res")
const IRIS=preload("res://solstice/wings/iris.res")
const CRESCENT=preload("res://solstice/wings/crescent.res")
const PRISM=preload("res://solstice/wings/prism.res")
const PROFILES={
	"SUNBIRD":[preload("res://solstice/wings/sunbird_body.res"),"bandit","c45315","ffb533",.67],
	"MANTIS":[preload("res://solstice/wings/mantis_body.res"),"raider","008577","56ffcc",.66],
	"GLASS":[preload("res://solstice/wings/guard_body.res"),"crow","ad122d","ff4621",.3],
	"SUNDOG":[preload("res://solstice/wings/sundog_body.res"),"bandit","2156b3","19ddff",.56],
	"PRISM":[preload("res://solstice/wings/quartz_body.res"),"crow","65209c","ef8bff",.5],
	"RELAY":[preload("res://solstice/wings/sunbird_body.res"),"bandit","1b68a9","ffe57c",.33]
}

class Rig extends Node3D:
	var role: String
	var pieces:Array[MeshInstance3D]=[]
	var trim:=ShaderMaterial.new()
	var finish:=ShaderMaterial.new()
	var ornament
	var glow:=Color.WHITE
	var power:=0.
	var lit:=true

	func piece(geometry:Mesh,point:Vector3):
		var part:=MeshInstance3D.new()
		var flipped:bool=(point.x<0.)!=(role=="PRISM" and pieces.size()%2==1)
		part.mesh=preload("res://contacts/reflected.gd").shape(geometry) if flipped else geometry
		part.material_override=trim
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position=point
		part.visibility_range_end=7450.
		add_child(part)
		pieces.append(part)

	func build(id:String):
		role=id
		name="SolarFrame"
		if id=="CORONA":return
		var profile:Array=PROFILES[id]
		var body:=get_parent() as Models.Flight
		if not body:return
		var hull:MeshInstance3D=body.get_node("Airframe")
		body.role=profile[1]
		hull.mesh=profile[0]
		hull.scale=Vector3.ONE*1.68
		glow=Color(profile[3])
		trim.shader=Trim
		trim.set_shader_parameter("lightway",glow)
		trim.set_shader_parameter("prism",1. if id=="PRISM" else .0)
		finish.shader=Lacquer
		finish.set_shader_parameter("colorway",Color(profile[2]))
		finish.set_shader_parameter("lightway",glow)
		finish.set_shader_parameter("trim",profile[4])
		finish.set_shader_parameter("inlay",Models.WINGS[body.role])
		for key in ["moon","air_light","mist","port","starboard"]:
			var old=body.lacquer.get_shader_parameter(key)
			if old!=null:finish.set_shader_parameter(key,old)
		body.lacquer=finish
		body.trail.material_override.set_shader_parameter("tint",glow)
		hull.material_override=finish
		for sign_ in [-1.,1.]:
			match id:
				"SUNBIRD","RELAY":
					for i in 3:piece(PLUME,Vector3(sign_*(3.78+2.05*i),1.75+i*.37,9.93-i*1.63))
				"MANTIS":piece(TALON,Vector3(sign_*14.81,3.14,-11.2))
				"GLASS":
					piece(YOKE,Vector3(sign_*10.,1.,3.8))
					piece(WHEEL,Vector3(sign_*30.,1.,3.8))
					piece(IRIS,Vector3(sign_*30.,1.,3.8))
				"SUNDOG":
					for i in 2:piece(CRESCENT,Vector3(sign_*(16.+i*1.52),4.1-i*5.04,1.2+i*9.))
				"PRISM":
					for i in 2:piece(PRISM,Vector3(sign_*12.,1.8-i*3.8,1.7))

	func pose(t:float,progress:float,active:bool):
		if role=="CORONA" or pieces.is_empty():return
		power=clampf(progress,0.,1.)
		lit=active
		var tint:=glow
		if role=="SUNDOG":
			if not lit:tint=Color("b45aff")
			get_parent().trail.material_override.set_shader_parameter("tint",tint)
		if role=="PRISM":tint=tint.lerp(Color("ff4f21"),power)
		if role=="GLASS":tint=tint.lerp(Color("fff8be"),power)
		for mat in [trim,finish]:
			mat.set_shader_parameter("clock",t)
			mat.set_shader_parameter("charge",power)
			mat.set_shader_parameter("lightway",tint)
		for i in pieces.size():
			var child:=pieces[i]
			var sign_:=1. if i>=pieces.size()/2 else -1.
			var tile:=i%(pieces.size()/2)
			var mirror:=Vector3.ONE
			var angles:=Vector3.ZERO
			var scale_:=1.
			var flap:=sin(t*2.59+tile*.86)
			match role:
				"SUNBIRD","RELAY":
					scale_=1.21-tile*.165
					var spread:=.2 if role=="SUNBIRD" else .54
					angles=Vector3(-.21+.063*flap+tile*.08,sign_*(.04+tile*spread-power*.17),sign_*(.19+.07*flap+tile*.09))
				"MANTIS":angles=Vector3(-.06+.21*power+.071*flap,-sign_*(.24+.35*power),sign_*(.38-.48*power+.18*flap))
				"GLASS":
					var tilt:=.38*sin(1.15*t)*(1.-power)
					var arm:=.19+.16*sin(1.48*t)+power*.25
					if tile==0:angles.z=sign_*arm
					else:
						child.position=Vector3(sign_*(10.+cos(arm)*20.),1.+sin(arm)*20.,3.8)
						angles=Vector3(.0,sign_*tilt,sign_*(t*.53+power*2.8)*(1. if tile==1 else -1.65))
						if tile==2:scale_=.85+power*.38
				"SUNDOG":
					angles=Vector3(.11*flap,sign_*(-.42+tile*1.29+power*.095),sign_*(.59+.15*flap+power*.26)*(1. if tile==0 else -1.))
					scale_=1.01+.19*power
				"PRISM":
					var side:=1. if tile==0 else -1.
					angles=Vector3(-.14*side,sign_*(.31-power*.51),sign_*side*(.37+.122*flap+.67*power))
					mirror=Vector3(side,side,1.)
			child.basis=Basis.from_euler(angles).scaled_local(mirror*scale_)

static func equip(u,id:String)->Rig:
	if not id in PROFILES and id!="CORONA":return null
	var rig=u.body.get_node_or_null("SolarFrame") as Rig
	if rig and rig.role==id:return rig
	if rig:
		if rig.ornament:
			rig.ornament.rig.name="PreviousOrnament"
			rig.ornament.remove()
		rig.name="PreviousFrame"
		rig.hide()
		rig.queue_free()
	rig=Rig.new()
	u.body.add_child(rig)
	rig.build(id)
	rig.pose(.0,.0,true)
	return rig

static func animate(u,t:float,warm:float,lit:=true):
	var rig=u.body.get_node_or_null("SolarFrame") as Rig
	if rig:rig.pose(t,warm,lit)

static func showcase(u,role:String,t:float):
	if not u or not is_instance_valid(u.body):return
	var id:=role.to_upper()
	var rig:=equip(u,id)
	if not rig:return
	var wear:="SUNBIRD" if id=="RELAY" else id
	if not rig.ornament and wear in ["SUNBIRD","MANTIS","CORONA"] and not u.body.has_node("Solstice"+wear.capitalize()):
		rig.ornament=Regalia.new(u,wear)
	var pulse:=.5-.5*cos(t*1.38)
	if u.body is Models.Flight:
		u.body.time=t
		Models.animate(u.body,.0,.36*sin(t*.83),true)
	if rig.ornament:
		rig.ornament.time=t
		rig.ornament.update(u,.0,pulse,1.)
	rig.pose(t,pulse,id!="SUNDOG" or pulse>.22)
