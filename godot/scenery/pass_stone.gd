extends MeshInstance3D
## The pass uses the original overhanging basalt columns. A 48-m grid
## indexes their projected triangles, retaining the uppermost ledge for
## terrain warnings and low flight. The drawable mesh also blocks rays.
const STONE=preload("res://scenery/pass_stone.res")
const LIGHT=preload("res://scenery/pass_light.res")
const STEP:=48.
var bins:={}
var faces:PackedVector3Array

func setup(world):
	name="TwilightPass"
	world._landmarks.walls.set_shader_parameter("bell_pass",true)
	RenderingServer.frame_pre_draw.connect(_flutter)
	mesh=STONE
	material_override=world._land
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var map:=ImageTexture.create_from_image(LIGHT)
	for surface in [world._land,world._sea]:surface.set_shader_parameter("pass_light",map)
	var hull:=StaticBody3D.new()
	hull.collision_layer=8
	hull.collision_mask=0
	var shape:=CollisionShape3D.new()
	shape.shape=mesh.create_trimesh_shape()
	shape.shape.backface_collision=true
	hull.add_child(shape)
	add_child(hull)
	faces=mesh.get_faces()
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var low:=a.min(faces[i+1]).min(faces[i+2])/STEP
		var high:=a.max(faces[i+1]).max(faces[i+2])/STEP
		for z in range(floori(low.z),floori(high.z)+1):
			for x in range(floori(low.x),floori(high.x)+1):
				var key:=z*128+x
				if not bins.has(key):bins[key]=[]
				bins[key].append(i)

func height_at(x:float,z:float)->float:
	var offset:=absf(x+3610.)
	if offset<370. or offset>1470. or z< -5870. or z> -4975.:return -INF
	var candidates=bins.get(floori(z/STEP)*128+floori(x/STEP))
	if not candidates:return -INF
	var y:=-INF
	for i in candidates:
		var a:=faces[i]
		var b:=faces[i+1]-a
		var c:=faces[i+2]-a
		var q:=b.x*c.z-c.x*b.z
		if absf(q)<.0000001:continue
		var u:=((x-a.x)*c.z-(z-a.z)*c.x)/q
		var v:=((z-a.z)*b.x-(x-a.x)*b.z)/q
		if u>=-.00000001 and v>=-.00000001 and u+v<=1.00000001:
			y=maxf(y,a.y+u*b.y+v*c.y)
	return y


func _flutter():
	var world=get_parent()
	world._landmarks.walls.set_shader_parameter("pass_clock",world._wind)
