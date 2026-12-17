extends RefCounted
## The seal remains in world space after the destructible gate is removed.
const Weave=preload("res://vault/seal/weave.gd")
const Lacquer=preload("res://vault/seal/lacquer.gdshader")
const Glass=preload("res://vault/seal/glass.gdshader")
const LIFE:=1.6
var mount:Node3D
var veil:ShaderMaterial
var enamel:ShaderMaterial
var age:=.0
var hit:=.0
var hp:=.0
var ratio:=1.
var burst:=-1.
var perfect:=false
var _original:=[]
var _gate:Node3D

func _layer(name_:String,mesh:Mesh,shader:Shader,side:int,order:int)->ShaderMaterial:
	var view:=MeshInstance3D.new()
	var ink:=ShaderMaterial.new()
	ink.shader=shader
	ink.render_priority=order
	ink.set_shader_parameter("night",float(side==1))
	view.mesh=mesh
	view.name=name_
	view.material_override=ink
	view.extra_cull_margin=1100.
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(view)
	return ink

func _place(gate):
	mount.position=gate.pos
	# The gate's forward direction is local -Z. Face the engraved side outward.
	mount.basis=gate.body.basis*Basis(Vector3.UP,PI)

func setup(g,gate,side:int):
	clear(g)
	age=.0
	burst=-1.
	hit=.0
	hp=gate.hp
	perfect=false
	ratio=clampf(hp/maxf(1.,gate.health),0.,1.)
	_gate=gate.body
	for child in _gate.get_children():
		if child is MeshInstance3D and child.visible:
			_original.append(child)
			child.hide()
	mount=Node3D.new()
	mount.name="DawnSeal" if not side else "DuskSeal"
	g.add_child(mount)
	_place(gate)
	var disk:=QuadMesh.new()
	disk.size=Vector2(1520.,1520.)
	veil=_layer("Glass",disk,Glass,side,-8)
	enamel=_layer("Enamel",Weave.new().build(side),Lacquer,side,-7)
	_sync()

func _sync():
	for ink in [veil,enamel]:
		ink.set_shader_parameter("clock",age)
		ink.set_shader_parameter("strike",hit)
		ink.set_shader_parameter("life",ratio)
		ink.set_shader_parameter("burst",maxf(.0,burst))
		ink.set_shader_parameter("perfect",float(perfect))

func advance(g,gate,dt:float):
	if not is_instance_valid(mount):return
	if burst>=.0:
		burst+=dt
		if burst>=LIFE-.00001:
			clear(g)
			return
	elif gate and gate.alive and is_instance_valid(gate.body):
		age+=dt
		hit=1. if gate.hp<hp else maxf(.0,hit-dt*4.6)
		hp=gate.hp
		ratio=clampf(hp/maxf(1.,gate.health),0.,1.)
		_place(gate)
	else:
		clear(g)
		return
	_sync()

func shatter(_g,gate,bonus:bool):
	if not is_instance_valid(mount) or burst>=.0:return
	if gate and is_instance_valid(gate.body):_place(gate)
	# The hidden rings belong to a queued gate, never restore them mid-cut.
	_original.clear()
	_gate=null
	burst=.0
	hit=.0
	perfect=bonus
	_sync()

func clear(_g):
	if is_instance_valid(mount):
		mount.hide()
		mount.queue_free()
	if is_instance_valid(_gate) and not _gate.is_queued_for_deletion():
		for mesh in _original:
			if is_instance_valid(mesh):mesh.show()
	_original.clear()
	_gate=null
	mount=null
	veil=null
	enamel=null
