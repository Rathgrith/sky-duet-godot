extends MultiMeshInstance3D
## Water contact history in world space. A fixed cross-section on the GPU
## reads two adjacent samples for each 1/90 s interval and fades in place.
const STEP:=1./90.
const LIFE:=1.84
const COUNT:=170
const SECTION:=[0.,.23,.45,.57,.64,.70,.76,.84,.93,1.]
const FILM=preload("res://air/wake.gdshader")
var data:=PackedFloat32Array()
var history:ImageTexture
var paint:ShaderMaterial
var head:=-1
var count:=0
var run:=0
var last:=-1.
var next:=0.
var span:=0.
var previous:=Vector3.ZERO
var lateral:=Vector3.ZERO
var strength:=0.
var seed:=22729

func _rand()->float:
	seed=(seed+0x6d2b79f5)&0xffffffff
	var t:=((seed^(seed>>15))*(seed|1))&0xffffffff
	t=((t+((t^(t>>7))*(61|t)))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func _table()->Image:
	return Image.create_from_data(COUNT,2,false,Image.FORMAT_RGBAF,data.to_byte_array())

func _setup(g):
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for side in [-1.,1.]:
		for i in SECTION.size()-1:
			var start:=vertices.size()
			for c in 4:
				vertices.append(Vector3(side*SECTION[i+c%2],float(c/2),0.))
				uv.append(Vector2.ZERO)
			indices.append_array([start,start+1,start+2,start+1,start+3,start+2])
		for j in 6:
			var start:=vertices.size()
			for c in 4:
				vertices.append(Vector3(side,0.,j+1))
				uv.append(Vector2(c%2,c/2)*2.-Vector2.ONE)
			indices.append_array([start,start+1,start+2,start+1,start+3,start+2])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var section:=ArrayMesh.new()
	section.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var rows:=MultiMesh.new()
	rows.mesh=section
	rows.transform_format=MultiMesh.TRANSFORM_3D
	rows.instance_count=COUNT-1
	for i in COUNT-1:rows.set_instance_transform(i,Transform3D.IDENTITY)
	multimesh=rows
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(Vector3.ONE*(-65000.),Vector3.ONE*130000.)
	var drops:=PackedFloat32Array()
	for i in 480*4:drops.append(_rand())
	data.resize(COUNT*8)
	history=ImageTexture.create_from_image(_table())
	paint=ShaderMaterial.new()
	paint.shader=FILM
	paint.render_priority=3
	paint.set_shader_parameter("track",history)
	paint.set_shader_parameter("drops",ImageTexture.create_from_image(Image.create_from_data(480,1,false,Image.FORMAT_RGBAF,drops.to_byte_array())))
	paint.set_shader_parameter("field",g.sky._cloud.get_shader_parameter("detail"))
	paint.set_shader_parameter("night",float(g.host.night))
	material_override=paint

func _power(g,h:float,pace:float)->float:
	if h<=0. or h>=36. or g.human or g.duo.recall or g.cut or g.down or pace<=65.:return 0.
	if g.sky.height_at(g.pos.x,g.pos.z)>g.sky.water_level+.01:return 0.
	return smoothstep(65.,188.,pace)*(1.-smoothstep(2.,36.,h))*(.75+.25*smoothstep(175.,395.,pace))

func _sample(t:float,p:Vector3,n:Vector3,power:float):
	if power<=0.:
		last=-1.
		return
	var dt:=t-last
	var d:=previous.distance_to(p)
	if last>=0. and dt==0. and d<.0001:return
	var cut:=last<0. or dt<=0. or dt>.23 or p.y!=previous.y or d>dt*550.+3. or lateral.dot(n)<.75
	if cut:
		next=t
		run+=1
		span=0.
	while next<=t+1e-7:
		head=(head+1)%COUNT
		count=mini(count+1,COUNT)
		var k:=4*head
		var a:=1. if cut else clampf((next-last)/dt,0.,1.)
		var at:=previous.lerp(p,a)
		data[k]=at.x
		data[k+1]=at.z
		data[k+2]=next
		data[k+3]=run
		k+=4*COUNT
		data[k]=lerpf(lateral.x,n.x,a)
		data[k+1]=lerpf(lateral.z,n.z,a)
		data[k+2]=lerpf(strength,power,a)
		data[k+3]=span+(0. if cut else d*a)
		next+=STEP
	if not cut:span+=d
	previous=p
	lateral=n
	strength=power
	last=t

func advance(g):
	var now:float=g.time
	var h:float=g.sky.water_level
	var vector:=Vector3(-g.velocity.z,0.,g.velocity.x)
	var power:=_power(g,g.pos.y-h,vector.length())
	if not paint:
		if power<=0.:return
		_setup(g)
	if count and now<data[head*4+2]:
		count=0
		last=-1.
	while count and now-data[posmod(head-count+1,COUNT)*4+2]>LIFE:count-=1
	var before:=head
	_sample(now,Vector3(g.pos.x,h,g.pos.z),vector.normalized(),power)
	if before!=head:history.update(_table())
	visible=count>=2
	if not visible:return
	multimesh.visible_instance_count=count-1
	paint.set_shader_parameter("start",head)
	paint.set_shader_parameter("moment",now)
	paint.set_shader_parameter("level",h)
