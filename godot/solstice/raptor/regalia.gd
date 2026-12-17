extends RefCounted
## Each unit owns its paint. No changes to the imported mesh, controls,
## wake, hit volume, target selection or any other copy of this aircraft.
const Enamel=preload("res://magic/ordnance/enamel.gdshader")
const Contacts=preload("res://contacts/models.gd")
const Jade=preload("res://solstice/raptor/mantis.gdshader")
const Crimson=preload("res://solstice/raptor/corona.gdshader")
const Heart=preload("res://solstice/raptor/heart.gdshader")
const COLLAR=preload("res://solstice/raptor/collar.res")
const DIAL=preload("res://solstice/raptor/armillary.res")
const JADE=preload("res://solstice/raptor/scythe.res")
const FEATHER=preload("res://solstice/raptor/ember.res")
var rig:=Node3D.new()
var tint:=ShaderMaterial.new()
var plates:Array[MeshInstance3D]=[]
var saved:Dictionary={}
var livery:ShaderMaterial
var role:String
var previous:ShaderMaterial
var art:ShaderMaterial
var time:=0.

func _add(shape:Mesh,p:Vector3,material:ShaderMaterial)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=preload("res://contacts/reflected.gd").shape(shape) if p.x<0. else shape
	m.material_override=material
	m.position=p
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end=5270.
	rig.add_child(m)
	plates.append(m)
	return m

func _init(u,id:String):
	role=id
	rig.name="Solstice"+id.capitalize()
	u.body.add_child(rig)
	tint.shader=Enamel
	time=float(u.slot)*.83
	if role=="SUNBIRD":
		_add(COLLAR,Vector3(0.,2.,4.),tint)
		_add(DIAL,Vector3(0.,9.8,4.),tint)
		var core:=SphereMesh.new()
		core.radius=3.67
		core.height=7.34
		core.radial_segments=28
		core.rings=14
		art=ShaderMaterial.new()
		art.shader=Heart
		_add(core,Vector3(0.,9.8,4.),art)
	elif role=="MANTIS":
		# Retain the stock hinge uniforms and the sky reflection updates.
		if u.body is Contacts.Flight:
			var hull=u.body.get_node("Airframe")
			previous=u.body.lacquer
			livery=ShaderMaterial.new()
			livery.shader=Jade
			for key in ["inlay","moon","air_light","mist","port","starboard"]:
				livery.set_shader_parameter(key,previous.get_shader_parameter(key))
			saved[hull]=hull.material_override
			hull.material_override=livery
			u.body.lacquer=livery
		for side in [-1,1]:
			_add(JADE,Vector3(27.*side,1.,7.),tint)
	else:
		livery=ShaderMaterial.new()
		livery.shader=Crimson
		for m in u.body.find_children("*","MeshInstance3D",true,false):
			if m.name in [&"Body",&"Silhouette"]:
				saved[m]=m.material_override
				m.material_override=livery
		for level in 3:
			for side in [-1,1]:
				_add(FEATHER,Vector3(side*(3.9+level*1.38),.15,4.57-level*.63),tint)
	update(u,0.,0.,1.)

func update(u,dt:float,charge:float,motion:float):
	time+=dt*motion
	if role=="SUNBIRD":
		var point:=Vector3(0.,9.8+.37*sin(time*3.),4.)
		plates[1].position=point
		plates[2].position=point
		plates[1].rotation=Vector3(.33+.21*cos(time),time*.76,-time*.49)
		art.set_shader_parameter("phase",time)
	elif role=="MANTIS":
		for i in 2:
			var side:=2*i-1.
			var lift:=.16+.092*sin(time*3.5)+side*.17*clampf(u.body.turn,-1.,1.)
			var yaw:float=side*(-.064+.092*sin(time*1.87)+.116*smoothstep(153.,309.,u.vel.length()))
			plates[i].basis=Basis.from_euler(Vector3(-.049,yaw,lift*side))
	else:
		livery.set_shader_parameter("heat",charge)
		for i in 6:
			var side:=2*(i%2)-1.
			var level:=floorf(i*.5)-1.
			var spread:=.49+.133*sin(time*2.78+level)+charge*.62
			var angle:=.14-level*spread
			var yaw:=.226+charge*.64+.12*level
			plates[i].basis=Basis.from_euler(Vector3(-.17+level*.032,side*yaw,side*angle))
	tint.set_shader_parameter("charge",.95+.121*sin(time*3.2)+charge)

func remove():
	if previous and is_instance_valid(rig):
		var craft=rig.get_parent()
		if craft and craft.lacquer==livery:
			for key in ["moon","air_light","mist","port","starboard"]:
				previous.set_shader_parameter(key,livery.get_shader_parameter(key))
			craft.lacquer=previous
	for m in saved:
		if is_instance_valid(m) and m.material_override==livery:m.material_override=saved[m]
	saved.clear()
	plates.clear()
	if is_instance_valid(rig) and not rig.is_queued_for_deletion():
		rig.hide()
		rig.queue_free()
