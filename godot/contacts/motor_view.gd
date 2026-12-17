extends RefCounted
## Borrow the selected component meshes from the ground batches. Only the
## monitor's proxies are movable: the combat scene retains its draw calls.
static var _variants:Dictionary={}

# Instance slots are compacted separately per mesh every render frame. Count
# only the records that court._car, court._garage and camp._pose actually sent.
# Ownership is by contact identity, not by the bay a replacement may inherit.
static func _slots(g,e)->Array:
	if not e or not e.alive or e.offline or g.mission!=1 or not is_instance_valid(g.ridge_fall):return []
	var motor=g.ridge_fall.motor
	if e.kind=="HANGAR":
		var n:=0
		for slot in motor.depots:
			if slot.contact==e:
				return [[motor.model.house.mesh,n],[motor.shutters.mesh,2*n],[motor.shutters.mesh,2*n+1]]
			if slot.lost<0.:n+=1
	elif e.depot and motor.PARTS.has(e.kind):
		var hull:=0
		var crest:=0
		for slot in motor.cars.values():
			if slot.contact==e:return [[motor.model.base.mesh,hull],[motor.model[e.kind].mesh,crest]]
			if slot.lost>=0.:continue
			hull+=1
			if slot.contact.kind==e.kind:crest+=1
	elif e.owner_ and e.owner_.kind=="RELAY":
		var camp=g.ridge_fall.satellites
		var cup:=0
		var top:=0
		for post in camp.posts:
			if post.source==e:return [[camp.cup.mesh,cup],[post.crest.mesh,top]]
			# Broken satellite pieces still occupy slots during the fall.
			if post.lost>=0. and g.time-post.lost>=1.33:continue
			cup+=1
			if post.source.kind==e.kind:top+=1
	return []

static func _present(slots:Array)->bool:
	if not slots:return false
	for pair in slots:
		var mesh:MultiMesh=pair[0]
		if not mesh or not mesh.mesh or pair[1]>=mesh.instance_count:return false
		if mesh.visible_instance_count>=0 and pair[1]>=mesh.visible_instance_count:return false
	return true

# A MeshInstance3D has no INSTANCE_CUSTOM. Share one adapted shader per
# batch family and pass each mesh its exact HDR charge and pigment. Keep
# terrain patina anchored in the game world, not the inset camera's space.
static func _paint(src:ShaderMaterial)->ShaderMaterial:
	var key:=src.shader.get_instance_id()
	if not _variants.has(key):
		var program:=Shader.new()
		var code:=src.shader.code.replace("INSTANCE_CUSTOM","monitor_tone")
		code=code.replace("MODEL_MATRIX","monitor_world")
		program.code=code.replace("void vertex()", "uniform vec4 monitor_tone;\nuniform mat4 monitor_world;\nvoid vertex()")
		_variants[key]=program
	var paint:=ShaderMaterial.new()
	paint.shader=_variants[key]
	if "patina" in src.shader.code:paint.set_shader_parameter("patina",src.get_shader_parameter("patina"))
	return paint

static func _apply(e,slots:Array,nodes:Array)->void:
	for i in nodes.size():
		var proxy:MeshInstance3D=nodes[i]
		var view:MultiMeshInstance3D=proxy.get_meta(&"monitor_source")
		var batch:MultiMesh=slots[i][0]
		var index:int=slots[i][1]
		if not is_instance_valid(view) or view.multimesh!=batch:return
		var pose:=view.global_transform*batch.get_instance_transform(index)
		var tint:=batch.get_instance_custom_data(index)
		# The dummy renderer discards MultiMesh buffers. Keep headless
		# tracking anchored to the contact instead of the world origin.
		if pose==Transform3D.IDENTITY and DisplayServer.get_name()=="headless" and is_instance_valid(e.body):
			pose=e.body.global_transform
		proxy.global_transform=pose
		proxy.material_override.set_shader_parameter("monitor_world",pose)
		proxy.material_override.set_shader_parameter("monitor_tone",Vector4(tint.r,tint.g,tint.b,tint.a))

static func subject(g,e)->Array:
	var slots:=_slots(g,e)
	if not _present(slots):return []
	var root:Node3D=g.ridge_fall.satellites if e.owner_ and e.owner_.kind=="RELAY" else g.ridge_fall.motor
	var views:Dictionary={}
	for child in root.get_children():
		if child is MultiMeshInstance3D and child.material_override is ShaderMaterial:
			views[child.multimesh]=child
	for pair in slots:
		if not views.has(pair[0]):return []
	var wrapper:=Node3D.new()
	wrapper.name="MonitorBatch"
	wrapper.hide()
	g.add_child(wrapper)
	var nodes:Array=[]
	for pair in slots:
		var view:MultiMeshInstance3D=views[pair[0]]
		var source:=MeshInstance3D.new()
		source.mesh=view.multimesh.mesh
		source.material_override=_paint(view.material_override)
		source.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		source.set_meta(&"monitor_source",view)
		wrapper.add_child(source)
		nodes.append(source)
	_apply(e,slots,nodes)
	return nodes

static func sync(g,e,nodes:Array)->void:
	if not nodes or not is_instance_valid(nodes[0]) or not nodes[0].has_meta(&"monitor_source"):return
	var slots:=_slots(g,e)
	if slots.size()==nodes.size() and _present(slots):_apply(e,slots,nodes)
