extends Node3D
## Geometry was baked straight from the original shrine, railway and harbor
## scene builders. Mobile parts retain their original pivots and routes.

const LAMPS := preload("res://scenery/lanterns.gdshader")
const BLOOM := preload("res://scenery/petals.gdshader")
const STRUCTURE := preload("res://scenery/architecture.gdshader")
const FALLS := preload("res://scenery/falls.gd")
const SHRINES := preload("res://scenery/lake.res")
const DISTRICTS := preload("res://scenery/bay.res")
const TOWN := preload("res://scenery/valley.res")
const VILLAGE := preload("res://scenery/village.res")
const HARBOR := preload("res://scenery/east_port.res")
const TRAIN := preload("res://scenery/express.res")
const BEACON := preload("res://scenery/lighthouse.res")
const WHEEL := preload("res://scenery/wheel.res")
const LINER := preload("res://scenery/liner.res")
const SHUTTLE := preload("res://scenery/shuttle.res")

var _lights: ShaderMaterial
var _lamps: Array[Vector3] = []
var _details := PackedColorArray()
var _petals: ShaderMaterial
var walls := ShaderMaterial.new()
var _river: FALLS
var _wheel: MeshInstance3D
var _train: MeshInstance3D
var _carriages: StaticBody3D
var _ships: Array[MeshInstance3D] = []
var _base := Vector3.ZERO
var _contact:=preload("res://scenery/harbor_contact.gd").new()

func set_collidable(value:bool) -> void:
	_contact.set_collidable(value)

func _piece(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = walls
	model.position = at
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	if mesh==DISTRICTS:
		_contact.district(model)
	elif mesh in [SHRINES, TOWN, VILLAGE, HARBOR, BEACON]:
		var hull := StaticBody3D.new()
		hull.collision_layer = 8 if _contact.enabled else 0
		hull.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		shape.shape.backface_collision = true
		hull.add_child(shape)
		model.add_child(hull)
		_contact.bodies.append(hull)
	return model

func setup(area: int, combat: bool, night: bool, _foam: Texture2D) -> void:
	walls.shader = preload("res://scenery/harbor_facade.gdshader") if area==7 else STRUCTURE
	if area==7:
		walls.set_shader_parameter("lots",preload("res://scenery/harbor_lots.res"))
		walls.set_shader_parameter("silhouettes",preload("res://scenery/harbor_sun.res"))
	walls.set_shader_parameter("night",float(night))
	if area==7:walls.set_shader_parameter("harbor",true)
	match area:
		2, 4:
			_piece(BEACON,Vector3(-1764,10,739))
			_piece(BEACON,Vector3(2480,9,-1808))
			_light(Vector3(-1764,49,739), 34.,.0,1.)
			_light(Vector3(2480,48,-1808), 34.,.0,1.)
		5:
			_piece(SHRINES,Vector3.ZERO)
			for i in 3:
				var gate: float = [-1220.,-2630.,-4100.][i]
				var span: float = [1.,1.09,1.23][i]
				for side in [-1.,1.]:
					_light(Vector3(side*297.*span,1960.+164.*span,gate),117.)
			_drift([Vector3(0,1960,-1220),Vector3(0,1960,-2630),Vector3(0,1960,-4100)],false,night)
		6:
			walls.set_shader_parameter("mountain",true)
			_base = Vector3(0,1450,1050) if combat else Vector3(0,1310,-2740)
			# Only the free-flight village has its own landmark at each core.
			# The campaign keeps just the bridges and unoccupied shrines.
			if combat: _piece(VILLAGE,_base)
			else: _piece(TOWN,_base-Vector3(0,1310,-2740))
			_piece(HARBOR,_base)
			_valley_lights()
			_train = _piece(TRAIN,_base+Vector3(0,-244,-3790))
			var coach:=BoxShape3D.new()
			coach.size=Vector3(490.,14.86,13.36)
			_contact.bind(_train,coach,true)
			_carriages=_contact.moving.back()
			_carriages.position.y=7.43
			sync_train(0.)
			_river = FALLS.new()
			add_child(_river)
			_river.setup(_base,night)
			if not combat:
				_drift([_base+Vector3(-400,180,0),_base+Vector3(410,180,-255),_base+Vector3(-137,124,-1390)],true,night)
		7:
			_piece(DISTRICTS, Vector3.ZERO)
			_wheel = _piece(WHEEL,Vector3(-330,204,-3490))
			_ships.append(_piece(LINER,Vector3.ZERO))
			_ships.append(_piece(SHUTTLE,Vector3.ZERO))
			_contact.wheel(_wheel)
			_contact.vessels(_ships)
			tick(0.,0.)
			for i in 64:
				var t := i/63.
				var level := 18.+57.*(smoothstep(0.,.244,t)-smoothstep(.756,1.,t))
				_light(Vector3(340.+1925.*t,level,-4573.),15. if night else 24.,.0 if night else .35)
			# The cabins already have individual lamps in the baked rim.
			# The daytime halo is a fill for the absent night bloom.
			if not night:
				for i in 38:
					var a := float(i)*TAU/38.
					_light(Vector3(-330.+162.*cos(a),204.+162.*sin(a),-3490.+49.*cos(a)),32.,.5+.5*sin(a))
	if not _lamps.is_empty():
		_draw_lamps(night)

func _light(pos: Vector3, size: float, hue:=.0, pulse:=.0) -> void:
	_lamps.append(pos)
	_details.append(Color(size,hue,pulse,fmod(_lamps.size()*.754877667,1.)))

func _valley_lights() -> void:
	var towns := [Vector3(-500,0,0),Vector3(570,0,-360),Vector3(-160,0,-1390),Vector3(250,0,-2750)]
	for route in [[0,2],[1,2],[2,3]]:
		var start: Vector3 = towns[route[0]]
		var end: Vector3 = towns[route[1]]
		var front := start.direction_to(end)
		var east := front.cross(Vector3.UP)
		var length := start.distance_to(end)-137.-(235. if end.z< -2000 else 137.)
		var count := ceili(length/45.)
		for j in count+1:
			for sign_x in [-1.,1.]:
				var p := _base+start+front*(137.+length*j/count)+Vector3.UP*18.
				_light(p+east*(sign_x*11.6),42.)
	var pillars := [-2640.,-1920.,-640.,640.,1920.,2640.]
	for j in 5:
		var count := 7 if j==0 or j==4 else 13
		for i in count:
			var x := lerpf(pillars[j],pillars[j+1],float(i)/count)
			for side in [-1.,1.]:
				_light(_base+Vector3(60.+x,-234.,-3790.+19.*side),60.)
	for k in 7:
		var u := (k+1)*.125
		_light(_base+Vector3(-4252.+1284.*u,-56.-872.*u*(1.-u)+4.6*sin(23.*TAU*u),-2810),78.)
	for mouth in [Vector3(-619,-553,708),Vector3(672,-553,312)]:
		for k in 24:
			_light(_base+mouth+Vector3(74.*cos(k*1.91),0,24.*sin(k*1.91)),168.,.82,2.)

func _draw_lamps(night: bool) -> void:
	var draw := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.mesh = QuadMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = _lamps.size()
	for i in _lamps.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,_lamps[i]))
		batch.set_instance_custom_data(i,_details[i])
	_lights = ShaderMaterial.new()
	_lights.shader = LAMPS
	_lights.set_shader_parameter("night",float(night))
	draw.multimesh = batch
	draw.material_override = _lights
	draw.extra_cull_margin = 275.
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)

func _drift(centers: Array, red: bool, night: bool) -> void:
	var effect := MultiMeshInstance3D.new()
	var group := MultiMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 647
	group.mesh = QuadMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.instance_count = 900 * centers.size()
	for i in group.instance_count:
		var place: Vector3 = centers[i % centers.size()]
		var offset := Vector3(rng.randf_range(-298,298),rng.randf_range(-162,100),rng.randf_range(-405,419))
		group.set_instance_transform(i,Transform3D(Basis.IDENTITY,place+offset))
		group.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	_petals = ShaderMaterial.new()
	_petals.shader = BLOOM
	_petals.set_shader_parameter("autumn",float(red))
	_petals.set_shader_parameter("night",float(night))
	effect.multimesh = group
	effect.material_override = _petals
	effect.extra_cull_margin = 222.
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(effect)

# Both the visible train and the collision span follow the simulation
# clock, not the wind or the duration of the departure cinematic.
func sync_train(t:float) -> void:
	if not _train:return
	_train.position.x=60.+fmod(t*92.+441.,6100.)-3050.
	_contact.sync(t,.0)

func tick(t: float, dusk: float) -> void:
	if not _wheel:walls.set_shader_parameter("dusk",dusk)
	if _lights:
		_lights.set_shader_parameter("clock",t)
	if _petals:
		_petals.set_shader_parameter("clock",t)
	if _train:
		_river.tick(t)
	if _wheel:
		_wheel.rotation = Vector3(0,-.29,-TAU*fmod(t,300.)/300.)
		for i in 2:
			var pose:=vessel_pose(i,t)
			_ships[i].position=Vector3(pose.x,0,pose.y)
			_ships[i].rotation.y=pose.z
		_contact.sync(t,_wheel.rotation.z)

const SPEED:=[18.6,14.]
const SPAN:=[294.,91.12]
# The local x axis points along the bow. Reconstructing old poses from
# time also works when scrubbing backwards across the start of a circuit.
static func vessel_pose(i:int,t:float)->Vector3:
	var origin:=Vector2(1300,-2400) if i else Vector2(0,550)
	var heading:=-PI*.5 if i else 0.
	var half:=1690. if i else 4600.
	var radius:=80. if i else 150.
	var leg:=2.*half+PI*radius
	var d:=fposmod(t*SPEED[i]+(1420. if i else 3280.),leg*2.)
	var side:=1. if d<leg else -1.
	var run:=fmod(d,leg)
	var angle:=maxf(0.,run-2.*half)/radius
	var p:=Vector2(minf(run-half,half)+radius*sin(angle),-radius*cos(angle))*side
	p=origin+p.rotated(-heading)
	return Vector3(p.x,p.y,heading+(PI if side<0. else 0.)-angle)
