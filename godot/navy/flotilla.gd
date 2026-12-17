extends Node3D
## Local carrier group shared by the sea encounter and its telephoto view.
## Coordinates are in metres with +Y up and the bow along -Z. The caller
## owns the group's translation and heading, plus the two launch poses.
const Fleet=preload("res://navy/fleet.gd")
const SPRAY=preload("res://navy/spray.res")
const COMPASS=preload("res://navy/compass.res")
const CHURN=preload("res://navy/churn.res")
const GUIDE=preload("res://navy/guide.res")
const COAT=preload("res://navy/enamel.gdshader")
const CLOTH=preload("res://navy/pennant.gdshader")
const CHEVRONS=preload("res://navy/apron.gdshader")
const LAMPS=preload("res://navy/guide.gdshader")
const FOAM=preload("res://navy/foam.gdshader")
const BERTH=[Vector3(-219.,0.,98.),Vector3(236.,0.,-117.)]

var carrier:MeshInstance3D
var escorts:Array[MeshInstance3D]=[]
var deck:=ShaderMaterial.new()
var lamps:=ShaderMaterial.new()
var wash:=ShaderMaterial.new()
var silk:=ShaderMaterial.new()
var clock:=0.
var harbor:=false
var night:=false
static var pennant:ArrayMesh

func setup(in_port:bool,moon:bool):
	if not carrier:
		carrier=Fleet.make("CARRIER")
		carrier.material_override=_coat(true)
		add_child(carrier)
		var paint:=_coat(false)
		for i in 2:
			var ship:MeshInstance3D=Fleet.make("CRUISER")
			if i:ship.mesh=COMPASS
			ship.material_override=paint
			ship.position=BERTH[i]
			add_child(ship)
			escorts.append(ship)
		deck.shader=CHEVRONS
		deck.set_shader_parameter("markings",Fleet.ART)
		carrier.get_node("FlightDeck").material_override=deck
		silk.shader=CLOTH
		if not pennant:pennant=_flag()
		_piece(carrier,"TwinTail",pennant,silk)
		wash.shader=FOAM
		wash.render_priority=-7
		wash.set_shader_parameter("spray",SPRAY)
		_piece(self,"BowWaves",CHURN,wash)
		lamps.shader=LAMPS
		lamps.render_priority=2
		_piece(self,"Guidance",GUIDE,lamps)
	harbor=in_port
	night=moon
	# The world has a cool skylight over water, even in sunset shadow.
	var bounce:=Vector3(.23,.43,.70) if night else Vector3(.13,.29,.54) if harbor else Vector3.ZERO
	deck.set_shader_parameter("sky_bounce",bounce)
	for vessel in [carrier,escorts[0]]:
		vessel.material_override.set_shader_parameter("sky_bounce",bounce*Vector3(.73,.71,.61))
	wash.set_shader_parameter("harbor",float(harbor))
	wash.set_shader_parameter("night",float(night))
	for mat in [deck,lamps]:mat.set_shader_parameter("night_watch",float(night))
	set_sortie(PackedVector4Array(),PackedVector4Array())
	sample(0.)

func set_sortie(sortie:PackedVector4Array,plume:PackedVector4Array):
	# Never resize the caller's reusable launch buffers.
	if sortie.size()!=2:
		sortie=sortie.duplicate()
		sortie.resize(2)
	if plume.size()!=4:
		plume=plume.duplicate()
		plume.resize(4)
	deck.set_shader_parameter("sortie",sortie)
	lamps.set_shader_parameter("sortie",sortie)
	lamps.set_shader_parameter("plume",plume)

func sample(t:float):
	clock=t
	wash.set_shader_parameter("clock",t)
	silk.set_shader_parameter("clock",t)

static func _piece(owner_:Node3D,tag:String,geometry:Mesh,paint:ShaderMaterial):
	var node:=MeshInstance3D.new()
	node.name=tag
	node.mesh=geometry
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=2.5
	owner_.add_child(node)

static func _coat(lead:bool)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=COAT
	mat.set_shader_parameter("flagship",lead)
	return mat

static func _flag()->ArrayMesh:
	# Split the original silhouette at its swallowtail notch and add
	# intermediate stations so the cloth bends while both hoist ends stay put.
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head:=[Vector3(30.,64.,4.),Vector3(30.,62.81,4.),Vector3(30.,61.55,4.)]
	var tails:=[Vector3(30.62,63.25,10.93),Vector3(30.32,62.8,9.17),Vector3(30.68,62.19,11.33)]
	for i in 21:
		var t:=i/20.
		for j in 3:
			mesh.set_uv(Vector2(t,1.-.5*j))
			mesh.add_vertex(head[j].lerp(tails[j],t))
			if j and i:
				var k:=i*3+j
				for idx in [k-4,k-3,k,k,k-1,k-4]:mesh.add_index(idx)
	mesh.generate_normals()
	return mesh.commit()
