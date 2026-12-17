extends Node3D
## A mirrored crystal comb for the moving Tomcat wing pivots; an eclipse
## armillary with geared ray vanes for HELIOS. Mesh units are metres.
const Aircraft=preload("res://aircraft.gd")
var sun:=false
var pieces:Array[Node3D]=[]
var lacquer:=StandardMaterial3D.new()
var light:=StandardMaterial3D.new()
var shell:=StandardMaterial3D.new()
var stone:=StandardMaterial3D.new()
var shade:=StandardMaterial3D.new()
var spindle:Node3D
var ring:Node3D
var tail:Node3D
var halo:Node3D
var sampled:=-1.

func _surface(mat:StandardMaterial3D,tint:Color,power:float):
	mat.albedo_color=tint
	mat.metallic=.67
	mat.roughness=.26
	mat.emission_enabled=power>0.
	mat.emission=tint
	mat.emission_energy_multiplier=power

func _mesh(p:Node3D,mesh:Mesh,skin:StandardMaterial3D,at:Vector3)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=skin
	n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end=2440.
	p.add_child(n)
	return n

func _loop(p:Node3D,r:float,width:float,skin:StandardMaterial3D)->Node3D:
	var hoop:=TorusMesh.new()
	hoop.inner_radius=r-width
	hoop.outer_radius=r+width
	hoop.rings=40
	hoop.ring_segments=6
	return _mesh(p,hoop,skin,Vector3.ZERO)

func _orb(p:Node3D,r:float,skin:StandardMaterial3D)->Node3D:
	var gem:=SphereMesh.new()
	gem.radius=r
	gem.height=2.*r
	gem.radial_segments=16
	gem.rings=8
	return _mesh(p,gem,skin,Vector3.ZERO)

# A tapered bicolour sail with a metal keel and an emissive spine.
func _facet(tip:Vector3,width:float,high:float)->Mesh:
	var travel:=tip.normalized()
	var mid:=tip*.32
	var cross:=travel.cross(Vector3.UP).normalized()*width
	var points:=[mid-cross,mid+Vector3.UP*high,mid+cross,mid-Vector3.UP*high*.54]
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 4:
		var a:Vector3=points[j]
		var b:Vector3=points[(j+1)%4]
		for p in [Vector3.ZERO,a,b,b,a,tip]:s.add_vertex(p)
	s.generate_normals()
	return s.commit()

func build(solar:bool):
	sun=solar
	name="Armillary" if sun else "Quill"
	_surface(shell,Color("d7a042") if sun else Color("e8fdff"),.27)
	_surface(light,Color("ffe286") if sun else Color("74fffa"),1.68)
	_surface(lacquer,Color("d93125") if sun else Color("0bd2ca"),.47)
	_surface(stone,Color("101527") if sun else Color("163d6a"),.035)
	_surface(shade,Color("ff5533") if sun else Color("7fcdff"),1.19)
	if sun:
		spindle=Node3D.new()
		add_child(spindle)
		spindle.position=Vector3(0.,1.91,1.48)
		_orb(spindle,.66,stone)
		_loop(spindle,.69,.05,shade).rotation.x=1.56
		ring=_loop(spindle,1.22,.069,shell)
		_loop(ring,1.36,.029,light)
		tail=_loop(spindle,1.05,.042,shade)
		halo=_loop(spindle,1.51,.058,stone)
		_loop(halo,1.54,.026,light)
		var blade:=_facet(Vector3(0.,.0,-1.26),.226,.11)
		var tip:=_facet(Vector3(0.,.0,-.64),.093,.053)
		for i in 12:
			var step:=TAU*i/12.
			var point:=Vector3.FORWARD.rotated(Vector3.UP,step)
			var piece:=_mesh(halo,blade,lacquer if i%2 else shell,point*1.34)
			piece.rotation.y=step
			_mesh(piece,tip,light,Vector3(0.,.081,-.21))
			pieces.append(piece)
		for i in [-1.,1.]:
			var at:=Vector3(i*4.46,-.12,3.06)
			var fillet:=_mesh(self,_facet(Vector3(i*1.88,.12,3.28),.203,.19),shell,at)
			_mesh(fillet,_facet(Vector3(i*1.91,.12,3.42),.094,.07),shade,Vector3.UP*.141)
	else:
		for i in [-1.,1.]:
			var pivot:=Node3D.new()
			add_child(pivot)
			pieces.append(pivot)
			_orb(pivot,.39,stone)
			_loop(pivot,.43,.057,light)
			for j in 5:
				var travel:=Vector3(i*(3.94-j*.78),.25+.19*j,1.66+.57*j)
				var wing:=_mesh(pivot,_facet(travel,.57,.2),shell if j%2 else lacquer,Vector3(0.,.0,.14*j))
				_mesh(wing,_facet(travel*.97,.117,.073),light,Vector3.UP*.138)
			var drift:=Vector3(i*.02,.93,4.41)
			var keel:=_mesh(pivot,_facet(drift,.29,.25),stone,Vector3.BACK*.39)
			_mesh(keel,_facet(drift,.11,.09),shade,Vector3.UP*.156)

# The presentation camera can advance the airframe outside the duel clock.
# Follow the same wing hinges without depending on process delta or pause.
func _process(_dt:float):
	var body=get_parent()
	if body and body.time!=sampled:pose(body,body.time,.0,false)

func pose(body,t:float,spell:float,exposed:bool):
	sampled=body.time
	var amplitude:=smoothstep(.0,1.8,spell)
	light.emission_energy_multiplier=.42 if exposed else 1.54+.25*sin(7.*t)+1.8*amplitude
	if sun:
		spindle.position.y=1.91+.15*sin(2.36*t)+.84*amplitude
		ring.rotation=Vector3(t*1.92,0.,.68)
		tail.rotation=Vector3(.74,.0,-1.73*t)
		halo.rotation=Vector3(.21+.42*amplitude,t*.64+spell*.38,.13*sin(t*1.27))
		for i in pieces.size():
			var ratio:=.45 if exposed else .84+.12*sin(t*3.1+PI*i)+.85*amplitude
			pieces[i].scale=Vector3(1.,1.,ratio*(.57 if i%2 else 1.))
	else:
		for i in 2:
			var sign_:=2*i-1
			var joint:=pieces[i]
			joint.position=Aircraft.wingtip(body,sign_)
			joint.rotation.z=sign_*(.17+sin(3.4*t)*.12+.53*amplitude)
			for j in 5:
				var leaf:=joint.get_child(2+j)
				leaf.rotation.x=sin(t*4.8+j*.86)*.088
				leaf.rotation.y=sign_*(.47 if exposed else (.08-.062*j)*amplitude)
