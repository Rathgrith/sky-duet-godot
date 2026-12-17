extends RefCounted
## Local-space hinges remain on the existing Formation transform, so the
## exterior, target monitor and exhibition all see the same live assembly.
const Parts=preload("res://air/heraldry/parts.gd")
const Enamel=preload("res://air/heraldry/metal.gdshader")
const Lens=preload("res://air/heraldry/iris.gdshader")
const Paint=preload("res://air/heraldry/lacquer.gdshader")
const Numbers=preload("res://contacts/numbers.res")
const FAMILIES:=["PEREGRINE","KNIGHT","SENTRY","GUARD"]
const COLORS:=[Color("ffaf33"),Color("43dcff"),Color("18ed71"),Color("ff423b")]

class Harness extends Node3D:
	var family:=0
	var station:=0
	var role:=""
	var tint:=Color.WHITE
	var swept:=false
	var coat:=ShaderMaterial.new()
	var panels:=ShaderMaterial.new()
	var pieces:Array[MeshInstance3D]=[]
	var charge:=.0
	var exposed:=.0
	var sampled:=-1.

	func _part(key:String,p:Vector3):
		var node:=MeshInstance3D.new()
		add_child(node)
		node.mesh=Parts.shape(key,tint)
		if p.x<0.:node.mesh=preload("res://contacts/reflected.gd").shape(node.mesh)
		node.material_override=panels
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position=p
		node.visibility_range_end=4100.
		pieces.append(node)

	func setup(u,key:String,group:int):
		name="Heraldry"
		role=key
		family=group
		station=maxi(0,int(key.get_slice(" ",1))-1)
		swept=u.body.index==4
		tint=Color("e68bff") if group==1 and station%2 else COLORS[group]
		coat.shader=Paint
		coat.set_shader_parameter("family",family)
		coat.set_shader_parameter("station",station)
		coat.set_shader_parameter("swept",swept)
		coat.set_shader_parameter("hue",tint)
		coat.set_shader_parameter("numbers",Numbers)
		var formation:Node3D=u.body.get_node("Formation")
		for m:MeshInstance3D in formation.get_child(0).find_children("*","MeshInstance3D",true,false):
			if m.name in [&"Body",&"Silhouette"]:m.material_override=coat
		formation.add_child(self)
		panels.shader=Enamel
		panels.set_shader_parameter("family",family)
		match family:
			0:
				for j in 3:
					for side in [-1.,1.]:
						_part("quill",Vector3(side*(5.29-.686*j),.023-.035*j,2.63+.355*j))
			1:
				for side in [-1.,1.]:
					var tip:=Vector3(side*7.18,.076,4.64) if swept else Vector3(side*6.44,-.24,3.33)
					_part("crescent",tip)
			2:
				var p:=Vector3(.0,.0,.93)
				_part("clasp",p)
				_part("lens",p)
				_part("iris",p)
				var pupil:=ShaderMaterial.new()
				pupil.shader=Lens
				pieces[2].material_override=pupil
				for j in 8:_part("petal",p)
				scale=Vector3.ONE if station==0 else Vector3.ONE*.673
			3:
				for j in 2:
					for side in [-1.,1.]:
						_part("shield",Vector3(side*(5.95-1.92*j),.02+.255*j,3.76+.165*j))

	func pose(t:float,active:float,recovery:float):
		charge=clampf(active,.0,1.)
		exposed=clampf(recovery,.0,1.)
		var k:=charge*(1.-exposed)
		var lift:=.44+.56*sin(t*2.51)
		coat.set_shader_parameter("clock",t)
		coat.set_shader_parameter("charge",k)
		coat.set_shader_parameter("exposed",exposed)
		panels.set_shader_parameter("charge",(.36+.13*lift+1.24*k)*(1.-exposed))
		panels.set_shader_parameter("deployed",k*.32)
		if family==2:
			_eye(t,k)
			return
		for i in pieces.size():
			var side:=2.*(i%2)-1.
			var tier:=float(i>>1)
			var size:=1.
			var angle:=.0
			var yaw:=.0
			var pitch:=.0
			match family:
				0:
					angle=.114+.066*tier+.043*sin(t*3.72+tier)+k*(.38-.19*tier)-.17*exposed
					yaw=-.58-.22*tier+k*(.49-.16*tier)-exposed*(.48-.17*tier)
					pitch=-.19-.14*lift-.37*k
					size=1.-.092*tier
				1:
					var leading:=station<2
					angle=.26+.17*lift+.93*k-.42*exposed
					yaw=-.12-.27*exposed
					pitch=side*(1. if station%2==0 else -1.)*(.13+.38*k)
					size=1. if leading else .69
				3:
					angle=.55+.51*tier+.041*lift+k*(.51-.23*tier)-.57*exposed
					yaw=-.47+.29*tier+.28*k
					pitch=.11-.37*k
					size=1. if tier==0 else .68
			pieces[i].basis=Basis.from_euler(Vector3(pitch,side*yaw,side*angle)).scaled_local(Vector3.ONE*size)

	func _eye(t:float,k:float):
		var origin:=Vector3(.0,3.035,.93)
		var iris:float=(.49+.068*cos(t*2.26)+.5*k)*(1.-.96*exposed)
		var facing:=Basis(Vector3.RIGHT,.14+.016*cos(t*1.68))
		pieces[1].transform=Transform3D(facing*Basis(Vector3.BACK,t*.325),origin)
		pieces[2].material_override.set_shader_parameter("power",.51+.64*k)
		pieces[2].material_override.set_shader_parameter("clock",t)
		pieces[2].transform=Transform3D(facing.scaled_local(Vector3(1.,iris,1.)),origin)
		for j in 8:
			var spin:=facing*Basis(Vector3.BACK,j*TAU/8.-.257*t)
			var p:=origin+spin.x*1.48
			var a:float=1.12-.86*iris+.31*exposed
			var b:=spin*Basis(Vector3.BACK,a)*Basis(Vector3.UP,-.392+.274*iris)
			pieces[3+j].transform=Transform3D(b,p)

static func _attach(u,role:String)->Harness:
	if not u or not is_instance_valid(u.body):return null
	if role in ["KNIGHT","GUARD","SENTRY"]:role+=" 01"
	var formation:Node3D=u.body.get_node_or_null("Formation")
	if not formation:return null
	var rig:=formation.get_node_or_null("Heraldry") as Harness
	if rig and rig.role==role:return rig
	var family:=FAMILIES.find(role.get_slice(" ",0))
	if family<0:return null
	if rig:rig.free()
	rig=Harness.new()
	rig.setup(u,role,family)
	return rig

## Exhibition sample at absolute seconds. Does not modify any game state.
static func display(u,role:String,t:float)->Node3D:
	var rig:=_attach(u,role)
	if rig:
		var f:=fposmod(t,7.5)
		var spread:=smoothstep(.0,1.85,f)*(1.-smoothstep(3.65,4.43,f))
		var fold:=smoothstep(4.03,4.81,f)*(1.-smoothstep(5.75,6.94,f))
		rig.pose(t,spread,fold)
	return rig

static func update(g,intro:=false):
	var r=g.air.rivals
	var t:float=g.duo.simulation_time
	for u in g.enemies:
		if not u.alive or u.kind!="GUARD":continue
		var rig:=_attach(u,u.name_)
		if not rig:continue
		var active:=.0
		if intro:active=.67 if u.site<1 else .29
		elif r.live and u in r.pilots:
			active=r.aperture() if r.gaze else .63+.37*sin(r.age*7.1)
		elif g.sigil.active and g.sigil.active.source==u and not g.sigil.active.broken:
			active=clampf(g.sigil.active.age/g.sigil.active.windup,.0,1.)
		var folded:=float(u.guard<=.0 or t<u.body.get_meta("window_until",-.1))
		var dt:=t-rig.sampled
		if dt<=.0 and not intro:continue
		var blend:=1. if intro else 1.-exp(-dt*8.3)
		rig.pose(t,lerpf(rig.charge,active,blend),lerpf(rig.exposed,folded,blend))
		rig.sampled=t
