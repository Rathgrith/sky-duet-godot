extends RefCounted
# Geometry is authored around a unit socket. Share immutable meshes between
# both wing jewels, the large centre jewel and subsequent campaign retries.

const INK := Color("17152900")
const PLUM := Color("57162600")
const STEEL := Color("40486600")
const RED := Color("98263700")
const BRASS := Color("e3b36300")
const GOLD := Color("ffbb5763")
const RUBY := Color("ff28426c")

static var frame: ArrayMesh
static var dial: ArrayMesh
static var scar: ArrayMesh
static var glass: SphereMesh
static var finish: ShaderMaterial
var _st := SurfaceTool.new()
var _seed := 276

func _polar(a: float, r: float, z: float) -> Vector3:
	return Vector3(cos(a)*r,sin(a)*r,z)

func _face(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	_st.set_color(tint)
	_st.set_normal((b-a).cross(c-a).normalized())
	_st.add_vertex(a)
	_st.add_vertex(c)
	_st.add_vertex(b)

func _strip(radius:float,w:float,a:float,b:float,z:float,n:int,tint:Color) -> void:
	var low := radius-.5*w
	var high := radius+.5*w
	for i in n:
		var u := lerpf(a,b,float(i)/n)
		var v := lerpf(a,b,float(i+1)/n)
		_face(_polar(u,low,z),_polar(u,high,z),_polar(v,high,z),tint)
		_face(_polar(u,low,z),_polar(v,high,z),_polar(v,low,z),tint)

func _ring(r:float,w:float,z:float,tint:Color) -> void:
	_st.set_color(tint)
	for i in 80:
		for j in 6:
			for index: int in [0,2,1,1,2,3]:
				var a := TAU*(i+(index&1))/80.
				var v := TAU*(j+(index>>1))/6.
				_st.set_normal(_polar(a,cos(v),sin(v)))
				_st.add_vertex(_polar(a,r+w*cos(v),z+w*sin(v)))

func _petal(a:float,tint:Color,r:float,z:float,x:float,y:float,d:float) -> void:
	var p := _polar(a,r,z)
	var u := _polar(a,x,0.)
	var v := _polar(a+PI/2.,y,0.)
	var points := [p+u,p+v,p-u,p-v]
	for j in 4:
		_face(p+Vector3.BACK*d,points[j],points[(j+1)%4],tint)
		_face(p-Vector3.BACK*d,points[(j+1)%4],points[j],tint)

func _bezel() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring(.896,.061,0.,STEEL)
	_ring(.946,.013,.035,BRASS)
	_ring(.542,.11,.311,INK)
	_ring(.596,.026,.389,BRASS)
	_ring(.472,.038,.36,BRASS)
	_ring(.433,.011,.38,GOLD)
	for i in 8:
		var a:=i*PI/4.
		_petal(a,INK if i%2 else STEEL,.655,0.,.446,.335,.408)
		_petal(a,BRASS,.743,.19,.332,.179,.192)
		_petal(a,PLUM if i%2 else RED,.744,.229,.281,.147,.201)
		_petal(a,BRASS,.791,.387,.149,.066,.082)
		_petal(a,RUBY,.791,.438,.086,.038,.055)
		_petal(a+PI/8.,BRASS,.806,.126,.168,.073,.106)
		_petal(a+PI/8.,INK,.793,.181,.122,.048,.083)
		_petal(a+PI/8.,GOLD,.798,.236,.055,.022,.031)
		_strip(.553,.068,a-.084,a+.084,.432,7,BRASS)
		_strip(.613,.011,a+.132,a+PI/4.-.132,.414,14,GOLD)
		for j in range(-2,3):
			var b:=a+PI/8.+j*.074
			_strip(.547,.037 if j else .073,b-.014,b+.014,.431,3,BRASS if j else RUBY)
	_st.index()
	return _st.commit()

# The torn leaves use a private deterministic sequence. Rendering an extra
# damaged socket cannot affect gameplay's random draws.
func _rand() -> float:
	_seed=(_seed+0x6d2b79f5)&0xffffffff
	var t:=((_seed^(_seed>>15))*(_seed|1))&0xffffffff
	t=((t+(t^(t>>7))*(61|t))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func _heated(v:Vector3) -> Color:
	var k:=maxf(1.,maxf(v.x,maxf(v.y,v.z)))
	return Color(sqrt(v.x/k),sqrt(v.y/k),sqrt(v.z/k),.25*k)

func _socket() -> ArrayMesh:
	var soot:=_heated(Vector3(.009,.006,.01))
	var seam:=_heated(Vector3(2.36,.29,.017))
	var alloy:=_heated(Vector3(.063,.034,.03))
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step:=TAU/28.
	for i in 28:
		var angle:=i*step
		_face(Vector3(0,0,2),_polar(angle,47,2.36),_polar(angle+step,47,2.36),_heated(Vector3(3.35,.95,.052)) if i%5==1 else seam)
		var depth:=3.+pow(_rand(),2.)*25.
		var r:=10.+_rand()*23.
		var gap:=.03+_rand()*.13
		var a:=_polar(angle,48,3.36)
		var b:=_polar(angle+step,48,3.36)
		var c:=_polar(angle+.97*step,r+5.,2.36+depth*.55)
		var d:=_polar(angle+gap*step,r,2.36+depth)
		var p:=_polar(angle+.51*step,r+2.+_rand()*5.,2.36+depth*.9+8.*_rand())
		var q:=_polar(angle,r,3.36)
		_face(a,b,c,alloy if _rand()>.81 else soot)
		_face(a,c,p,_heated(Vector3(.026,.016,.024)))
		_face(a,p,d,soot if i%3 else alloy)
		_face(a,d,q,_heated(Vector3(.34,.033,.009)))
		_face(p,c,d,seam if _rand()<.36 else alloy)
		if i%3:
			_face(d,p,_polar(angle+.44*step,r+1.,2.36+depth*.64),_heated(Vector3(.74,.101,.011)) if i%2 else seam)
	return _st.commit()

func prepare() -> void:
	if frame: return
	frame=_bezel()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_strip(1.1435,.139,0.,TAU,.242,160,Color.WHITE)
	dial=_st.commit()
	scar=_socket()
	glass=SphereMesh.new()
	glass.radius=1.
	glass.height=2.
	glass.radial_segments=56
	glass.rings=36
	finish=ShaderMaterial.new()
	finish.shader=preload("res://citadel/art/polish.gdshader")

static func part(parent: Node3D, geometry:Mesh, position:Vector3, mat:Material) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=geometry
	node.position=position
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
