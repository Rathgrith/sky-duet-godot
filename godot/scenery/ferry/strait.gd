extends RefCounted
## Night Ferry. Units are metres. All triangles share two static batches per
## shore. Collision lookups read the same elevation and triangle data.
const SKY=preload("res://scenery/ferry/sky.gdshader")
const WATER=preload("res://scenery/ferry/water.gdshader")
const ICE=preload("res://scenery/ferry/ice.gdshader")
const CLEAR:=3000.
const GRID:=144.
const EDGE:=5184.
const SX:=121
const SZ:=353
const NEAR:=-(SZ-1)*.5*GRID
const BUCKET:=312.
var _heights:=PackedFloat32Array()
var _bergs:=PackedVector3Array()
var _indices:=PackedInt32Array()
var _tint:=PackedVector2Array()
var _cells:={}
var _rng:=RandomNumberGenerator.new()
var floes:=0
var spires:=0

func setup(world, ocean:Texture2D)->void:
	var land:ShaderMaterial=world._land
	var sea:ShaderMaterial=world._sea
	land.shader=ICE
	sea.shader=WATER
	for mat in [land,sea]:
		mat.set_shader_parameter("sun",world.SUN.normalized())
		mat.set_shader_parameter("ocean",ocean)
	land.set_shader_parameter("rock",preload("res://scenery/fall_grain.res"))
	land.set_shader_parameter("basalt",preload("res://scenery/ridge_stone.res"))
	var sheet:=PlaneMesh.new()
	sheet.size=Vector2(140000,140000)
	# Split the polar sheet so distant wakes and the waterline retain
	# matching depth precision on the compatibility renderer.
	sheet.subdivide_width=24
	sheet.subdivide_depth=24
	world._surface(sheet,sea).name="PolarSea"
	_rng.seed=819303
	_heights.resize(SX*SZ*2)
	_coast(world,-1)
	_coast(world,1)
	_pack(-1)
	_pack(1)
	var blocks:=_mesh(_bergs,_indices,_tint)
	world._surface(blocks,land).name="DriftIce"
	_tint.clear()

# Shelves ending in abrupt calving fronts rise into eroded mountains.
# A small number of fine ripples are evaluated only at setup, not per frame.
func _coast(world,side:int):
	var noise:=FastNoiseLite.new()
	noise.seed=722+side*59
	noise.frequency=.00026
	noise.fractal_octaves=5
	noise.fractal_gain=.52
	var ridges:=FastNoiseLite.new()
	ridges.seed=962+side*17
	ridges.frequency=.00021
	ridges.fractal_type=FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves=4
	var offset:=SX*SZ if side>0 else 0
	var pos:=PackedVector3Array()
	var faces:=PackedInt32Array()
	var normal:=PackedVector3Array()
	var uv:=PackedVector2Array()
	pos.resize(SX*SZ)
	normal.resize(SX*SZ)
	uv.resize(SX*SZ)
	for j in SZ:
		var z:=NEAR+j*GRID
		var coast:=7550.+3200.*noise.get_noise_1d(z*.48)+1610.*noise.get_noise_1d(z*1.74)
		coast=maxf(coast,EDGE+GRID*2.)
		var shelf:=410.+460.*noise.get_noise_1d(z*.72+4600.)
		var chain:=1.+.34*sin(.00043*z+side*1.9)+.13*cos(.00071*z+side*4.77)
		for i in SX:
			var k:=j*SX+i
			var x:float=(EDGE+i*GRID)*side
			var q:=noise.get_noise_2d(x,z)
			var crag:=ridges.get_noise_2d(x,z*1.28)
			var depth:=absf(x)-coast+q*371.
			var cap:=shelf+q*185.+crag*81.
			var height:=lerpf(-41.,cap,smoothstep(-70.,193.,depth))
			var rise:=smoothstep(160.,6140.,depth)
			var peak:=noise.get_noise_2d(x*.33,z*.38)
			height+=rise*maxf(116.,chain*(1030.+q*710.+peak*1780.+crag*580.))
			_heights[k+offset]=height
			pos[k]=Vector3(x,height,z)
			uv[k]=Vector2(0.,smoothstep(380.,2850.,depth))
			if j==0 or i==0 or depth< -1530.:continue
			var a:=k-SX-1
			faces.append(a)
			faces.append(a+1)
			faces.append(k-1)
			faces.append(k)
			faces.append(k-1)
			faces.append(a+1)
	for j in SZ:
		for i in SX:
			var k:=j*SX+i
			var dx:=pos[k-int(i>0)].y-pos[k+int(i<SX-1)].y
			var dz:=pos[k-SX*int(j>0)].y-pos[k+SX*int(j<SZ-1)].y
			normal[k]=Vector3(dx*side,2.*GRID,dz).normalized()
	var cap:=_mesh(pos,faces,uv,normal)
	world._surface(cap,world._land).name="GlacierEast" if side>0 else "GlacierWest"

func _mesh(p:PackedVector3Array,faces:PackedInt32Array,uv:PackedVector2Array,n:=PackedVector3Array())->ArrayMesh:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=p
	arrays[Mesh.ARRAY_INDEX]=faces
	arrays[Mesh.ARRAY_TEX_UV]=uv
	if not n.is_empty(): arrays[Mesh.ARRAY_NORMAL]=n
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _pack(side:int):
	# A handful of large, broken tabular blocks provide close fly-by scale.
	for i in 29:
		var z:float=-17800.+i*1260.+_rng.randf_range(-375.,375.)
		var x:float=side*_rng.randf_range(3880.,6230.)
		var radius:=_rng.randf_range(176.,438.)
		_piece(Vector2(x,z),radius,radius*_rng.randf_range(.45,1.26),true)
		for j in 5:
			var p:=Vector2(x,z)+Vector2.from_angle(_rng.randf()*TAU)*_rng.randf_range(radius*.69,radius*1.74)
			var half:=_rng.randf_range(46.,radius*.56)
			_piece(p,half,half*_rng.randf_range(.21,.89),true)
	# Floes drift in broken rafts instead of filling the lane uniformly.
	for i in 88:
		var origin:=Vector2(side*_rng.randf_range(3260.,7170.),_rng.randf_range(-18600.,18600.))
		var bearing:=_rng.randf_range(-.64,.64)
		for j in 17:
			var p:=origin+Vector2(_rng.randf_range(-396.,396.),_rng.randf_range(-764.,764.)).rotated(bearing)
			var radius:=14.+pow(_rng.randf(),2.)*123.
			_piece(p,radius,_rng.randf_range(2.,11.),false)

func _piece(p:Vector2,r:float,h:float,tall:bool):
	if absf(p.x)<CLEAR+1.45*r or _shelf(p.x,p.y)>0.:return
	if tall:spires+=1
	else:floes+=1
	var n:=_rng.randi_range(8,12) if tall else _rng.randi_range(5,8)
	var first:=_bergs.size()
	var start:=_indices.size()
	var axis:=Vector2.from_angle(_rng.randf()*TAU)
	var slope:=_rng.randf_range(.08,.54) if tall else .07
	var stretch:=_rng.randf_range(.41,1.)
	var top:=_rng.randf_range(.22,.94) if tall else .98
	var tint:=Vector2(1.,_rng.randf_range(.4,1.))
	_bergs.append(Vector3(p.x,h*(1.58-top*.56 if tall else 1.02),p.y))
	_tint.append(tint)
	for i in n:
		var angle:float=TAU*(i+_rng.randf_range(-.21,.21))/n
		var ray:=(axis*cos(angle)*stretch+axis.orthogonal()*sin(angle))*r*_rng.randf_range(.74,1.16)
		var y:float=h*(1.+slope*cos(angle)+_rng.randf_range(-.15,.15))
		var lip:=ray*top
		_bergs.append(Vector3(p.x+lip.x,y,p.y+lip.y))
		_bergs.append(Vector3(p.x+ray.x,-3.,p.y+ray.y))
		_tint.append(tint)
		_tint.append(tint)
		var a:=first+1+i*2
		var b:=first+1+((i+1)%n)*2
		_indices.append(first)
		_indices.append(a)
		_indices.append(b)
		_indices.append(a)
		_indices.append(b)
		_indices.append(a+1)
		_indices.append(b)
		_indices.append(b+1)
		_indices.append(a+1)
	var bounds:=Rect2(p-Vector2.ONE*r*1.16,Vector2.ONE*r*2.32)
	var entry:=[bounds,start,_indices.size()]
	for x in range(floori(bounds.position.x/BUCKET),floori(bounds.end.x/BUCKET)+1):
		for z in range(floori(bounds.position.y/BUCKET),floori(bounds.end.y/BUCKET)+1):
			var key:=Vector2i(x,z)
			if not _cells.has(key):_cells[key]=[]
			_cells[key].append(entry)

func _shelf(x:float,z:float)->float:
	var u:=(absf(x)-EDGE)/GRID
	var v:=(z-NEAR)/GRID
	if u<0. or u>=SX-1 or v<0. or v>=SZ-1:return 0.
	var i:=int(v)*SX+int(u)+(SX*SZ if x>0. else 0)
	u-=int(u)
	v-=int(v)
	var right:=_heights[i+1]
	var north:=_heights[i+SX]
	if u+v<1.:
		return maxf(.0,_heights[i]*(1.-u-v)+u*right+v*north)
	return maxf(.0,_heights[i+SX+1]*(u+v-1.)+(1.-u)*north+(1.-v)*right)

func height_at(x:float,z:float)->float:
	if absf(x)<=CLEAR:return 0.
	var h:=_shelf(x,z)
	if absf(x)>8500. or h>1020.:return h
	var bucket:=Vector2i(floori(x/BUCKET),floori(z/BUCKET))
	if not _cells.has(bucket):return h
	var p:=Vector2(x,z)
	for piece in _cells[bucket]:
		if not piece[0].has_point(p):continue
		var i:int=piece[1]
		while i<piece[2]:
			var a:=_bergs[_indices[i]]
			var b:=_bergs[_indices[i+1]]-a
			var c:=_bergs[_indices[i+2]]-a
			i+=3
			var det:=b.x*c.z-c.x*b.z
			if absf(det)<.00001:continue
			var u:=((x-a.x)*c.z-(z-a.z)*c.x)/det
			var v:=((z-a.z)*b.x-(x-a.x)*b.z)/det
			if u>=0. and v>=0. and u+v<=1.:
				h=maxf(h,a.y+b.y*u+c.y*v)
	return h
