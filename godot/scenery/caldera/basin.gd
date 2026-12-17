extends RefCounted
## Red basin. All coordinates are world metres. One static terrain patch
## repeats with different displacements; the eroded pinnacles have their own
## exact collision fans. Neither geometry nor shadow maps rebuild in flight.
const SKY=preload("res://scenery/caldera/sun.gdshader")
const CLOUDS=preload("res://scenery/caldera/vortex.gdshader")
const AIR=preload("res://scenery/caldera/dust.gdshader")
const MESA=preload("res://scenery/caldera/mesa.gdshader")
const SUN:=Vector3(.25,.163,-1.)
const N:=480
const W:=N+1
const CELL:=112.
const EDGE:=N*CELL*.5
const BLOCK:=80
const BUCKET:=670.
const LEVELS:=[0.,.21,.33,.44,.51,.78,.84,.89,.958,1.]
const PROFILES:=[
	[1.64,1.16,.986,.928,.901,.868,.799,.777,.739,.67],
	[1.64,1.41,1.23,1.18,.798,.723,.668,.503,.48,.434],
	[1.64,1.09,.816,.703,.687,.592,.568,.554,.447,.32],
	[1.64,1.35,1.27,1.15,1.01,.978,.954,.91,.836,.79],
	[1.64,1.08,.916,.779,.413,.396,.355,.306,.29,.242],
]
# Broad mesas, paired worn spires and a narrow gate on the approach.
# The narrowest spires are offset from the main formations, never stamped
# repeatedly on a single Cartesian grid.
const MONUMENTS:=[
	Vector4(-3450,4720,1120,1040),Vector4(-1850,4220,217,912),
	Vector4(3130,5590,915,1013),Vector4(3940,5030,768,1010),
	Vector4(2190,4670,197,821),Vector4(1330,1760,431,971),
	Vector4(-620,1910,306,1004),Vector4(-2970,1070,638,731),
	Vector4(5020,520,1340,1020),Vector4(-5560,-1410,884,908),
	Vector4(-2320,-3090,1100,1010),Vector4(-230,-2870,246,877),
	Vector4(2800,-4540,916,1030),Vector4(3720,-2640,447,932),
	Vector4(-4130,-6340,750,991),Vector4(170,-6730,812,872),
	Vector4(-6240,6380,691,936),Vector4(5240,9900,1760,990),
	Vector4(-4310,11070,1310,953),Vector4(-9260,2420,1900,1720),
	Vector4(11560,1200,2200,1660),Vector4(8530,-7050,1270,1480)
]

class Crag:
	var center:Vector2
	var span:Vector2
	var angle:float
	var count:int
	var first:int
	var limit:float
	var bounds:float
	var widths:Array

var phase:=0.
var rocks:Array[Crag]=[]
var _alt:=PackedFloat32Array()
var _v:=PackedVector3Array()
var _uv:=PackedVector2Array()
var _idx:=PackedInt32Array()
var _lookup:={}
var _rng:=RandomNumberGenerator.new()
var _erosion:=FastNoiseLite.new()

func setup(w):
	_rng.seed=69831
	_erosion.seed=1469
	_erosion.frequency=.00372
	_erosion.fractal_octaves=4
	_sand()
	for m in MONUMENTS:_monument(Vector2(m.x,m.y),m.z,m.w)
	for j in 86:
		var a:=TAU*j/86.+_rng.randf_range(-.04,.04)
		var radius:=_rng.randf_range(8900.,22000.)
		var p:=Vector2.from_angle(a)*radius
		if absf(p.x)<4900. and p.y>1900.:continue
		var size:=_rng.randf_range(550.,1660.)
		var peak:=_rng.randf_range(1030.,1740.) if absf(p.x)>8900. else _rng.randf_range(710.,1030.)
		_monument(p,size,peak)
	# Blocks calved from the larger towers interrupt the otherwise smooth
	# contact between each talus slope and the sand. These are solid too.
	var main_count:=rocks.size()
	for i in main_count:
		var source:=rocks[i]
		if source.span.x<283. or source.center.length_squared()>12100.*12100.:continue
		var start:=_rng.randf()*TAU
		for j in 6:
			var v:=(Vector2.from_angle(start+_rng.randf_range(-1.16,1.16))*source.span).rotated(source.angle)
			var p:=source.center+v*_rng.randf_range(1.05,1.66)
			var r:=minf(175.,source.span.x*.238)*_rng.randf_range(.39,1.)
			var h:=_base(p.x,p.y)+r*_rng.randf_range(.74,1.51)
			_raise(p,Vector2(r,r*.73),h,start+j*1.33,8)
	var chart:=_bake_shade()
	var ink:ShaderMaterial=w._land
	ink.shader=MESA
	ink.set_shader_parameter("chart",chart)
	ink.set_shader_parameter("cell",CELL)
	ink.set_shader_parameter("sun",SUN.normalized())
	ink.set_shader_parameter("grit",preload("res://scenery/fall_grain.res"))
	ink.set_shader_parameter("basalt",preload("res://scenery/ridge_stone.res"))
	var tile:=_patch()
	for z in range(0,N,BLOCK):
		for x in range(0,N,BLOCK):
			var ground:MeshInstance3D=w._surface(tile,ink)
			ground.position=Vector3(x*CELL-EDGE,0,z*CELL-EDGE)
			ground.custom_aabb=AABB(Vector3.ZERO,Vector3(BLOCK*CELL,2000.,BLOCK*CELL))
	var mesh:=_mesh(_v,_idx,_uv)
	w._surface(mesh,ink).name="Monuments"
	_idx.clear()
	_uv.clear()

func _mesh(vertices:PackedVector3Array,indices:PackedInt32Array,uv:PackedVector2Array)->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices
	a[Mesh.ARRAY_INDEX]=indices
	a[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func _patch()->ArrayMesh:
	var points:=PackedVector3Array()
	var faces:=PackedInt32Array()
	var uv:=PackedVector2Array()
	for iz in BLOCK+1:
		for ix in BLOCK+1:
			var i:=points.size()
			points.append(Vector3(ix*CELL,0.,iz*CELL))
			uv.append(Vector2.ZERO)
			if not ix or not iz:continue
			faces.append(i-BLOCK-2)
			faces.append(i-BLOCK-1)
			faces.append(i-1)
			faces.append(i)
			faces.append(i-1)
			faces.append(i-BLOCK-1)
	return _mesh(points,faces,uv)

# The wind cuts over a meandering dry wash. Dune crests ride on the
# different sediment layers to avoid a single uniform field of ripples.
func _sand():
	var field:=FastNoiseLite.new()
	field.seed=55172
	field.frequency=.000262
	field.fractal_octaves=4
	var folds:=FastNoiseLite.new()
	folds.seed=3721
	folds.frequency=.00059
	folds.fractal_type=FastNoiseLite.FRACTAL_RIDGED
	folds.fractal_octaves=3
	_alt.resize(W*W)
	for iz in W:
		var z:=iz*CELL-EDGE
		var river:=1270.*sin(z*.00043)+520.*cos(z*.00096)
		for ix in W:
			var x:=ix*CELL-EDGE
			var roll:=field.get_noise_2d(x,z)
			var shelf:=field.get_noise_2d(x*.36-1812.,z*.49)
			var dune:=folds.get_noise_2d(x*.48+z*.29,z*1.49)
			var gully:=absf(x-river+170.*roll)
			var bank:=smoothstep(225.,480.,gully)+.45*smoothstep(571.,901.,gully)
			var h:=137.+roll*96.+shelf*119.+dune*41.+bank*60.
			h+=84.*smoothstep(.21,.35,roll)+64.*smoothstep(.27,.48,shelf)
			h+=smoothstep(7400.,14700.,absf(x))*(134.+232.*shelf)
			var rim:=smoothstep(EDGE-3000.,EDGE,maxf(absf(z),absf(x)))
			_alt[iz*W+ix]=lerpf(clampf(h,73.,612.),110.,rim)

func _monument(p:Vector2,r:float,h:float):
	var angle:=_rng.randf()*TAU
	var long:=_rng.randf_range(.411,.935)
	_raise(p,Vector2(r,r*long),h,angle,32 if r>580. else 17)
	if r<390.:return
	for j in _rng.randi_range(1,3):
		var side:=angle+(PI if j%2 else 0.)+_rng.randf_range(-.89,.89)
		var at:=p+Vector2.from_angle(side)*r*_rng.randf_range(.85,1.5)
		var size:=r*_rng.randf_range(.136,.419)
		_raise(at,Vector2(size,size*_rng.randf_range(.52,.89)),h*_rng.randf_range(.64,1.03),side,15)

func _raise(p:Vector2,r:Vector2,top:float,a:float,n:int):
	if absf(p.x)<1200.+r.x*1.92 and p.y>5000.-r.x*1.92 and p.y<12000.+r.x*1.92:return
	if absf(p.x)-r.x*.81<7050.:top=minf(1044.,top)
	if maxf(absf(p.x),absf(p.y))+r.x*1.91>EDGE-370.:return
	var low:=_base(p.x,p.y)
	if top<low+minf(132.,r.x*.7):return
	var crag:=Crag.new()
	crag.center=p
	crag.span=r
	crag.angle=a
	crag.first=_v.size()
	crag.count=n
	var pick:=int(absf(a*57.3+p.y*.419))%PROFILES.size()
	if r.x>710. and pick==4:pick=3
	crag.widths=PROFILES[pick]
	crag.bounds=r.x*1.95
	crag.limit=top+46.
	var shape:=PackedFloat32Array()
	var squared:=.61 if pick in [0,3,4] else .18
	for i in n:
		var theta:=TAU*i/n
		var dir:=Vector2.from_angle(theta)*r
		var erode:=_erosion.get_noise_2d(p.x+dir.x,p.y+dir.y)
		var block:=1.-maxf(absf(cos(theta)),absf(sin(theta)))
		var cleft:=.81 if _rng.randf()<.17 else 1.
		shape.append(clampf((.947+block*squared+.31*erode+_rng.randf_range(-.066,.072))*cleft,.666,1.167))
	var tilt:=_rng.randf_range(-.025,.025)
	var tint:=_rng.randf_range(.24,.94)
	for j in LEVELS.size():
		for i in n:
			var alpha:=TAU*i/n
			var dir:Vector2=(Vector2.from_angle(alpha)*r).rotated(a)
			var q:Vector2=p+dir*shape[i]*crag.widths[j]
			var frost:=_erosion.get_noise_2d(q.x,q.y)
			var y:=lerpf(low,top,LEVELS[j])+frost*41.+(q.x-p.x)*tilt
			if absf(q.x)<7000.:y=minf(1094.,y)
			if not j:y=minf(_base(q.x,q.y)-38.,low-96.)
			y=minf(y,crag.limit)
			_v.append(Vector3(q.x,y,q.y))
			_uv.append(Vector2(1.,tint))
			if not j:continue
			var v:=crag.first+(j-1)*n+i
			var b:=v+1 if i<n-1 else v+1-n
			_idx.append(v)
			_idx.append(b)
			_idx.append(v+n)
			_idx.append(b)
			_idx.append(b+n)
			_idx.append(v+n)
	var cap:=_v.size()
	_v.append(Vector3(p.x,top,p.y))
	_uv.append(Vector2(1.,tint))
	for i in n:
		_idx.append(cap-n+i)
		_idx.append(cap-n+(i+1)%n)
		_idx.append(cap)
	rocks.append(crag)
	for z in range(floori((p.y-crag.bounds)/BUCKET),floori((p.y+crag.bounds)/BUCKET)+1):
		for x in range(floori((p.x-crag.bounds)/BUCKET),floori((p.x+crag.bounds)/BUCKET)+1):
			var key:=Vector2i(x,z)
			if not _lookup.has(key):_lookup[key]=[]
			_lookup[key].append(crag)

func _base(x:float,z:float)->float:
	var u:=(x+EDGE)/CELL
	var v:=(z+EDGE)/CELL
	if u<0. or v<0. or u>=N or v>=N:return 110.
	var i:=int(u)+W*int(v)
	u-=int(u)
	v-=int(v)
	if u+v<=1.:return _alt[i]*(1.-u-v)+u*_alt[i+1]+v*_alt[i+W]
	return _alt[i+W+1]*(u+v-1.)+(1.-u)*_alt[i+W]+(1.-v)*_alt[i+1]

# A rock has homothetic rings. Coordinates in an angular sector give the
# exact pair of triangles under the sample, with no mesh raycast or scan.
func _column(c:Crag,q:Vector2)->float:
	var local:=q.rotated(-c.angle)/c.span
	if local.length_squared()>3.77:return -INF
	var theta:=local.angle()
	if theta<0.:theta+=TAU
	var i:=mini(c.count-1,int(theta*c.count/TAU))
	var left:=c.first+i
	var right:=c.first+(i+1)%c.count
	var a:=Vector2(_v[left].x,_v[left].z)-c.center
	var b:=Vector2(_v[right].x,_v[right].z)-c.center
	var scale:float=c.widths[0]/a.cross(b)
	var u:=q.cross(b)*scale
	var v:=a.cross(q)*scale
	var radius:=u+v
	if radius>c.widths[0]:return -INF
	var k:=1
	while k<c.widths.size() and radius<c.widths[k]:k+=1
	left+=(k-1)*c.count
	right+=(k-1)*c.count
	var outer:float=c.widths[k-1]
	if k==c.widths.size():
		var cap:=c.first+c.widths.size()*c.count
		return _face(c.center+q,left,right,cap)
	var inner:float=c.widths[k]
	var t:=(outer-radius)/(outer-inner)
	if v<=outer*(1.-t):
		return _face(c.center+q,left,right,left+c.count)
	return _face(c.center+q,right,right+c.count,left+c.count)

# Interpolate the final packed vertices, including their actual precision
# at 16 km. Reconstructing a narrow ledge from its ideal ring ratio alone
# leaves a small height discrepancy at near-vertical faces.
func _face(p:Vector2,i:int,j:int,k:int)->float:
	var a:=_v[i]
	var b:=_v[j]-a
	var c:=_v[k]-a
	var dx:=p.x-a.x
	var dz:=p.y-a.z
	var det:=b.x*c.z-c.x*b.z
	return a.y+(b.y*(dx*c.z-dz*c.x)+c.y*(b.x*dz-b.z*dx))/det

func height_at(x:float,z:float)->float:
	var y:=_base(x,z)
	var key:=Vector2i(floori(x/BUCKET),floori(z/BUCKET))
	if _lookup.has(key):
		var p:=Vector2(x,z)
		for c:Crag in _lookup[key]:
			if c.limit<=y:continue
			var q:=p-c.center
			if q.length_squared()<=c.bounds*c.bounds:y=maxf(y,_column(c,q))
	return y

func _bake_shade()->ImageTexture:
	# Rasterise the exact rock profiles onto the relief. A tilted sweep
	# propagates the upper envelope of the sunlight toward the camera.
	# The fixed solar azimuth gives one cell of drift every four rows.
	var horizon:=_alt.duplicate()
	for c in rocks:
		var start:=(c.center-Vector2.ONE*c.bounds+Vector2.ONE*EDGE)/CELL
		var end:=(c.center+Vector2.ONE*c.bounds+Vector2.ONE*EDGE)/CELL
		for j in range(maxi(0,ceili(start.y)),mini(W,ceili(end.y))):
			for i in range(maxi(0,ceili(start.x)),mini(W,ceili(end.x))):
				var p:=Vector2(i*CELL-EDGE,j*CELL-EDGE)
				var t:=_column(c,p-c.center)
				var k:=i+j*W
				horizon[k]=maxf(horizon[k],t)
	# Sweep in sun-aligned coordinates. The projection is sheared, so
	# a 5 km shadow cannot acquire a one-cell staircase along its edges.
	var raw:=PackedFloat32Array()
	raw.resize(W*W*2)
	var previous:=PackedFloat32Array()
	previous.resize(W)
	for j in W:
		var offset:float=(j-N*.5)*.25
		for i in W:
			var k:=j*W+i
			var x:float=(i-N*.5)*1.25+N*.5-offset
			var col:=clampi(floori(x),0,N-1)
			var at:=j*W+col
			var here:=lerpf(horizon[at],horizon[at+1],clampf(x-col,0.,1.))
			var high:=previous[i]-CELL*SUN.y
			previous[i]=maxf(here,high)
			raw[k*2]=_alt[k]
			raw[k*2+1]=high
	var map:=Image.create_from_data(W,W,false,Image.FORMAT_RGF,raw.to_byte_array())
	return ImageTexture.create_from_image(map)

func illuminate(w):
	var t:=smoothstep(.0,1.,phase)
	var dim:=t*t
	var env:Environment=w._environment
	w._sun.light_color=Color("ffcb96").lerp(Color("ff8b62"),dim)
	w._sun.light_energy=1.46-1.12*dim
	env.ambient_light_energy=.89-.19*dim
	env.ambient_light_color=Color("f5c5ac").lerp(Color("899adb"),t)
	env.ambient_light_sky_contribution=.56
	env.fog_density=.000058
	env.fog_light_color=Color("e08b5a").lerp(Color("904559"),t)
	env.fog_sun_scatter=.026-.023*dim
