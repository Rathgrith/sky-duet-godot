extends Node3D
## Port of the web valley patrol's near field, curved stern ribbon, smoke
## and five-second loss sequence. The rigid waterline and route outlive
## the contact. Drift, banking and sinking never move its patrol centre.
const Layout=preload("res://ground/layout.gd")
const Wake=preload("res://ground/river/wake.gdshader")
const Spray=preload("res://ground/river/spray.gdshader")
const SIZE:={23:Vector3(11.,58.,15.),35:Vector3(17.,102.,26.),48:Vector3(24.,145.,37.)}

class Boat:
	var u
	var hull:MeshInstance3D
	var paint:ShaderMaterial
	var id:int
	var size:Vector3
	var origin:Vector3
	var heading:float
	var lost:=-1.
	var hp:float
	var hit:=-1.
	func _init(unit,pennant:int):
		u=unit
		hull=u.body
		paint=hull.material_override
		id=pennant
		hp=u.hp
		size=SIZE[int(u.radius)]
		paint.set_shader_parameter("number_id",float(id))
		track()
	func track():
		origin=u.pos
		origin.y=u.sail[0].y
		heading=atan2(-u.vel.x,-u.vel.z)
	func wreck(t:float,parent:Node3D):
		if lost>=0.:return
		lost=t
		track()
		# The encounter removes the contact immediately. Preserve only a
		# mesh and its private material until the last ring disappears.
		var remnant:=MeshInstance3D.new()
		remnant.mesh=hull.mesh
		remnant.material_override=paint
		remnant.transform=hull.transform
		remnant.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(remnant)
		hull=remnant

var vessels:Dictionary={}
var water:=ShaderMaterial.new()
var vapor:=ShaderMaterial.new()
var foam:MultiMesh
var billows:MultiMesh
var count:=0
var puff_count:=0
static var noise:ImageTexture
static var ribbon:ArrayMesh

static func _grain()->ImageTexture:
	if noise:return noise
	var rng:=Layout.new()
	rng.state=5168
	var bytes:=PackedByteArray()
	bytes.resize(128*128*4)
	for i in bytes.size():bytes[i]=int(256.*rng.roll())
	var img:=Image.create_from_data(128,128,false,Image.FORMAT_RGBA8,bytes)
	img.generate_mipmaps()
	noise=ImageTexture.create_from_image(img)
	return noise

static func _footprint()->ArrayMesh:
	if ribbon:return ribbon
	var positions:=PackedVector3Array([Vector3(-64,0,-71),Vector3(64,0,-71),Vector3(-64,0,112),Vector3(64,0,112)])
	var indices:=PackedInt32Array([0,2,1,1,2,3])
	for i in 33:
		var j:=4+i*2
		positions.append(Vector3(-1,1,i/32.))
		positions.append(Vector3(1,1,i/32.))
		if i<32:indices.append_array(PackedInt32Array([j,j+2,j+1,j+1,j+2,j+3]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=positions
	data[Mesh.ARRAY_INDEX]=indices
	ribbon=ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return ribbon

func _batch(geometry:Mesh,paint:ShaderMaterial,capacity:int)->MultiMesh:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=geometry
	batch.instance_count=capacity
	batch.visible_instance_count=0
	# The wake expands in vertex space, up to one full patrol diameter.
	var bounds:=AABB()
	for boat:Boat in vessels.values():
		var box:=AABB(boat.origin-Vector3(520.,20.,520.),Vector3(1040.,254.,1040.))
		bounds=bounds.merge(box) if bounds.has_volume() else box
	batch.custom_aabb=bounds
	var view:=MultiMeshInstance3D.new()
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.multimesh=batch
	view.material_override=paint
	add_child(view)
	return batch

func setup(g):
	for i in g.patrol.size():
		var u=g.patrol[i]
		if u.sail:vessels[u]=Boat.new(u,i+1)
	if not vessels:return
	water.shader=Wake
	water.render_priority=-7
	vapor.shader=Spray
	vapor.render_priority=5
	vapor.set_shader_parameter("water",g.sky.water_level)
	for paint in [water,vapor]:
		paint.set_shader_parameter("salt",_grain())
		paint.set_shader_parameter("night",float(g.host.night))
	foam=_batch(_footprint(),water,vessels.size())
	var sprite:=QuadMesh.new()
	sprite.size=Vector2(2.,2.)
	billows=_batch(sprite,vapor,vessels.size()*22)
	advance(g)

func loss(u,t:float):
	if vessels.has(u):vessels[u].wreck(t,self)

func _puff(p:Vector3,w:float,h:float,life:float,phase:float,mode:float,a:float):
	if a<.001:return
	billows.set_instance_transform(puff_count,Transform3D(Basis.from_scale(Vector3(w,h,1.)),p))
	billows.set_instance_custom_data(puff_count,Color(life,phase,mode,a))
	puff_count+=1

func _eruption(s:Boat,age:float,k:float,phase:float,heat:float,quiet:bool):
	var opacity:=1.-smoothstep(2.3,5.,age)
	var n:=4 if quiet else 11
	for i in n:
		var u:=fposmod(age*.47+float(i)/n,1.)
		if u>age*.47+.04:continue
		var a:=phase+i*3.62
		var p:=s.origin+k*Vector3(sin(a)*6.-37.*u*u,17.+u*67.,cos(a)*16.+6.*u)
		var span:=k*(12.4+19.7*u)
		_puff(p,span,span,u,a,1.,.91*opacity*(1.-u*u))
	for i in 4:
		var f:=.0 if quiet else age*5.3
		var p:=s.origin+k*Vector3(4.*sin(phase+i),9.+3.*cos(f+i),i*11.-15.)
		_puff(p,k*(9.+2.*sin(i+f)),k*(13.+4.*sin(i+f)),.0,phase+i,2.,heat)
	if not quiet and age<1.55:
		for i in 7:
			var a:=phase+2.39*i
			var r:=(5.+21.*age)*k
			var h:=k*age*(47.+15.*cos(a)-27.*age)
			if h<0.:continue
			var p:=s.origin+Vector3(r*cos(a),h,r*sin(a))
			_puff(p,k*7.,k*15.,.0,a,3.,1.-smoothstep(.28,1.55,age))

func _sample(s:Boat,t:float,age:float,quiet:bool):
	var u=s.u
	var slot:=349+s.id
	var osc:=.0 if quiet else sin(t*1.7+slot*.66)
	var k:=s.size.y*.01
	var drop:=smoothstep(.06,5.,age)
	var side:=1. if slot%2 else -1.
	var pose:=Basis.from_euler(Vector3(.006*osc+.59*drop,s.heading,side*(.009*osc+1.11*drop)))
	var center:=s.origin+Vector3.UP*k*(.18*osc-50.*drop*drop)
	s.hull.transform=Transform3D(pose,center if s.lost>=.0 else s.origin)
	s.paint.set_shader_parameter("heave",.0 if s.lost>=.0 else k*.18*osc)
	var power:=float(s.lost<.0 and not u.offline)
	var flash:=power*clampf(u.flash,.0,1.)
	var phase:=slot*1.4
	var speed:=clampf(u.vel.length()/19.,.0,1.) if s.lost<.0 else .0
	var heat:=1.-smoothstep(.03,3.61,age) if s.lost>=.0 else .0
	if s.hp>u.hp:s.hit=t
	s.hp=u.hp
	var hit:=clampf(1.-(t-s.hit)*5.5,.0,1.) if s.lost<.0 else .0
	s.paint.set_shader_parameter("charge",Vector4(power*(.89+.11*cos(phase+t*4.61)+flash),hit,.23 if s.lost>=.0 else 1.,.57*heat))
	s.paint.set_shader_parameter("cloth_time",.0 if quiet else t)
	# Preserve the flat waterline even when the hull banks. A point
	# along the wake is an earlier sample of this same elliptical path.
	foam.set_instance_transform(count,wake_pose(s))
	foam.set_instance_custom_data(count,Color(speed,age,phase,.8*power+flash*1.45+3.7*heat))
	count+=1
	if power>0.:
		var size:=k*(8.4+6.44*flash)
		_puff(center+pose*(k*Vector3(0,24,-2)),size,size,.0,phase,.0,.68+.2*sin(t*3.+phase))
		if flash>.01:_puff(center+pose*(k*Vector3(0,11,-23)),18.*k,11.*k,.0,phase,.0,flash)
	if s.lost>=.0:_eruption(s,age,k,phase,heat,quiet)

func wake_pose(s:Boat)->Transform3D:
	var k:=s.size.y*.01
	var a:Array=s.u.sail
	var params:=Basis(Vector3(a[2],a[3],fposmod(a[1],TAU)),Vector3(a[6],a[4],a[5]),Vector3(k,cos(s.heading),-sin(s.heading)))
	return Transform3D(params,s.origin+Vector3.UP*.19)

func advance(g):
	if not foam:return
	count=0
	puff_count=0
	var t:float=g.duo.simulation_time
	var quiet:bool=not g.host.hud_shake
	for mat in [water,vapor]:mat.set_shader_parameter("clock",.0 if quiet else t)
	for s:Boat in vessels.values():
		if s.lost<0.:
			if not s.u.alive:continue
			s.track()
		var age:=.0 if s.lost<0. else maxf(.0,g.ridge.age-s.lost)
		if age>=5.:
			if s.hull:
				s.hull.queue_free()
				s.hull=null
			continue
		_sample(s,t,age,quiet)
	foam.visible_instance_count=count
	billows.visible_instance_count=puff_count
