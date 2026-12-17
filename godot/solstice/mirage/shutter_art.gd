extends RefCounted
## The wall is a single curved, triangulated sheet. UV2 holds each shard's
## pivot in the plane. Barycentric RGB is also used for the polished bevels.
const Glass=preload("res://solstice/mirage/shutter_glass.gdshader")
const Sun=preload("res://solstice/mirage/shutter_sun.gdshader")
const W:=330.
const H:=235.
const COUNT:=24
const COLORS:=[Color.RED,Color.GREEN,Color.BLUE]
static var shell:ArrayMesh
static var wakes:Array[Vector3]=[]
var root:Node3D
var facets:MeshInstance3D
var nucleus:MeshInstance3D
var glass:ShaderMaterial
var sun:ShaderMaterial

static func _point(i:int,k:int)->Vector3:
	if not k:return Vector3(0.,0.,24.)
	var angle:=TAU*(float(i)+(0. if k%2==0 else .47))/COUNT
	var radius:float=1. if k==4 else [.0,.19,.49,.76][k]+.07*cos(6.*angle+.4*k)
	var relief:=.0 if k==4 else 12.*cos(5.*angle+.34*k)+6.*sin(3.*angle)
	return Vector3(W*cos(angle)*radius,H*sin(angle)*radius,24.*(1.-radius)+relief)

static func _sheet()->ArrayMesh:
	if shell:return shell
	wakes.clear()
	var points:=PackedVector3Array()
	var centers:=PackedVector2Array()
	var colors:=PackedColorArray()
	for k in 4:
		for i in COUNT:
			var a:=_point(i,k)
			var b:=_point(i+1,k)
			var c:=_point(i+1,k+1)
			var d:=_point(i,k+1)
			var planes:=[[a,d,c],[a,c,b]] if k%2==0 else [[a,d,b],[b,d,c]]
			if not k:planes.resize(1)
			for plane in planes:
				var avg:Vector3=(plane[0]+plane[1]+plane[2])/3.
				var seed_:float=fposmod((i*3.+k*7.+avg.y)*.339,.99)
				if points.size()%21==0:wakes.append(Vector3(avg.x,avg.y,floorf(seed_*255.)/255.))
				for j in 3:
					points.append(plane[j])
					centers.append(Vector2(avg.x,avg.y))
					colors.append(Color(COLORS[j],seed_))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV2]=centers
	shell=ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return shell

func _mesh(label:String,shape:Mesh,paint:ShaderMaterial)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.name=label
	m.mesh=shape
	m.material_override=paint
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	return m

func _build(g):
	root=Node3D.new()
	root.name="MirrorShutter"
	g.add_child(root)
	glass=ShaderMaterial.new()
	glass.shader=Glass
	glass.render_priority=2
	facets=_mesh("Shards",_sheet(),glass)
	sun=ShaderMaterial.new()
	sun.shader=Sun
	sun.render_priority=3
	var bloom:=QuadMesh.new()
	bloom.size=Vector2(804.,568.)
	nucleus=_mesh("Sunstone",bloom,sun)
	nucleus.position.z=31.

func clear():
	if is_instance_valid(root):
		root.hide()
		root.queue_free()
	root=null
	facets=null
	nucleus=null
	glass=null
	sun=null

func draw(g,at:Vector3,forward:Vector3,wing:Vector3,time:float,lock:float,power:float,fade:float,broken:bool):
	if fade>=1.:
		if is_instance_valid(root):root.hide()
		return
	if not is_instance_valid(root):_build(g)
	root.show()
	var dir:=forward.normalized() if not forward.is_zero_approx() else Vector3.FORWARD
	var up:=Vector3.UP if absf(dir.y)<.999 else Vector3.BACK
	var frame:=Basis.looking_at(dir,up)
	root.transform=Transform3D(frame,at)
	var goal:=frame.transposed()*(wing-at)
	var t:=clampf(fade,.0,1.)
	var state:=Vector4(time,clampf(lock,.0,1.),clampf(power,.0,1.),t)
	for shader in [glass,sun]:
		shader.set_shader_parameter("state",state)
		shader.set_shader_parameter("reversed",broken)
	glass.set_shader_parameter("arrival",goal)
	# Extend culling only as far as the actual reflection travels.
	var box:=AABB(Vector3(-575.,-480.,-350.),Vector3(1150.,960.,700.))
	if broken:box=box.merge(AABB(goal-Vector3.ONE*350.,Vector3.ONE*700.))
	facets.custom_aabb=box
	nucleus.visible=t<.59
	if broken and t>.06:_tails(g,goal,t)

# Only one facet per seven carries a streak. Use the same pivot, tumble,
# and stagger as the GPU to avoid disjoint tails on a moving emitter.
func _ray(facet:Vector3,goal:Vector3,t:float)->Vector3:
	var rise:=smoothstep(.0,.42,t)
	var seed_:float=facet.z
	var r:=2.*seed_-1.
	var v:=Vector2(facet.x,facet.y).rotated(-r*rise)*(1.+.54*rise)
	var u:=smoothstep(.07+seed_*.16,.86+seed_*.14,t)
	return root.transform*Vector3(v.x,v.y,r*rise*87.).lerp(goal,u)

func _tails(g,goal:Vector3,t:float):
	var opacity:=smoothstep(.06,.32,t)*(1.-smoothstep(.78,.995,t))
	var lag:=clampf(357./maxf(1.,goal.length()),.024,.075)
	for p in wakes:
		var tip:=_ray(p,goal,t)
		var mid:=_ray(p,goal,t-lag)
		g.fx.streak(mid,tip,3.8,Color(.28,.89,1.,.65*opacity))
		g.fx.streak(_ray(p,goal,t-lag*2.),mid,2.7,Color(.11,.61,1.,.23*opacity))
