extends RefCounted
## Unique silhouettes packed into one mesh per object. The draw cost does
## not grow with the number of windows, feathers or individual light bars.
const Kit=preload("res://magic/ordnance/forge.gd")
const Enamel=preload("res://magic/ordnance/enamel.gdshader")
const Prism=preload("res://ferry/pack.gdshader")
const Warm=Color("ff922b")
const Lilac=Color("dc8dff")
const U=Vector3.UP
const FLAT=Vector3(PI*.5,.0,.0)
static var cache:Dictionary={}
static var spatial:Dictionary={}
const CELL:=96.


static func _model(node:Node3D,name_:String,p:Vector3,k=null)->MeshInstance3D:
	if k:cache[name_]=k.bake()
	var b:=MeshInstance3D.new()
	b.name=name_
	b.mesh=cache[name_]
	b.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint:=ShaderMaterial.new()
	tint.shader=Enamel
	tint.set_shader_parameter("charge",1.33)
	b.material_override=tint
	node.add_child(b)
	b.position=p
	return b

static func sled(node:Node3D)->MeshInstance3D:
	if cache.has("Lifeboat"):return _model(node,"Lifeboat",Vector3.ZERO)
	var k:=Kit.new()
	k.setup(Warm)
	k.egg(Vector3.ZERO,Vector3(4.7,2.7,8.),"paint")
	k.egg(U*.45,Vector3(4.54,2.66,7.9),"hull")
	k.egg(U*1.8,Vector3(3.58,2.95,5.23),"glass")
	k.egg(U*3.8,Vector3(2.41,1.22,3.32),"paint")
	k.box(U*5.,Vector3(.72,.44,3.),"light")
	k.box(U*5.,Vector3(2.4,.44,.68),"light")
	for s in [-1,1]:
		k.rod(Vector3(4.18*s,-.33,-5.5),Vector3(4.18*s,-.33,5.5),1.05,"warning")
		k.rod(Vector3(4.23*s,.58,-4.9),Vector3(4.23*s,.58,4.9),.31,"glow")
		for j in [-3.,.0,3.]:
			k.rod(Vector3(4.*s,.1,j),Vector3(s,4.6,j*.76),.24,"gold")
	return _model(node,"Lifeboat",Vector3.ZERO,k)

static func station(node:Node3D,p:Vector3)->MeshInstance3D:
	var k
	if not cache.has("Lifeline"):
		k=Kit.new()
		k.setup(Warm)
		# Downed transport's wing, fire buckets and emergency shelter.
		k.rod(-U*98.,-U*5.,18.,"dark",37.,12)
		k.rod(-U*6.,U*.1,52.,"dark",41.,12)
		k.rod(-U*.1,U*.48,39.,"metal",39.,12)
		k.ring(U*.67,34.,.67,"light",FLAT)
		for side in [-1.,1.]:
			k.rod(Vector3(17.*side,1.,-1.),Vector3(17.*side,1.,12.),6.,"paint",6.,8)
			for j in [-1.,4.,11.]:
				k.ring(Vector3(17.*side,1.,j),6.,.32,"dark")
			k.box(Vector3(side*25.,1.,-14.),Vector3(4.,3.,9.),"warning")
		k.plate([Vector3(-20.,1.,19.),Vector3(11.,5.,28.),Vector3(19.,6.,37.),Vector3(-34.,.1,33.)],1.7,"hull")
		for i in 8:
			var a:=Vector3.FORWARD.rotated(U,i*TAU/8.)
			var q:=a*40.
			k.rod(q,q+U*9.,.45,"metal")
			k.rod(q+U*8.,q+U*11.,1.04,"glow")
		k.rod(U*1.,U*42.,.87,"metal",.42)
		k.rod(U*36.,U*47.,1.58,"glow")
		# A three-sided amber distress flare visible from the far shore.
		for i in 3:
			var q:=Vector3.BACK.rotated(U,i*TAU/3.)
			k.rod(U*46.+q,U*376.+q*9.,1.63,"glow",.49)
		for i in 3:
			var y:=384.+29.*i
			for s in [-1.,1.]:
				k.rod(U*y,Vector3(s*30.,y+20.,.0),2.9,"glow")
				k.rod(U*y,Vector3(.0,y+20.,s*30.),2.9,"glow")
		k.ring(U*383.,57.,2.,"glow",FLAT)
	var b:=_model(node,"Lifeline",p,k)
	sled(b).position=Vector3(0.,2.,-16.)
	return b

static func core(node:Node3D):
	var k
	if not cache.has("Anchor"):
		k=Kit.new()
		k.setup(Color("ff4c88"))
		for i in 8:
			var a:=TAU*i*.125
			var v:=Vector3.RIGHT.rotated(U,a)
			k.rod(v*53.,U*78.,8.2,"gold",2.,6)
			k.rod(v*53.,-U*78.,8.2,"dark",2.,6)
			k.rod(v*41.,U*69.,10.,"glow",.6,6)
			k.rod(v*41.,-U*69.,10.,"glow",.6,6)
			k.rod(v*66.,v*106.,5.,"light",.15,5)
		k.ring(Vector3.ZERO,66.,4.3,"glow",FLAT)
		k.ring(Vector3.ZERO,81.,1.44,"glow",Vector3(.68,.0,.0))
		k.egg(Vector3.ZERO,Vector3(37.,60.,37.),"light")
	_model(node,"Anchor",Vector3.ZERO,k)

static func glacier(node:Node3D,p:Vector3,id:int)->MeshInstance3D:
	var k
	var key:="Glacier%d"%id
	if not cache.has(key):
		k=Kit.new()
		k.setup(Lilac)
		var rng:=RandomNumberGenerator.new()
		rng.seed=1729+id
		k.box(Vector3(.0,-43.,.0),Vector3(1640.,124.,311.),"dark")
		for i in 65:
			var x:=rng.randf_range(-842.,842.)
			var z:=rng.randf_range(-132.,132.)
			var r:=rng.randf_range(31.,116.)
			var height:=rng.randf_range(73.,minf(320.,159.+.34*absf(x)))
			var start:=Vector3(x,-37.,z)
			var end:=Vector3(x+rng.randf_range(-73.,73.),height,z+z*.47)
			var b:=start.lerp(end,.68)
			k.rod(start,b,r,"glass",r*.61,6)
			k.rod(b,end,r*.61,"hull",.5,6)
		for i in 7:
			var v:=Vector3.BACK.rotated(U,TAU*i/7.)
			k.rod(v*164.,U*318.+v*45.,42.,"metal",1.,5)
		k.rod(-U*40.,U*345.,111.,"hull",18.,8)
		k.rod(U*225.,U*412.,8.,"glow",3.)
		k.ring(U*405.,57.,2.2,"glow",Vector3(.52,.21,.0))
	var b:=_model(node,key,Vector3(p.x,0.,p.z),k)
	var shader:=ShaderMaterial.new()
	shader.shader=Prism
	b.material_override=shader
	return b

# Cache broad-phase cells once per baked wall section. Low passes and
# repeated visibility rays then use only the faces crossing this column.
static func _partition(id:int):
	var faces:PackedVector3Array=cache["Glacier%d"%id].get_faces()
	var cells:Dictionary={}
	for j in range(0,faces.size(),3):
		var low:=faces[j].min(faces[j+1]).min(faces[j+2])
		var high:=faces[j].max(faces[j+1]).max(faces[j+2])
		if high.y<.0:continue
		for x in range(floori(low.x/CELL),floori(high.x/CELL)+1):
			for z in range(floori(low.z/CELL),floori(high.z/CELL)+1):
				var key:=Vector2i(x,z)
				if not cells.has(key):cells[key]=[]
				cells[key].append(j)
	spatial[id]={"faces":faces,"cells":cells}

static func surface(id:int,x:float,z:float)->float:
	if not spatial.has(id):_partition(id)
	var layer:Dictionary=spatial[id]
	var indices=layer.cells.get(Vector2i(floori(x/CELL),floori(z/CELL)))
	if not indices:return -INF
	var h:float=-INF
	var point:=Vector3(x,850.,z)
	var low:=Vector3(x,.0,z)
	var faces:PackedVector3Array=layer.faces
	for j in indices:
		var hit=Geometry3D.segment_intersects_triangle(point,low,faces[j],faces[j+1],faces[j+2])
		if hit!=null:h=maxf(h,hit.y)
	return h

static func aerostat(node:Node3D,p:Vector3)->MeshInstance3D:
	var k
	if not cache.has("Aerostat"):
		k=Kit.new()
		k.setup(Warm)
		for i in 12:
			var ray:=Vector3.FORWARD.rotated(U,TAU*i/12.)
			k.egg(U*128.+ray*39.,Vector3(22.,73.,22.),"hull" if i%2 else "paint")
			k.rod(ray*43.+U*78.,ray*4.+U*2.,.47,"gold")
			k.rod(ray*60.+U*121.,ray*60.+U*144.,1.3,"glow")
		k.ring(U*181.,38.,3.1,"glow",FLAT)
		k.ring(U*74.,44.,2.4,"glow",FLAT)
		k.egg(U*199.,Vector3(24.,5.,24.),"glow")
		k.rod(U*203.,U*245.,1.3,"light",.33)
	var b:=_model(node,"Aerostat",p,k)
	b.scale=Vector3.ONE*1.37
	var basket:=sled(b)
	basket.scale=Vector3.ONE*2.4
	return b

static func glider(node:Node3D)->MeshInstance3D:
	var k
	if not cache.has("Courier"):
		k=Kit.new()
		k.setup(Color("55ffdc"))
		for sign_ in [-1.,1.]:
			var tip:=Vector3(sign_*29.,3.,17.)
			k.plate([Vector3(.0,1.,-5.),tip,Vector3(.0,1.,9.)],1.,"hull")
			k.rod(Vector3(.0,1.,-5.),tip,1.15,"glow",.43)
			k.rod(tip,tip+Vector3(sign_*8.,5.,8.),1.1,"light",.22)
	return _model(node,"Courier",Vector3.ZERO,k)

static func hoops(node:Node3D,warning:bool)->MeshInstance3D:
	var key:="Corona" if warning else "Fairway"
	var k
	if not cache.has(key):
		k=Kit.new()
		k.setup(Color("ff6a47" if warning else "4fffe1"))
		k.ring(Vector3.ZERO,420.,4.5,"glow")
		k.ring(Vector3.ZERO,445.,1.6,"light")
		for i in 24:
			var a:=Vector3.UP.rotated(Vector3.BACK,i*TAU/24.)
			var b:=a.rotated(Vector3.BACK,PI*.5)
			k.rod(a*420.,a*461.,5.1,"glow",1.)
			if i%3==0:
				for sign_ in [-1.,1.]:
					k.rod(a*366.,a*409.+b*sign_*29.,6.3,"light",1.8)
					k.rod(a*490.,a*428.+b*sign_*29.,4.8,"glow",2.3)
	return _model(node,key,Vector3.ZERO,k)
