extends Node3D
## Four northern variants share the small decorated fuselages and their
## sky-sampled lacquer. Replace the stock hinged panels, never the contact.
const MODELS:=["SKUA","KITE","ECHO","RIME"]
const HULLS=preload("res://contacts/models.gd").HULLS
const Forge=preload("res://magic/ordnance/forge.gd")
const TONE:=[Color("ff493b"),Color("30ffdc"),Color("de79ff"),Color("b085ff")]
const BASE:=["bandit","crow","jammer","raider"]
const PAINT:=[Color("9f1225"),Color("05898b"),Color("7a46ab"),Color("8461be")]
const PLAIN:=Color("1d2340")
const LACE:=Color("ebbe77")
const UP:=Vector3.UP
const FLAT:=Vector3(PI*.5,.0,.0)
static var frames:Dictionary={}
static var pieces:Dictionary={}
var variant:=0
var wings:Array[Node3D]=[]
var fans:Array[Node3D]=[]
var hub:Node3D
var deployment:=.0

static func display(u,model:String,time:float)->Node3D:
	var id:=MODELS.find(model)
	if id<0:return null
	var rig=u.body.get_node_or_null("Tundra")
	if not rig:
		rig=new()
		rig.name="Tundra"
		u.body.add_child(rig)
	if not rig.hub or rig.variant!=id:rig.build(u,id)
	rig.pose(time,.5-.5*cos(time*.99),false)
	return rig

# Articulated sections in the source meshes use the first UV2 coordinate.
# Keep the painted fixed vanes, engine geometry and the rotating jammer dial.
static func _body(id:int)->ArrayMesh:
	if frames.has(id):return frames[id]
	var a:Array=HULLS[BASE[id]].surface_get_arrays(0)
	var group:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var kept:=PackedInt32Array()
	for j in range(0,indices.size(),3):
		if absf(group[indices[j]].x)==1.:continue
		kept.append(indices[j])
		kept.append(indices[j+1])
		kept.append(indices[j+2])
	for n in colors.size():
		var c:=colors[n]
		if c.a>0. and c.g<.78:c=Color(TONE[id].lerp(Color.WHITE,.16),c.a)
		elif c.r>.54 and c.b<.24 and c.g<.27:c=Color(PAINT[id],.0)
		elif id==3 and c.r>c.b*1.45 and c.g>.30:c=Color(Color("cadffc") if c.r>.76 else Color("575688"),c.a)
		elif id==1 and c.r>.34 and c.g<.15:c=Color(Color("074559"),c.a)
		colors[n]=c
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_INDEX]=kept
	var hull:=ArrayMesh.new()
	hull.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	frames[id]=hull
	return hull

func _forge():
	var k:=Forge.new()
	k.setup(TONE[variant])
	k.colors.paint=PAINT[variant]
	k.colors.black=PLAIN
	k.colors.lit=Color("f93521" if variant==0 else "00deab" if variant==1 else "bb4cff")
	k.colors.hull=Color("fff2d4") if variant==0 else Color("d7f3ff")
	k.colors.gold=Color("a7cefb") if variant==3 else LACE
	k.colors.dark=Color("282947")
	return k

# Map the kit's enamel/metal encoding onto the contact shader. Hull,
# feathered panels and rotating diadem share exactly the same lighting.
func _cast(kit)->ArrayMesh:
	var mesh:ArrayMesh=kit.bake()
	var a:Array=mesh.surface_get_arrays(0)
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var parts:=PackedVector2Array()
	parts.resize(colors.size())
	for j in uv.size():
		var pigment:=colors[j]
		var glow:=uv[j].x
		if glow>.0:pigment.a=glow*.53
		elif pigment.g>.71 and pigment.b>.57 and pigment.r<.06:pigment.a=.21
		elif pigment.r>.89 and pigment.g<.23:pigment.a=.28
		elif pigment.r>.68 and pigment.b>.84 and pigment.g<.37:pigment.a=.24
		else:pigment.a=.0
		colors[j]=pigment
		uv[j]=Vector2(.44-.19*uv[j].y,uv[j].y)
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_TEX_UV2]=parts
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func _part(label:String,sub:int,side:float,p:Vector3)->Node3D:
	var key:String=MODELS[variant]+label+str(sub)
	if not pieces.has(key):
		var k=_forge()
		match variant:
			0:_skua(k,label,sub)
			1:_kite(k,label,sub)
			2:_echo(k,label,sub)
			3:_rime(k,label,sub)
		pieces[key]=_cast(k)
	var pivot:=Node3D.new()
	pivot.name=label+str(sub)+("L" if side<0. else "R")
	add_child(pivot)
	pivot.position=p
	var part:=MeshInstance3D.new()
	part.mesh=pieces[key]
	part.material_override=get_parent().lacquer
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if side<0.:part.mesh=preload("res://contacts/reflected.gd").shape(part.mesh)
	pivot.add_child(part)
	return pivot

func build(u,id:int):
	for old in get_children():
		remove_child(old)
		old.queue_free()
	wings.clear()
	fans.clear()
	variant=id
	var airframe:=u.body.get_node("Airframe") as MeshInstance3D
	airframe.mesh=_body(id)
	airframe.scale=Vector3.ONE*(.84 if id==1 else 1.68)
	u.body.lacquer.set_shader_parameter("lacquered",true)
	u.body.trail.material_override.set_shader_parameter("tint",TONE[id])
	hub=_part("hub",0,1.,Vector3.ZERO)
	for s in [-1.,1.]:
		wings.append(_part("wing",0,s,Vector3.ZERO))
		if id==3:
			for j in 6:
				fans.append(_part("plume",j,s,Vector3(s*(7.+j*.89),1.22,-4.6+3.57*j)))
		else:
			var origin:Vector3=[Vector3(15.,.51,6.),Vector3(8.,.46,.0),Vector3(23.,1.81,2.)][id]
			fans.append(_part("flip",0,s,origin*Vector3(s,1.,1.)))

func pose(t:float,open:float,quiet:bool):
	deployment=clampf(open,.0,1.)
	var f:=deployment*deployment*(3.-2.*deployment)
	var gain:=.20 if quiet else 1.
	for i in 2:
		var s:=i*2.-1.
		var breath:=.036*gain*sin(t*2.1+i)
		match variant:
			0:
				fans[i].rotation=Vector3(.0,-s*(.52-.58*f),s*(-.09-.33*f+breath))
			1:
				fans[i].rotation=Vector3(.0,-s*(.30-.36*f),s*(.23+.47*f+breath))
			2:
				fans[i].rotation=Vector3(.0,s*(.57-.55*f),s*(t*gain*(.89+f*.14)))
			3:
				for j in 6:
					var spread:=smoothstep(.0,.69,f-.06*j)
					fans[i*6+j].rotation=Vector3(.0,s*(-.58+.63*spread-.09*j/6.),s*(.025+.14*spread+sin(t*1.78+.83*j)*.055*gain))
	match variant:
		0:
			hub.position=Vector3(.0,-4.-f*6.,-12.)
			hub.rotation.z=t*gain
			hub.scale=Vector3.ONE*(.16+.84*f)
		1:
			hub.position=Vector3(.0,2.6+3.2*f,4.6)
			hub.rotation.y=t*1.65*gain
			hub.scale=Vector3.ONE*(.74+.26*f)
		2:
			hub.position=Vector3(.0,2.,4.7)
			hub.rotation=Vector3(.09*sin(.54*t)*gain,.0,-t*.47*gain)
			hub.scale=Vector3.ONE*(.83+.24*f)
		3:
			hub.position=Vector3(.0,5.+14.*f,3.)
			hub.rotation.z=t*.62*gain
			hub.visible=open>.01
			hub.scale=Vector3.ONE*maxf(.02,f)

# Raised bevel, contrasting shoulder, inset gold piping and a lit edge.
# The two facets use distinct planes so the metal catches light in a bank.
func _vane(k,a:Vector3,b:Vector3,c:Vector3,d:Vector3,coat:String,ridge:float,light:=true):
	var p:=a.lerp(d,.32)+UP*ridge
	var q:=b.lerp(c,.32)+UP*ridge*.54
	k.plate([a,b,p],.28,coat)
	k.plate([p,b,q],.28,coat)
	k.plate([p,q,d],.32,"dark")
	k.plate([q,c,d],.32,"black")
	k.rod(a,b,.23,"gold",.115,6)
	k.rod(p,q,.13,"gold",.08,5)
	k.rod(d,c,.16,"metal",.08,5)
	if light:k.rod(a.lerp(b,.20)+UP*.21,b+UP*.12,.18,"glow",.09,6)
	k.plate([a.lerp(b,.56)+UP*.19,a.lerp(b,.71)+UP*.19,p.lerp(q,.76)+UP*.20],.035,"hull")

func _gem(k,p:Vector3,r:float,c:String):
	k.rod(p-UP*r*.32,p,r*.19,c,r,6)
	k.rod(p,p+UP*r*.75,r,c,.04,6)

func _skua(k,part:String,_n:int):
	if part=="hub":
		k.ring(Vector3.ZERO,4.2,.42,"gold")
		k.ring(Vector3.ZERO,3.71,.18,"glow")
		k.egg(Vector3.ZERO,Vector3.ONE*2.3,"glow")
		for i in 5:
			var a:=UP.rotated(Vector3.BACK,i*TAU/5.)
			k.rod(a*4.,a*6.5,.72,"light",.02,5)
	elif part=="wing":
		var a:=Vector3(2.,.1,-13.1)
		var b:=Vector3(20.,1.2,4.)
		var c:=Vector3(14.,.7,18.)
		var d:=Vector3(2.,1.,12.)
		_vane(k,a,b,c,d,"paint",1.34)
		k.rod(Vector3(13.,.4,12.),Vector3(13.,.62,16.),1.44,"gold",1.17)
		k.rod(Vector3(12.,.4,13.),Vector3(16.,.9,29.),2.03,"paint",.24,6)
		k.rod(Vector3(11.,1.4,14.),Vector3(15.8,1.4,28.),.28,"glow",.08,6)
		k.rod(Vector3(16.,-1.,6.),Vector3(16.,3.1,6.),2.3,"black",2.52,8)
		k.ring(Vector3(16.,3.21,6.),1.88,.28,"gold",FLAT)
		# Mirrored scarlet chevrons are visible across a dark approach,
		# above the port and starboard vanes and below the tilted claws.
		for j in 3:
			var p:=Vector3(3.75,3.21,-3.8+j*2.34)
			k.plate([p,p+Vector3(6.64,-.77,3.44),p+Vector3(.23,.0,1.42)],.11,"lit")
		k.rod(Vector3(13.5,.44,17.),Vector3(16.,1.15,27.5),.38,"lit",.07,5)
		_gem(k,Vector3(16.,3.19,6.),1.44,"glow")
	else:
		# Downward folding, forked sea-bird tips.
		_vane(k,Vector3(-1.,.0,-2.),Vector3(15.,2.4,-6.),Vector3(17.,2.,.0),Vector3(-1.,.0,8.),"hull",1.)
		_vane(k,Vector3(15.,2.42,-6.),Vector3(26.,-3.,-17.),Vector3(20.,.0,-2.),Vector3(17.,2.,.0),"paint",.62)
		k.rod(Vector3(1.,1.13,.0),Vector3(16.,3.41,-4.),.42,"lit",.33,5)
		k.rod(Vector3(16.,3.41,-4.),Vector3(25.8,-2.87,-16.7),.33,"lit",.11,5)
		k.rod(Vector3(16.,2.78,-4.),Vector3(25.7,-3.21,-16.7),.38,"lit",.17,5)
		for j in 3:
			var p:=Vector3(2.+j*3.5,.0,4.6-j*1.61)
			_vane(k,p,Vector3(12.+j*3.8,-1.+j*.45,14.-j*1.74),Vector3(9.+j*3.5,-1.,13.-j*1.7),p+Vector3(-3.,0.,2.),"paint" if j%2==0 else "gold",.45,false)

func _kite(k,part:String,_n:int):
	if part=="hub":
		k.ring(Vector3.ZERO,4.7,.31,"gold",FLAT)
		k.ring(Vector3.ZERO,3.8,.16,"glow",FLAT)
		_gem(k,Vector3.ZERO,2.7,"glow")
		for j in 6:
			var n:=Vector3.RIGHT.rotated(UP,j*TAU/6.)
			_gem(k,n*4.68,.78,"light")
	elif part=="wing":
		_vane(k,Vector3(1.,1.,-7.),Vector3(10.,.2,-2.),Vector3(8.,.32,8.),Vector3(.0,.1,6.),"paint",.87)
		_vane(k,Vector3(5.,.33,5.),Vector3(9.,1.,6.),Vector3(13.,.32,19.),Vector3(7.,.32,10.),"gold",.55)
		k.rod(Vector3(8.,-1.,0.),Vector3(8.,1.45,.0),1.46,"gold",1.11)
		_gem(k,Vector3(8.,1.48,.0),1.1,"glow")
	else:
		# An arched blade with an open cutout rather than a delta planform.
		_vane(k,Vector3(-2.,.0,-2.8),Vector3(10.,1.82,-10.),Vector3(11.,1.45,-4.),Vector3(.0,.0,4.),"paint",.86)
		_vane(k,Vector3(10.,1.82,-10.),Vector3(19.,1.76,-9.),Vector3(16.,1.,-3.5),Vector3(11.,1.45,-4.),"hull",.53)
		_vane(k,Vector3(19.,1.76,-9.),Vector3(23.,-.8,7.),Vector3(17.,.0,1.),Vector3(16.,1.,-3.5),"paint",.62)
		var prev:=Vector3(-1.,.69,.0)
		for j in 16:
			var t:float=(j+1.)/16.
			var q:=Vector3(22.3*t,1.01+1.81*sin(t*PI),-6.33*sin(PI*t)+3.53*pow(t,4.))
			k.rod(prev,q,.35,"lit",.35,6)
			if j in [5,8,11,13]:_gem(k,q,.65,"glow")
			prev=q
		for j in 4:
			var q:=Vector3(13.+j*1.69,1.78,-8.37+j*.9)
			k.plate([q,q+Vector3(1.1,.0,-.42),q+Vector3(3.,-.26,2.6)],.12,"lit")
		k.rod(Vector3(.0,.0,3.),Vector3(18.,.2,1.),.52,"metal",.29,5)
		k.rod(Vector3(1.,.4,3.),Vector3(18.,.6,1.),.14,"glow",.14,5)
		for j in 4:
			var p:=Vector3(6.+3.*j,.3,2.4-.34*j)
			k.rod(p,p+Vector3(2.,.0,4.5-j*.68),.61,"paint",.02,5)

func _echo(k,part:String,_n:int):
	if part=="hub":
		for i in 8:
			var a:=UP.rotated(Vector3.BACK,TAU*i/8.)
			var b:=a.rotated(Vector3.BACK,.48)
			var r:=a.rotated(Vector3.BACK,.14)
			k.plate([a*20.,r*25.,b*20.5],1.14,"paint")
			k.rod(a*20.,r*25.,.48,"glow",.13,6)
			k.rod(r*25.,b*20.5,.36,"gold",.17,6)
			k.rod(a*21.1,r*22.9,.42,"lit",.31,6)
		k.ring(Vector3.ZERO,20.5,.28,"glow")
	elif part=="wing":
		_vane(k,Vector3(3.,.0,-9.),Vector3(24.,1.,-2.),Vector3(25.,.8,7.),Vector3(3.,.1,11.),"hull",1.35)
		_vane(k,Vector3(8.,.0,7.),Vector3(24.,.5,6.),Vector3(24.,.8,12.),Vector3(13.,.0,17.),"paint",1.)
		k.rod(Vector3(23.,1.8,-9.),Vector3(23.,1.8,16.),2.2,"black",1.4)
		for z in [-7.,-5.,10.]:k.ring(Vector3(23.,1.8,z),2.14,.25,"glow")
	else:
		for j in 3:
			var a:=UP.rotated(Vector3.BACK,TAU*j/3.)
			var b:=a.rotated(Vector3.BACK,.61)
			k.plate([a*2.,a*11.,b*15.,b*6.],.54,"black")
			k.rod(a*2.,a*11.,.73,"paint",.52,6)
			k.rod(a*11.,b*15.,.55,"glow",.14,6)
			k.rod(a*10.7,b*7.2,.55,"lit",.29,6)
			k.egg(b*13.,Vector3(.57,.57,.77),"light")
		k.ring(Vector3.ZERO,8.7,.37,"gold")
		k.ring(Vector3.ZERO,6.9,.19,"glow")

func _rime(k,part:String,n:int):
	if part=="hub":
		k.ring(Vector3.ZERO,9.45,.45,"gold")
		k.ring(Vector3.ZERO,8.25,.16,"glow")
		for i in 6:
			var ray:=UP.rotated(Vector3.BACK,i*TAU/6.)
			var across:=ray.rotated(Vector3.BACK,PI*.5)
			k.rod(ray,ray*14.,.50,"light",.06,6)
			for s in [-1.,1.]:
				k.rod(ray*9.,ray*11.+across*s*2.5,.28,"glow",.09,6)
		k.egg(Vector3.ZERO,Vector3(2.5,3.74,2.5),"glow")
	elif part=="wing":
		_vane(k,Vector3(1.,.1,-14.),Vector3(17.,.73,-3.),Vector3(14.,1.,16.),Vector3(1.,1.,9.),"hull",1.25)
		k.rod(Vector3(6.,1.,-7.),Vector3(12.,1.57,15.),1.22,"dark",1.84,6)
		for i in 3:
			_vane(k,Vector3(3.+i*2.,1.,12.),Vector3(6.+i*2.,2.,11.),Vector3(10.+i*3.,.0,39.-i*4.),Vector3(5.+i*2.,.0,23.),"paint" if i else "hull",.95)
	else:
		var tip:=Vector3(37.-3.65*n,5.6-.68*n,-10.+n*6.4)
		var mid:=tip*.61+Vector3(1.,1.,-2.)
		_vane(k,Vector3(.0,.2,-2.),mid,mid+Vector3(.0,-1.,5.4),Vector3(-1.,.0,4.),"hull" if n%2==0 else "paint",.88)
		_vane(k,mid,tip,tip*.84+Vector3(.2,.0,2.2),mid+Vector3(.0,-1.,5.4),"gold" if n%2 else "hull",.47)
		k.rod(mid+UP*.7,tip+UP*.1,.28,"glow",.07,6)
