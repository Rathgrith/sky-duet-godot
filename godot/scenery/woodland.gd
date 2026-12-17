extends Node3D
## Source woodland, partitioned into 1.7 km stands. Only the nearest
## 256 m cells contribute detailed branches and individual leaf clusters.
const SOURCE:Image=preload("res://scenery/stems.res")
const CROWNS=preload("res://scenery/canopy.res")
const LIMBS=[preload("res://scenery/maple.res"),preload("res://scenery/cedar.res")]
const GLINT=preload("res://scenery/fall_grain.res")
const MAPLE=preload("res://scenery/maple.gdshader")
const HIGHLAND=preload("res://scenery/highland.res")
const HIGH_LIGHT=preload("res://scenery/highland.gdshader")
const LIMIT=[1216,832]

const SOCKETS:Image=preload("res://scenery/ridge_glow.res")
const POST=preload("res://scenery/ridge_post.res")
const SPILL=preload("res://scenery/ridge_spill.res")
var mist:=ShaderMaterial.new()
var terrain:ShaderMaterial

var grove:=ShaderMaterial.new()
var bough:=ShaderMaterial.new()
var close:Array[MultiMesh]=[]
var poses:Array[Transform3D]=[]
var pigments:=PackedColorArray()
var growth:=PackedColorArray()
var cells:Dictionary={}
var origin:=Vector3.ZERO
var last:=Vector3.INF

func _batch(mesh:Mesh,mat:ShaderMaterial,count:int)->MultiMesh:
	var instance:=MultiMeshInstance3D.new()
	var trees:=MultiMesh.new()
	trees.mesh=mesh
	trees.transform_format=MultiMesh.TRANSFORM_3D
	trees.use_colors=true
	trees.use_custom_data=true
	trees.instance_count=count
	instance.multimesh=trees
	instance.material_override=mat
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin=57.
	add_child(instance)
	return trees

func _plant(trees:MultiMesh,at:int,i:int):
	trees.set_instance_transform(at,poses[i])
	trees.set_instance_color(at,pigments[i])
	trees.set_instance_custom_data(at,growth[i])

func setup(sample:Callable,chart:Image,sea:float,night:bool,land:ShaderMaterial):
	origin=Vector3(0.,sea+575.,1050. if sea>800. else -2740.)
	var peaks:=MeshInstance3D.new()
	var horizon:=ShaderMaterial.new()
	horizon.shader=HIGH_LIGHT
	horizon.set_shader_parameter("night",float(night))
	horizon.set_shader_parameter("rock",GLINT)
	peaks.name="DuskRange"
	peaks.mesh=HIGHLAND
	peaks.material_override=horizon
	peaks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peaks.ignore_occlusion_culling=true
	peaks.extra_cull_margin=33000.
	add_child(peaks)
	for mat in [grove,bough]:
		mat.shader=MAPLE
		mat.set_shader_parameter("shrine",origin)
		mat.set_shader_parameter("night",float(night))
		mat.set_shader_parameter("rock",GLINT)
		mat.set_shader_parameter("twigs",mat==bough)
		mat.set_shader_parameter("reach",Vector2.ONE)
	var data:=SOURCE.get_data().to_float32_array()
	var stands:Dictionary={}
	for i in range(0,data.size(),13):
		var x:=data[i]
		var z:=data[i+2]+origin.z
		var ground:float=sample.call(x,z)
		if ground<sea+2. or (absf(x)<288. and absf(z-5220.)<1140.): continue
		var h:=data[i+3]
		if sea<800. and absf(x+3610.)<1450. and absf(z+5550.)<650.:
			# The original woodland includes the ledges. Keep lower trees
			# behind the spurs instead of projecting them onto the cliffs.
			if data[i+1]+origin.y+h*.46<ground:continue
		var p:=Vector3(x,ground-.11*h,z)
		var yaw:=Vector3(data[i+4],0.,data[i+5])
		var at:=poses.size()
		poses.append(Transform3D(Basis(yaw,Vector3.UP*h,yaw.cross(Vector3.UP)),p))
		var beam:=chart.get_pixel(roundi(x/64.)+352,roundi(z/64.)+352).b
		pigments.append(Color(data[i+6],data[i+7],data[i+8],beam))
		growth.append(Color(data[i+9],data[i+10],data[i+11],data[i+12]))
		var cell:=Vector2i(floori(x/256.),floori(z/256.))
		if not cells.has(cell): cells[cell]=[]
		cells[cell].append(at)
		var page:=Vector2i(floori(x/1700.),floori(z/1700.))
		if not stands.has(page): stands[page]=[]
		stands[page].append(at)
	for group:Array in stands.values():
		var trees:=_batch(CROWNS,grove,group.size())
		for j in group.size(): _plant(trees,j,group[j])
	for index in 2:
		var details:=_batch(LIMBS[index],bough,LIMIT[index])
		details.visible_instance_count=0
		details.custom_aabb=AABB(Vector3(-7600.,-600.,-14600.),Vector3(15200.,3600.,22400.))
		close.append(details)
	_glow(sample,night)
	_saddle(land,night)
	RenderingServer.frame_pre_draw.connect(_near)

func _near():
	if not is_visible_in_tree(): return
	mist.set_shader_parameter("clock",terrain.get_shader_parameter("wind"))
	var camera:=get_viewport().get_camera_3d()
	if not camera: return
	var eye:=camera.global_position
	if eye.distance_squared_to(last)<56.*56.: return
	last=eye
	if absf(eye.y-origin.y)>1140.:
		for details in close: details.visible_instance_count=0
		return
	var middle:=Vector2i(floori(eye.x/256.),floori(eye.z/256.))
	var bins:=[]
	for i in 32: bins.append([])
	for x in range(-4,5):
		for z in range(-4,5):
			var list=cells.get(middle+Vector2i(x,z))
			if not list: continue
			for i in list:
				var d:=poses[i].origin.distance_squared_to(eye)
				if d>=1024.*1024.: continue
				bins[(16 if growth[i].r>.5 else 0)+floori(sqrt(d)/64.)].append(i)
	var reach:=Vector2.ZERO
	for k in 2:
		var count:=0
		var extent:=16
		for j in 16:
			var bin:Array=bins[k*16+j]
			if count+bin.size()>LIMIT[k]:
				extent=j
				break
			for i in bin:
				_plant(close[k],count,i)
				count+=1
		close[k].visible_instance_count=count
		reach[k]=maxf(1.,64.*extent-64.)
	grove.set_shader_parameter("reach",reach)
	bough.set_shader_parameter("reach",reach)

func _glow(sample:Callable,night:bool):
	var sockets:=SOCKETS.get_data().to_float32_array()
	var points:Array[Vector4]=[]
	var posts:=0
	for i in range(0,sockets.size(),4):
		var point:=origin+Vector3(sockets[i],sockets[i+1],sockets[i+2])
		var power:=sockets[i+3]
		if power>0.:
			# Settle the post on the same triangle as the collision query.
			var ground:float=sample.call(point.x,point.z)
			if ground<=origin.y-570.: continue
			point.y=ground+8.*power
			posts+=1
		points.append(Vector4(point.x,point.y,point.z,power))
	var cap:=ShaderMaterial.new()
	cap.shader=preload("res://scenery/ridge_post.gdshader")
	cap.set_shader_parameter("night",float(night))
	var foot:=_batch(POST,cap,posts)
	var glow:=ShaderMaterial.new()
	glow.shader=preload("res://scenery/ridge_glow.gdshader")
	glow.set_shader_parameter("night",float(night))
	glow.render_priority=-7
	var plane:=QuadMesh.new()
	plane.size=Vector2(2.,2.)
	var halo:=_batch(plane,glow,points.size())
	for i in points.size():
		var point:=points[i]
		var pos:=Vector3(point.x,point.y,point.z)
		if i<posts: foot.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*point.w),pos))
		halo.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
		halo.set_instance_custom_data(i,Color(point.w,0.,0.,0.))

func _saddle(land:ShaderMaterial,night:bool):
	terrain=land
	land.set_shader_parameter("lamps",SPILL)
	for mat in [grove,bough]: mat.set_shader_parameter("lamps",SPILL)
	var shelf:=PlaneMesh.new()
	shelf.size=Vector2(23000.,23000.)
	shelf.subdivide_width=61
	shelf.subdivide_depth=61
	var veil:=MeshInstance3D.new()
	mist.shader=preload("res://scenery/saddle.gdshader")
	mist.render_priority=-3
	mist.set_shader_parameter("origin",origin)
	mist.set_shader_parameter("rock",GLINT)
	mist.set_shader_parameter("chart",land.get_shader_parameter("chart"))
	mist.set_shader_parameter("night",float(night))
	veil.mesh=shelf
	veil.material_override=mist
	veil.position=origin
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.custom_aabb=AABB(Vector3(-11500.,-765.,-15400.),Vector3(23000.,830.,23000.))
	add_child(veil)
