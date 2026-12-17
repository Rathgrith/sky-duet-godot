extends RefCounted
## One indexed mesh per moving piece. Hinges share their geometry across
## every instance, but each aircraft has its own enamel and animation.
const Forge=preload("res://magic/ordnance/forge.gd")
static var cache:={}

static func shape(key:String,tint:Color)->ArrayMesh:
	var id:=key+tint.to_html(false)
	if cache.has(id):return cache[id]
	var k=Forge.new()
	k.setup(tint)
	match key:
		"quill":_quill(k)
		"crescent":_crescent(k)
		"lens":_lens(k)
		"iris":_iris(k)
		"petal":_petal(k)
		"shield":_shield(k)
		"clasp":_clasp(k)
	var mesh:ArrayMesh=k.bake()
	mesh.resource_name=key.capitalize()
	cache[id]=mesh
	return mesh

static func _rail(k):
	k.rod(Vector3(.0,-.22,.0),Vector3(.0,.22,.0),.34,"black",.32,12)
	k.rod(Vector3(.0,-.24,.0),Vector3(.0,.24,.0),.214,"gold",.21,12)
	k.rod(Vector3(.0,-.25,.0),Vector3(.0,.25,.0),.133,"glow",.133,8)

static func _slab(k,a:Array,h:float,t:float,m:String):
	var points:Array=[]
	for v in a:points.append(Vector3(v[0],h,v[1]))
	k.plate(points,t,m)

static func _quill(k):
	# Elongated, overlapping tapered vanes with a bright rachis.
	_slab(k,[[-.28,-.29],[1.06,-.57],[5.25,.06],[2.23,.67],[.16,.46]],0.,.16,"black")
	_slab(k,[[.03,-.26],[1.02,-.58],[5.19,.058],[.91,-.037]],.0,.175,"gold")
	_slab(k,[[.36,-.06],[4.93,.073],[2.21,.57],[.77,.38]],.0,.192,"hull")
	_slab(k,[[.68,.06],[4.93,.073],[1.75,.26],[.66,.24]],.0,.216,"glow")
	_slab(k,[[.22,-.36],[1.12,-.53],[1.57,-.052],[.48,-.1]],.0,.204,"dark")
	k.rod(Vector3(2.22,.0,.646),Vector3(5.23,.0,.064),.08,"glow",.03,6)
	k.rod(Vector3(.45,.0,.502),Vector3(2.22,.0,.646),.09,"gold",.082,6)
	for i in 3:
		var x:=1.72+.46*i
		_slab(k,[[x,-.42+.064*i],[x+.079,-.41+.064*i],[x+.4,-.06],[x+.29,-.075]],.0,.195,"black")
	_rail(k)

static func _crescent(k):
	# Varying cross-section, two tapered points and a raised enamel spine.
	for i in 18:
		var a:=lerpf(-1.31,1.31,float(i)/18.)
		var b:=lerpf(-1.31,1.31,float(i+1)/18.)
		var x:=Vector3(2.81*cos(a)-.85,.0,4.12*sin(a))
		var y:=Vector3(2.81*cos(b)-.85,.0,4.12*sin(b))
		var r:=Vector3(cos(a),.0,sin(a))*maxf(.012,cos(1.18*a))
		var s:=Vector3(cos(b),.0,sin(b))*maxf(.012,cos(1.18*b))
		k.plate([x-r*.91,y-s*.91,y+s*.16,x+r*.16],.154,"black")
		k.plate([x-r*.59,y-s*.59,y-s*.11,x-r*.11],.175,"dark" if i%4==0 else "paint")
		k.plate([x-r*.79,y-s*.79,y-s*.66,x-r*.66],.194,"gold")
		k.plate([x-r*.072,y-s*.072,y+s*.19,x+r*.19],.18,"glow")
	_slab(k,[[-.29,-.24],[.7,-.91],[1.46,-.74],[1.46,.74],[.7,.91],[-.29,.24]],.0,.21,"metal")
	_slab(k,[[.03,-.37],[.75,-.77],[1.23,.0],[.75,.77],[.03,.37]],.0,.246,"black")
	for side in [-1.,1.]:
		_slab(k,[[.24,side*.17],[.72,side*.58],[1.09,side*.06],[.84,side*.12]],.0,.276,"glow")
	_rail(k)

static func _clasp(k):
	# Dorsal plinth and the two forked arms supporting the rotating eye.
	k.egg(Vector3(.0,.62,1.1),Vector3(.52,.44,2.1),"dark")
	k.egg(Vector3(.0,.91,.57),Vector3(.235,.19,1.28),"gold")
	for j in [-1.,1.]:
		var v:=Vector3(j*.32,.55,1.24)
		var p:=Vector3(j*1.45,2.54,.11)
		k.rod(v,p,.21,"black",.135,8)
		k.rod(v+Vector3.FORWARD*.16,p+Vector3.FORWARD*.106,.056,"glow",.047,6)
		k.rod(p,p+Vector3.UP*.46,.17,"gold",.15,8)

static func _lens(k):
	k.ring(Vector3.ZERO,1.46,.165,"dark")
	k.ring(Vector3.ZERO,1.224,.063,"glow")
	k.ring(Vector3.FORWARD*.154,1.48,.043,"gold")
	k.ring(Vector3.BACK*.154,1.48,.043,"gold")
	for i in 8:
		var a:=TAU*i/8.
		var p:=Vector3(cos(a),sin(a),0.)*1.45
		k.box(p,Vector3(.47,.23,.42),"black",Vector3(.0,.0,a))
		k.box(p,Vector3(.138,.137,.467),"light",Vector3(.0,.0,a))

static func _iris(k):
	k.egg(Vector3.ZERO,Vector3(1.18,1.12,.37),"glass")
	k.egg(Vector3.ZERO,Vector3(.98,.948,.43),"glow")
	k.egg(Vector3.ZERO,Vector3(.39,.862,.51),"black")
	k.egg(Vector3.ZERO,Vector3(.12,.672,.54),"light")

static func _petal(k):
	# A shutter raising in front of the lens. Radius along local +X.
	k.plate([Vector3(-.3,-.19,.0),Vector3(.44,-.55,.0),Vector3(2.19,.14,.0),
		Vector3(.53,.48,.0),Vector3(-.3,.12,.0)],.14,"black")
	k.plate([Vector3(.08,-.14,.0),Vector3(.55,-.43,.0),Vector3(2.11,.14,.0),
		Vector3(.41,.13,.0)],.16,"hull")
	k.plate([Vector3(.22,.17,.0),Vector3(2.19,.14,.0),Vector3(.48,.32,.0)],.18,"glow")
	k.rod(Vector3(.0,.0,-.16),Vector3(.0,.0,.16),.174,"gold",.174,8)

static func _shield(k):
	_slab(k,[[-.37,-.21],[2.21,-1.67],[3.35,-1.22],[2.59,2.72],[.63,1.69],[-.37,.38]],.0,.22,"black")
	_slab(k,[[.13,-.32],[2.21,-1.55],[3.17,-1.18],[1.31,.0],[.13,.24]],.0,.24,"gold")
	_slab(k,[[.22,.31],[3.15,-1.1],[2.46,2.47],[.64,1.48]],.0,.235,"paint")
	_slab(k,[[.22,.031],[2.24,-1.31],[2.72,-1.16],[.31,.22]],.0,.26,"hull")
	_slab(k,[[.82,.26],[2.78,-.81],[2.19,1.73],[1.08,1.13]],.0,.257,"dark")
	for i in 3:
		var x:=1.13+i*.47
		_slab(k,[[x,.41-.26*i],[x+.14,.33-.26*i],[x+.04,.97+.148*i],[x-.082,.899+.13*i]],.0,.276,"glow")
	_rail(k)
