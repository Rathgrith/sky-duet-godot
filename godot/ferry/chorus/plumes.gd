extends RefCounted
## Rime decorations reuse the twelve Tundra hinges, so a severed cord folds
## the fan at the same time its live core goes dark. No extra draw calls.
const Tundra=preload("res://ferry/tundra.gd")
const Forge=preload("res://magic/ordnance/forge.gd")
const Mirror=preload("res://contacts/reflected.gd")
const UP:=Vector3.UP
const BACK:=Vector3.BACK
const LIGHT:=[Color("ff5024"),Color("37eaff"),Color("ffcf58"),Color("ffa31f")]
const PAINT:=[Color("eb2629"),Color("146dcc"),Color("fff7df"),Color("183d75")]
const SHADE:=[Color("7d0f27"),Color("053569"),Color("47608a"),Color("0d2444")]
const LINE:=[Color("ffc85b"),Color("93fcff"),Color("eb8b25"),Color("ffa224")]
const TIPS:=[
	[Vector3(41,7,4),Vector3(35,5,10),Vector3(28,4,12),Vector3(18,2,15),Vector3(15,5,28),Vector3(16,10,42)],
	[Vector3(31,4,-16),Vector3(39,6,-10),Vector3(41,6,-2),Vector3(40,4,6),Vector3(31,1,13),Vector3(15,-3,15)],
	[Vector3(31,8,-17),Vector3(41,8,-11),Vector3(39,7,-1),Vector3(34,6,8),Vector3(26,6,16),Vector3(17,5,22)]
]
static var airframes:={}
static var wings:={}
static var feathers:={}
static var cores:={}

static func equip(u,id:int):
	var rig=u.body.get_node_or_null("Tundra")
	if not rig or rig.variant!=3 or id<0 or id>=3:return
	if rig.hub.get_meta(&"rime_id",-1)==id:return
	if not wings.has(id):
		wings[id]=_shoulder(id)
		cores[id]=_core(id)
		feathers[id]=[]
		for slot in 6:feathers[id].append(_feather(id,slot))
	finish_hull(u.body,id)
	rig.hub.get_child(0).mesh=cores[id]
	rig.hub.set_meta(&"rime_id",id)
	for side in 2:
		rig.wings[side].get_child(0).mesh=paired(wings[id],side)
		for j in 6:rig.fans[6*side+j].get_child(0).mesh=paired(feathers[id][j],side)

static func paired(mesh:Mesh,side:int)->Mesh:
	return mesh if side==1 else Mirror.shape(mesh)

static func finish_hull(body,id:int):
	# Recolour fixed facets only. Retain the original canopy, panel normals,
	# control UVs and lamp masks, including the fraction lost to battle damage.
	if not airframes.has(id):
		var a:=Tundra._body(0 if id==3 else 3).surface_get_arrays(0)
		var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
		for j in colors.size():
			var c:=colors[j]
			if c.a>.0:colors[j]=Color(LIGHT[id].lerp(Color.WHITE,.13),c.a)
			elif c.r>.9 and c.b>.65:colors[j]=Color("f4fbff00")
			elif c.r>.72 and c.g>.55:colors[j]=Color(PAINT[id],.0)
			elif c.r>.41 and c.g<.31:colors[j]=Color(LINE[id],.111)
			elif c.r>.30:colors[j]=Color(SHADE[id],.0)
		_balance(colors)
		a[Mesh.ARRAY_COLOR]=colors
		var skin:=ArrayMesh.new()
		skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		airframes[id]=skin
	body.get_node("Airframe").mesh=airframes[id]
	body.trail.material_override.set_shader_parameter("tint",LIGHT[id])
	body.trail.material_override.set_shader_parameter("strength",.82)

static func kit(id:int):
	var k=Forge.new()
	k.setup(LIGHT[id])
	# Alpha is power in contacts/enamel.gdshader, never opacity.
	k.colors={"dark":Color("0d183200"),"metal":Color("95a6b900"),
		"gold":Color(LINE[id],.165),"edge":Color(LIGHT[id],.40),
		"paint":Color(PAINT[id],.127),"shade":Color(SHADE[id],.096),
		"glaze":Color(PAINT[id],.0),"silver":Color("deefff00"),"pearl":Color("effbff1c"),"ivory":Color("fff6dd47")}
	return k

# The mobile renderer converts linear emission at presentation. With
# compatibility rendering, enamel already outputs in display space.
# Match its dim rails to that square-root curve and keep white-hot tips.
static func _balance(colors:PackedColorArray):
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":return
	for i in colors.size():
		var power:=colors[i].a
		if power>0. and power<.16:colors[i].a=sqrt(.16*power)

static func cast(k)->ArrayMesh:
	var a:Array=k.bake().surface_get_arrays(0)
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	_balance(colors)
	a[Mesh.ARRAY_COLOR]=colors
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	for i in uv.size():uv[i].x=.43-.18*uv[i].y
	a[Mesh.ARRAY_TEX_UV]=uv
	var hinges:=PackedVector2Array()
	hinges.resize(uv.size())
	a[Mesh.ARRAY_TEX_UV2]=hinges
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

# Closed airfoil with a swept enamel spine. Bending the spine rather than
# rotating the entire panel keeps the roots seated on their moving hinges.
static func _facet(k,a:Vector3,b:Vector3,c:Vector3,light:Color,fa:float,fb:float,fc:float):
	var normal:=(b-a).cross(c-a).normalized()
	if normal.is_zero_approx():return
	k.surf.set_normal(normal)
	# A brushed leading rail and a darker flush rear panel. Blend lacquer
	# along the span in vertex colours so narrow grooves survive at distance.
	k.surf.set_uv(Vector2(.34,.4))
	k.surf.set_color(Color(light,light.a*fa))
	k.surf.add_vertex(a)
	k.surf.set_color(Color(light,light.a*fc))
	k.surf.add_vertex(c)
	k.surf.set_color(Color(light,light.a*fb))
	k.surf.add_vertex(b)

static func blade(k,a:Vector3,b:Vector3,bow:Vector3,width:float,face:String,underside:String,trim:String,curve:=false):
	var edge:=Vector3(b.z-a.z,0.,a.x-b.x).normalized()
	var last:PackedVector3Array
	var count:=14 if curve else 9
	for i in count+1:
		var t:=float(i)/count
		var p:=a.lerp(b,t)+bow*(4.*t*(1.-t))
		var w:=width*(sqrt(maxf(.0,1.-pow((t-.37)/.63,2.))) if curve else minf(.68+t*.87,(1.-t)*1.66))
		var cross:=edge*w
		var rise:=UP*w*.26
		var strip:=PackedVector3Array([p+cross,p+cross*.82+rise*.49,p+cross*.30+rise,p+cross*.15+rise,p-cross*.78+rise*.15,p-cross,p-rise*.52])
		if i>0:
			var below:="silver" if underside=="pearl" else "glaze" if underside=="paint" else underside
			var materials:=[trim if t>.39 else "metal",face,"gold",underside,"dark",below,"metal"]
			for j in strip.size():
				var n:=(j+1)%strip.size()
				var tone:Color=k.colors[materials[j]]
				if j==3 and i>count-3:tone=k.colors["paint"]
				var tip:=.48+t*.85
				var base:=tip-.85/count
				_facet(k,last[j],last[n],strip[j],tone,base,base*.59,tip)
				_facet(k,strip[n],strip[j],last[n],tone,tip*.59,tip,base*.59)
			if i==count-3:
				# One small inlaid kite at the tip of each vane.
				var fore:=last[3].lerp(last[4],.39)+UP*.05
				var aft:=strip[3].lerp(strip[4],.39)+UP*.05
				k.plate([fore,strip[3].lerp(last[3],.62)+UP*.08,aft,strip[4].lerp(last[4],.62)+UP*.08],.042,"gold")
		else:
			k._coat("dark")
			for j in range(1,strip.size()-1):k._face(strip[0],strip[j+1],strip[j])
		last=strip

static func _feather(id:int,n:int)->ArrayMesh:
	var k=kit(id)
	var tip:Vector3=TIPS[id][n]
	match id:
		0:
			var bow:=Vector3(-3.,.6,-4.) if n<4 else Vector3(-7.,-2.,1.)
			blade(k,Vector3.ZERO,tip,bow,3.22 if n<4 else 2.9,"gold" if n==4 else "paint","shade" if n%2 else "paint","edge")
		1:
			blade(k,Vector3.ZERO,tip,Vector3(-1.,-1.5,3.1),4.28,"pearl" if n in [0,5] else "paint","shade","edge",true)
		2:
			blade(k,Vector3.ZERO,tip,Vector3(2.,1.2,-2.),4.25,"gold" if n%3==0 else "pearl","paint","edge")
	return cast(k)

static func _shoulder(id:int)->ArrayMesh:
	var k=kit(id)
	blade(k,Vector3(2.,.5,-7.),Vector3(18.,.7,11.),Vector3(1.,.0,-2.),6.48,"glaze","shade","pearl")
	var tail:Vector3=[Vector3(11.,3.,46.),Vector3(22.,4.,23.),Vector3(11.,3.,32.)][id]
	blade(k,Vector3(7.,1.,7.),tail,Vector3(-1.,.6,.0),3.65,"pearl","paint","edge",id==1)
	var p:=Vector3(12.1,4.2,-2.)
	k.rod(p-UP*2.9,p,2.68,"dark",3.59,12)
	k.rod(p,p+UP*.28,3.59,"gold",3.24,12)
	k.rod(p+UP*.28,p+UP*.38,3.14,"dark",3.04,12)
	_badge(k,id,p+UP*.54)
	return cast(k)

static func _badge(k,id:int,p:Vector3):
	match id:
		0: # Two narrow tail forks.
			for s in [-1.,1.]:
				k.plate([p+Vector3(0.,0.,.05),p+Vector3(s*2.55,.0,-1.55),p+Vector3(s*.67,.0,.33),p+Vector3(s*1.4,.0,2.3)],.15,"edge")
		1: # A pearl inside a wave.
			k.egg(p+BACK*.56,Vector3(.64,.29,.64),"ivory")
			for s in [-1.,1.]:
				k.plate([p-BACK*2.68,p+Vector3(2.*s,.0,.32),p+Vector3(1.46*s,.0,1.79),p+Vector3(1.19*s,.0,.43)],.15,"edge")
		2:
			for j in 6:
				var d:=BACK.rotated(UP,TAU*j/6.)
				k.rod(p,p+d*2.56,.34,"ivory",.06,5)

static func _core(id:int)->ArrayMesh:
	var k=kit(id)
	k.ring(Vector3.ZERO,9.45,.46,"gold")
	k.ring(Vector3.ZERO,8.2,.20,"edge")
	for i in 6:
		var d:=UP.rotated(BACK,TAU*i/6.)
		var side:=d.cross(BACK)
		var tip:=d*(14. if id!=1 else 12.)
		k.rod(d*2.,tip,.43,"ivory",.07,6)
		match id:
			0:
				k.plate([d*5.,d*12.+side*3.,d*9.+side*2.4,d*8.+side*3.56],.29,"edge")
			1:
				k.egg(d*10.61,Vector3(.9,1.45,.9),"edge",Vector3(0.,0.,TAU*i/6.))
			2:
				for s in [-1.,1.]:
					k.rod(d*9.,d*11.+side*s*2.55,.43,"edge",.12,6)
	k.ring(Vector3.ZERO,3.04,.46,"metal")
	for i in 8:
		var a:=UP.rotated(BACK,i*TAU/8.)
		var b:=UP.rotated(BACK,(i+1)*TAU/8.)
		for d in [-1.,1.]:
			_facet(k,a*2.64,b*2.64,BACK*d*3.1,k.colors["edge"],.17,.48,.92)
	k.egg(Vector3.ZERO,Vector3(1.44,1.44,3.3),"ivory")
	return cast(k)
