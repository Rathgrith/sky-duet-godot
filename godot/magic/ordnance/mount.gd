extends RefCounted
## Two independent wing ornaments. The normal reload crystals use a
## different set of sockets and can disappear without hiding the SP pair.
const ENAMEL=preload("res://magic/ordnance/enamel.gdshader")
const SEATS=[
	Vector3(4.73,.44,3.08),Vector3(4.9,-.07,2.48),
	Vector3(3.77,.0,3.53),Vector3(3.95,-.47,2.83)]
const SPAN:=[8.65,8.05,8.05,6.93]
var frame:=-1
var mode:=-1
var bodies:Array[MeshInstance3D]=[]
var anchors:Array[Node3D]=[]
var shell:=ShaderMaterial.new()
var deployed:=0.
var ceiling:=0.
var deployed_for:=0.
var power:=1.

static func form(plane:int,id:int)->ArrayMesh:
	return load("res://magic/ordnance/form_%02d.res"%(plane if id==0 else id+3)) as ArrayMesh

func attach(jet,plane:int,id:int):
	frame=plane
	jet.set_meta("astral_pair",true)
	shell.shader=ENAMEL
	var saddle:=BoxMesh.new()
	saddle.size=Vector3(.137,.86,.89)
	var shoe:=StandardMaterial3D.new()
	shoe.albedo_color=Color("566374")
	shoe.roughness=.37
	shoe.metallic=.57
	saddle.material=shoe
	for sign_ in [-1.,1.]:
		var anchor:=Node3D.new()
		anchor.name="AstralPort" if sign_<0. else "AstralStarboard"
		anchor.position=SEATS[frame]*Vector3(sign_,1.,1.)
		var parent:Node3D=jet
		for hinge in jet.wings:
			if signf(hinge.position.x)==sign_:
				parent=hinge
				anchor.position-=hinge.position
				anchor.rotation.y=-hinge.rotation.y
				hinge.set_meta("astral_anchor",anchor)
				break
		parent.add_child(anchor)
		anchors.append(anchor)
		var support:=MeshInstance3D.new()
		support.mesh=saddle
		support.position.y=-.355
		support.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		support.visibility_range_end=155.
		anchor.add_child(support)
		var body:=MeshInstance3D.new()
		body.name="Special"
		body.visibility_range_end=355.
		body.material_override=shell
		body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(body)
		bodies.append(body)
	equip(id)

func equip(id:int):
	if mode==id:return
	mode=id
	var model:=form(frame,id)
	for body in bodies:
		body.mesh=model
		body.scale=Vector3.ONE*[1.,.90,.93,.84][frame]
	ceiling=[-.82,-.93,-.78,-.89][frame]
	place(.0,.0)

func place(open:float,t:float):
	var spread:=smoothstep(.15,.68,open)
	var lift:=smoothstep(.64,1.,open)
	var dip:=smoothstep(.0,.23,open)*(1.-lift)
	for i in bodies.size():
		var side:=i*2.-1.
		var body:=bodies[i]
		body.position=Vector3(side*(SPAN[frame]-SEATS[frame].x)*spread,
			ceiling+2.52*lift-.66*dip+sin(t*5.+i*PI)*.13*lift,-1.38*lift)
		body.rotation.z=side*lift*(.56+.17*sin(t*4.))
		body.rotation.y=side*.21*sin(PI*open)

func fire():
	deployed_for=[1.4,2.27,1.44,2.08,2.78,1.54,1.22,1.95,2.44,1.38,2.58][mode]
	deployed=deployed_for

func tick(dt:float,remaining:float):
	var amount:=.14+.86*smoothstep(.0,1.,1.-remaining/2.4)
	if power!=amount:
		power=amount
		shell.set_shader_parameter("charge",power)
	if deployed<=0.:return
	deployed=maxf(.0,deployed-dt)
	var t:=deployed_for-deployed
	var open:=smoothstep(.0,.38,t)*smoothstep(.0,.48,deployed)
	place(open,t)
	shell.set_shader_parameter("deployed",open)
