extends RefCounted
## Four miniature magical relics. All decoration is geometry, so their
## silhouettes and enamel patterns survive in an unlit hangar preview.

static func build(k,mode:int):
	match mode:
		7:_feathers(k)
		8:_orrery(k)
		9:_comet(k)
		10:_eclipse(k)

# A sheet in a local, potentially oblique frame. Every vertex is coplanar.
static func _sheet(k,o:Vector3,x:Vector3,z:Vector3,profile:Array,depth:float,coat:String):
	var points:Array=[]
	for v in profile:points.append(o+x*v[0]+z*v[1])
	k.plate(points,depth,coat)

# Four separate gilded feathers splay out from a black spindle. Small
# cut-ins on the barbs preserve the fourfold rhythm in side view.
static func _feathers(k):
	k.rod(Vector3(0,0,-1.49),Vector3(0,0,-.74),.022,"gold",.161,6)
	k.rod(Vector3(0,0,-.75),Vector3(0,0,1.09),.157,"dark",.174,8)
	k.rod(Vector3(0,0,1.075),Vector3(0,0,1.354),.19,"metal",.235,8)
	k.ring(Vector3(0,0,1.341),.211,.032,"gold")
	k.egg(Vector3(0,0,1.317),Vector3(.186,.186,.171),"glass")
	k.ring(Vector3(0,0,1.397),.158,.017,"glow")
	for side in [-1.,1.]:
		for level in [-1.,1.]:
			var o:=Vector3(0,.062*level,0)
			var x:=Vector3(side,level*.49,0.)
			var n:=Vector3(-side*.49,level,0.).normalized()
			var link:=o+x*.28+Vector3.BACK*.21
			k.rod(Vector3(.073*side,.063*level,.16),link,.088,"metal",.116,6)
			_sheet(k,o,x,Vector3.BACK,[[.13,-1.38],[.36,-.79],[.58,.4],[.54,.82],[.27,1.3],[.145,1.12]],.124,"black")
			_sheet(k,o+n*.071,x,Vector3.BACK,[[.146,-1.36],[.354,-.75],[.557,.4],[.538,.79],[.275,1.26],[.16,1.10]],.038,"gold")
			_sheet(k,o+n*.095,x,Vector3.BACK,[[.168,-1.21],[.33,-.76],[.527,.23],[.49,.7],[.24,1.1],[.185,.73]],.026,"hull")
			_sheet(k,o+n*.113,x,Vector3.BACK,[[.246,-.67],[.491,.42],[.441,.65],[.298,.92]],.018,"paint")
			var line:=o+n*.132
			k.rod(line+x*.252-Vector3.BACK*.61,line+x*.366+Vector3.BACK*.47,.012,"glow",.026,6)
			for j in 3:
				var at:=line+x*(.292-j*.012)+Vector3.BACK*(.60+j*.124)
				k.rod(at,at+x*.097-Vector3.BACK*.105,.016,"dark",.009,5)
			# The inset jewel faces the rear, where the feather tips part.
			k.egg(o+x*.275+Vector3.BACK*1.183,Vector3(.058,.061,.14),"paint")
			k.rod(o+x*.275+Vector3.BACK*1.30,o+x*.275+Vector3.BACK*1.345,.045,"light",.018,6)

# Five teardrops on the orbital track, two intersecting meridians
# and long white arched hands over a largely open middle.
static func _orrery(k):
	for i in 2:
		var angle:=1.02 if i else -1.02
		var rot:=Vector3(angle,0,0)
		k.ring(Vector3.ZERO,.55,.048,"hull" if i else "metal",rot)
		k.ring(Vector3.ZERO,.486,.018,"glow" if i else "gold",rot)
		for j in 4:
			var a:float=TAU*(j+.5)/4.
			var p:=Basis.from_euler(rot)*Vector3(.549*cos(a),.549*sin(a),0)
			k.box(p,Vector3(.117,.06,.125),"paint",Vector3(angle,0.,a))
	for i in 5:
		var star_axis:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.+.12)
		var star:=star_axis*.421
		k.rod(star+Vector3.UP*.122,star,.011,"gold",.081,6)
		k.rod(star,star-Vector3.UP*.145,.079,"glow",.004,6)
		k.ring(star,.081,.013,"metal",Vector3(PI*.5,0,0))
	k.egg(Vector3.ZERO,Vector3(.283,.326,.283),"glass")
	k.ring(Vector3.ZERO,.291,.024,"gold",Vector3(PI*.5,.0,.0))
	k.rod(Vector3(0,-.397,0),Vector3(0,.397,0),.104,"metal",.104,8)
	for end in [-1.,1.]:
		var z:=Vector3(0.,0.,end)
		var stem:=Vector3(0.,-.125*end,0.)
		var y:=Vector3(0.,end*.08,0.)
		k.rod(Vector3.UP*(end*.325),Vector3.UP*(end*.425),.182,"gold",.084,8)
		k.rod(Vector3.UP*(end*.418),Vector3.UP*(end*.438),.09,"light",.061,8)
		for side in [-1.,1.]:
			var x:=Vector3(side,.0,.0)
			_sheet(k,stem,x,z+y,[[.058,1.49],[.21,1.24],[.51,.40],[.43,.27],[.19,.50],[.03,1.09]],.18,"dark")
			for face in [-1.,1.]:
				var surface:Vector3=stem+Vector3.UP*face*.092
				_sheet(k,surface,x,z+y,[[.067,1.44],[.191,1.22],[.489,.404],[.43,.29],[.22,.52],[.042,1.11]],.042,"hull")
				_sheet(k,surface+Vector3.UP*face*.025,x,z+y,[[.119,1.3],[.407,.438],[.244,.617]],.018,"paint")
			var tip:Vector3=stem+x*.43+(z+y)*.316
			k.rod(tip,x*.549,.057,"gold",.07,8)
		k.box(stem+(z+y)*1.15,Vector3(.164,.257,.34),"black")
		k.box(stem+(z+y)*1.29,Vector3(.162,.266,.059),"glow")

# Long Night. A folded eight-face jewel trails three rigid spirals.
# Each facet is triangular so its different edge angles meet cleanly.
static func _comet(k):
	var point:=Vector3(0,0,-1.49)
	var root:=Vector3(0,0,.486)
	var joints:=[]
	for i in 8:
		var a:=i*TAU/8.
		joints.append(Vector3(.435*cos(a),.315*sin(a),-.49))
	for i in 8:
		var a:Vector3=joints[i]
		var b:Vector3=joints[(i+1)%8]
		k.plate([point,a,b],.022,"hull" if i%2 else "metal")
		k.plate([a,root,b],.024,"dark" if i%2 else "glass")
		if i%2==0:
			k.rod(point.lerp(a,.061),a,.009,"paint",.039,6)
			k.rod(a,a.lerp(root,.68),.025,"glow",.009,6)
		k.rod(a,b,.026,"metal",.026,6)
	k.ring(Vector3(0,0,-.21),.357,.042,"paint")
	k.ring(Vector3(0,0,-.128),.321,.018,"glow")
	k.rod(Vector3(0,0,.11),Vector3(0,0,.91),.141,"black",.083,8)
	k.egg(Vector3(0,0,.92),Vector3(.105,.105,.192),"gold")
	for i in 3:
		var a:Vector3
		var b:Vector3
		for j in 9:
			var t:=j/8.
			var angle:=TAU*i/3.+1.89*t+PI*.5
			var span:=.108*(1.-t*t)+.014
			var r:=.243+.115*sin(t*PI)-.04*t
			var radial:=Vector3(cos(angle)*1.37,sin(angle),0)
			var tangent:=Vector3(-sin(angle),cos(angle),0)
			var center:=radial*r+Vector3.BACK*(.027+t*(1.445-i*.109))
			var tip:=center+tangent*span
			var base:=center-tangent*span
			if j>0:
				k.plate([a,b,base],.047,"metal" if j==2 else "hull")
				k.plate([a,base,tip],.047,"hull" if j!=6 else "paint")
				k.rod(a,tip,.025,"paint",.025,6)
				k.rod(b,base,.014,"glow" if j in [2,3,4] else "dark",.014,5)
			a=tip
			b=base

# Two interlocked crescents tilt in opposite directions around a dark moon.
# Slivers of negative space separate the horns from the violet equator.
static func _eclipse(k):
	k.egg(Vector3.ZERO,Vector3(.292,.299,.353),"black")
	k.ring(Vector3.ZERO,.339,.035,"glow",Vector3(1.12,.0,.0))
	k.ring(Vector3.ZERO,.388,.022,"gold",Vector3(.94,.0,.0))
	for side in [-1.,1.]:
		k.rod(Vector3.UP*.25*side,Vector3.UP*.322*side,.158,"metal",.121,8)
		k.rod(Vector3.UP*.318*side,Vector3.UP*.336*side,.104,"paint",.078,8)
		var base:=Vector3.ZERO
		var edge:=Vector3.ZERO
		var inlay:=Vector3.ZERO
		for i in 13:
			var t:=i/12.
			var a:float=lerpf(-1.87,1.32,t)
			var width:=.204*pow(maxf(.0,sin(PI*t)),.77)+.023
			var x:=.579*cos(a)
			var z:=1.471*sin(a)
			var inner:=x-width*(.72+.28*cos(a))
			var lift:=.45*x-.096*z
			var outer:=Vector3(side*x,side*lift,side*z)
			var inside:=Vector3(side*inner,side*(.45*inner-.096*z),side*z)
			var line:=outer.lerp(inside,.31)
			if i>0:
				var color:="metal" if i in [2,8,11] else "dark"
				k.plate([edge,base,inside,outer],.143,color)
				for face in [-1.,1.]:
					var off:Vector3=Vector3.UP*.092*face
					k.plate([inlay+off,base+off,inside+off,line+off],.032,"paint" if i in [4,5,6,7,8] else "hull")
				k.rod(edge,outer,.024,"gold",.024,6)
				k.rod(base,inside,.019,"glow" if i>=4 and i<=9 else "metal",.019,6)
			if i==7:
				k.rod(Vector3(.13*side,.07*side,.0),inside,.082,"dark",.109,8)
				k.egg(inside,Vector3(.091,.103,.119),"gold")
			base=inside
			edge=outer
			inlay=line
