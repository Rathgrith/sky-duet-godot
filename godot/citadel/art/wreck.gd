extends Node3D
## Separate the baked triangle topology by its original centroids. Prepare
## a small chunk while the encounter is running, then reuse it on retries.
const Hardware:=preload("res://citadel/art/hardware.gd")
const Source:=preload("res://scenery/fortress.gd")
static var cached: Array[ArrayMesh]=[]
var pieces: Array[MeshInstance3D]=[]
var rim:=Node3D.new()
var coating:=ShaderMaterial.new()
var _builders: Array[Piece]=[]
var _original: Array=[]
var _cursor:=0
var _source:=0

class Piece:
	var remap:=PackedInt32Array()
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var tint:=PackedColorArray()
	var triangles:=PackedInt32Array()
	func commit() -> ArrayMesh:
		var data: Array=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=vertices
		data[Mesh.ARRAY_NORMAL]=normals
		data[Mesh.ARRAY_COLOR]=tint
		data[Mesh.ARRAY_INDEX]=triangles
		var shape:=ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return shape

func _init():
	visible=false
	coating.shader=preload("res://citadel/art/scorched.gdshader")
	rim.position=Vector3(0,29,-2)
	add_child(rim)

func prepare(urgent:bool) -> void:
	if not pieces.is_empty(): return
	while cached.is_empty() and _source<2:
		var wheel:=_source>0
		var start:=6 if wheel else 0
		var count:=8 if wheel else 6
		if _original.is_empty():
			var mesh:ArrayMesh=Source.WHEEL if wheel else Source.HULL
			_original=mesh.surface_get_arrays(0)
			for i in count:
				var part:=Piece.new()
				part.remap.resize(_original[Mesh.ARRAY_VERTEX].size())
				_builders.append(part)
		var coords:PackedVector3Array=_original[Mesh.ARRAY_VERTEX]
		var normal:PackedVector3Array=_original[Mesh.ARRAY_NORMAL]
		var color:PackedColorArray=_original[Mesh.ARRAY_COLOR]
		var indices:PackedInt32Array=_original[Mesh.ARRAY_INDEX]
		var limit:=indices.size() if urgent else mini(indices.size(),_cursor+4800)
		for i in range(_cursor,limit,3):
			var p:=(coords[indices[i]]+coords[indices[i+1]]+coords[indices[i+2]])/3.
			var k:=0
			if wheel:
				k=posmod(floori(4.*atan2(p.y,p.x)/PI+8.),8)
			elif absf(p.x)<103. and p.y>129. and p.z<5.:
				k=1
			elif absf(p.x)>=209.:
				k=2+int(p.x>0.)+2*int(absf(p.x)>441.)
			var part:=_builders[start+k]
			for j in range(i,i+3):
				var old:=indices[j]
				if part.remap[old]==0:
					part.vertices.append(coords[old])
					part.normals.append(normal[old])
					part.tint.append(color[old])
					part.remap[old]=part.vertices.size()
				part.triangles.append(part.remap[old]-1)
		_cursor=limit
		if limit<indices.size(): return
		_cursor=0
		_source+=1
		_original.clear()
	if cached.is_empty():
		for part in _builders:
			cached.append(part.commit())
	_builders.clear()
	_original.clear()
	for i in cached.size():
		pieces.append(Hardware.part(self if i<6 else rim,cached[i],Vector3.ZERO,coating))

static func phase(fall:float) -> float:
	var u:=fall/2.45
	return u if u<1.2 else 1.2+1.48*(1.-exp(-(u-1.2)/1.48))

func _hinge(i:int,pivot:Vector3,d:Vector3,rotation_:Vector3):
	var b:=Basis.from_euler(rotation_,EULER_ORDER_XYZ)
	pieces[i].transform=Transform3D(b,pivot+d-b*pivot)

func place(t:float,u:float):
	visible=u>=.19
	if not visible:return
	prepare(true)
	coating.set_shader_parameter("windows",.023+.977*(1.-smoothstep(.24,.73,u)))
	rim.basis=Basis.from_euler(Vector3(.04,0.,t*.081),EULER_ORDER_XYZ)
	for i in 8:
		var a:=(i+.5)*PI/4.
		var x:=cos(a)
		var y:=sin(a)
		var dt:=maxf(0.,u-.19-.029*(i*5%7))
		var d:=dt*(127.+41.*(i%4))
		_hinge(i+6,Vector3(x*330.,y*330.,0.),Vector3(d*x,d*y-345.*dt*dt,dt*138.*sin(i*8.5)),
			Vector3(dt*(1.3+sin(a*4.)),dt*2.15*x,dt*.92*sin(i*3.9)))
	for s: float in [-1.,1.]:
		var k:=3 if s>0. else 2
		var dt:=maxf(.0,u-(.46 if s>0. else .325))
		var j:=maxf(0.,dt-.15)
		_hinge(k,Vector3(s*218.,10.,32.),Vector3(s*92.*dt,-274.*dt*dt,87.*dt*s),
			Vector3(dt*.85*s,dt*.8,-s*dt*dt*2.35))
		_hinge(k+2,Vector3(s*443.,26.,107.),Vector3(s*(dt*92.+j*107.),-455.*dt*dt-136.*j*j,35.*dt-108.*j),
			Vector3(dt*.85*s-j*3.,dt*.8+j*s,-s*(dt*dt*2.35+j*1.4)))
	var v:=maxf(0.,u-.52)
	_hinge(1,Vector3(0,128,-76),Vector3(-98.*v,52.*v-360.*v*v,-128.*v),Vector3(v*1.25,v*.58,v*2.16))
