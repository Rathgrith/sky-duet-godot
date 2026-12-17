extends RefCounted
## Offline mesh assembly. Encode the enamel, metal and light channels in
## vertices so the two in-flight copies never need a material per detail.
var colors:={"hull":Color("e1e7eb"),"metal":Color("8798aa"),"black":Color("121e2b"),
	"dark":Color("374962"),"gold":Color("e4ad5c"),"glass":Color("195478"),
	"light":Color("f1fffd"),"warning":Color("fa4e27")}
var surf:=SurfaceTool.new()
func setup(hue:Color):
	colors.glow=hue
	colors.paint=hue.darkened(.13)
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)

func _coat(m:String):
	surf.set_color(colors[m])
	var power:=1. if m=="glow" else .77 if m=="light" else .24 if m=="warning" else .0
	var metal:=.76 if m in ["gold","metal","dark"] else .47 if m in ["paint","black"] else .2
	surf.set_uv(Vector2(power,metal))

func _mesh(shape:PrimitiveMesh,at:Vector3,axes:Basis,m:String):
	_coat(m)
	var a:=shape.get_mesh_arrays()
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var normals:=axes.inverse().transposed()
	for j in a[Mesh.ARRAY_INDEX]:
		surf.set_normal((normals*n[j]).normalized())
		surf.add_vertex(axes*v[j]+at)

func box(p:Vector3,size:Vector3,mat:String,rot:=Vector3.ZERO):
	var b:=BoxMesh.new()
	b.size=size
	_mesh(b,p,Basis.from_euler(rot),mat)

func rod(a:Vector3,b:Vector3,r:float,mat:String,end:float=-1.,sides:int=10):
	var y:=a.direction_to(b)
	if y.is_zero_approx():return
	var x:Vector3=(Vector3.RIGHT if absf(y.z)>.99 else Vector3.BACK).cross(y).normalized()
	var tube:=CylinderMesh.new()
	tube.height=a.distance_to(b)
	tube.top_radius=end if end>=0. else r
	tube.bottom_radius=r
	tube.radial_segments=sides
	tube.rings=0
	_mesh(tube,(a+b)*.5,Basis(x,y,x.cross(y)),mat)

func egg(p:Vector3,radii:Vector3,mat:String,rot:=Vector3.ZERO):
	var b:=SphereMesh.new()
	b.radius=1.
	b.height=2.
	b.radial_segments=12
	b.rings=6
	_mesh(b,p,Basis.from_euler(rot)*Basis.from_scale(radii),mat)

func ring(p:Vector3,r:float,tube:float,mat:String,rot:=Vector3.ZERO):
	var b:=TorusMesh.new()
	b.inner_radius=maxf(.001,r-tube)
	b.outer_radius=r+tube
	b.rings=24
	b.ring_segments=6
	_mesh(b,p,Basis.from_euler(rot)*Basis(Vector3.RIGHT,PI*.5),mat)

func _face(a:Vector3,b:Vector3,c:Vector3):
	var normal:=(b-a).cross(c-a).normalized()
	if normal.is_zero_approx():return
	surf.set_normal(normal)
	surf.add_vertex(a)
	surf.add_vertex(c)
	surf.add_vertex(b)

func plate(points:Array,thickness:float,mat:String):
	_coat(mat)
	var origin:Vector3=points[0]
	var edge:Vector3=points[1]-origin
	var d:=edge.cross(points[2]-origin).normalized()*thickness*.5
	for i in range(1,points.size()-1):
		_face(origin+d,points[i]+d,points[i+1]+d)
		_face(origin-d,points[i+1]-d,points[i]-d)
	for i in points.size():
		var a:Vector3=points[i]
		var b:Vector3=points[(i+1)%points.size()]
		_face(a-d,b-d,b+d)
		_face(a-d,b+d,a+d)

func bake()->ArrayMesh:
	surf.index()
	return surf.commit()
