extends RefCounted
## The four factory charms. All coordinates are local to the
## preview cradle. Each has a different profile, even with the lamps off.
static func build(k,plane:int):
	match plane:
		0:_quartet(k)
		1:_orbit(k)
		2:_flash(k)
		3:_gale(k)
		_:return
	# The common saddle lies above the silhouette, clear of the moving
	# side plates. The two pads meet the same sockets as the bonus forms.
	for z in [-.32,.32]:
		k.box(Vector3(0,.216,z),Vector3(.111,.342,.119),"dark")
		k.box(Vector3(0,.386,z),Vector3(.182,.062,.174),"metal")
		k.box(Vector3(0,.425,z),Vector3(.111,.024,.116),"black")

static func _spine(k,a:float,b:float,r:float,end:float,finish:String,n:=8):
	k.rod(Vector3(0,0,a),Vector3(0,0,b),r,finish,end,n)

# A folded enamel panel specified as a convex plan view (outboard, Z).
# The same plane is used for the panel and each of its raised inlays.
static func _facet(k,side:int,y:float,fold:float,depth:float,finish:String,outline:Array):
	var points:=[]
	for p:Vector2 in outline:
		points.append(Vector3(p.x*side,y+p.x*fold,p.y))
	k.plate(points,depth,finish)

static func _quartet(k):
	# 四重追星. A small dark cross holds four fluted, separate star buds.
	# The pale faces and the open space between petals read from below.
	_spine(k,-1.49,-.66,.017,.122,"gold",4)
	_spine(k,-.66,.84,.122,.102,"black",4)
	_spine(k,.84,1.49,.102,.019,"gold",4)
	for z in [-.37,.64]:
		k.box(Vector3(0,0,z),Vector3(.55,.14,.119),"dark")
		k.box(Vector3(0,0,z),Vector3(.115,.58,.088),"metal")
		for side in [-1,1]:
			k.box(Vector3(.251*side,0,z),Vector3(.135,.39,.118),"metal")
			k.box(Vector3(0,.3*side,z),Vector3(.102,.039,.079),"gold")
	for side in [-1,1]:
		for crown in [-1,1]:
			var a:=Vector3(.238*side,.166*crown,0.)
			var tip:=Vector3(.354*side,.257*crown,0.)
			# Alternating panels leave an uninterrupted glass lozenge.
			var z:float=-1.39 if crown==side else -1.24
			k.rod(tip+Vector3.BACK*z,a+Vector3.FORWARD*.97,.021,"glass",.111,6)
			k.rod(a+Vector3.FORWARD*.97,a+Vector3.FORWARD*.9,.114,"glow",.124,6)
			k.rod(a+Vector3.FORWARD*.9,a+Vector3.FORWARD*.36,.124,"hull",.166,6)
			k.rod(a+Vector3.FORWARD*.36,a+Vector3.BACK*.18,.168,"dark",.157,6)
			k.rod(a+Vector3.BACK*.18,a+Vector3.BACK*.26,.162,"gold",.162,6)
			k.rod(a+Vector3.BACK*.26,a+Vector3.BACK*.81,.164,"hull",.143,6)
			k.rod(a+Vector3.BACK*.81,a+Vector3.BACK*.94,.144,"paint",.119,6)
			k.rod(a+Vector3.BACK*.94,tip+Vector3.BACK*1.32,.113,"metal",.027,6)
			var tilt:float=.38*crown
			var base:float=.088*crown
			_facet(k,side,base,tilt,.065,"hull",[
				Vector2(.31,-.31),Vector2(.527,.125),Vector2(.498,.66),Vector2(.298,.457)])
			_facet(k,side,base,tilt,.058,"paint",[
				Vector2(.524,.162),Vector2(.602,.375),Vector2(.529,.835),Vector2(.485,.632)])
			_facet(k,side,base,tilt,.053,"dark",[
				Vector2(.315,.63),Vector2(.494,.89),Vector2(.547,1.46),Vector2(.329,1.16)])
			_facet(k,side,base,tilt,.062,"metal",[
				Vector2(.419,.851),Vector2(.478,.936),Vector2(.514,1.345),Vector2(.448,1.206)])
			k.box(a+Vector3(0,.159*crown,-.072),Vector3(.043,.026,.34),"light")

static func _orbit(k):
	# 破阵连环. Three canted, interlocking dials surround suspended glass.
	# Two flared porcelain clasps bracket the open central gallery.
	_spine(k,-1.495,-1.275,.036,.174,"glass")
	_spine(k,-1.275,-1.244,.18,.193,"light")
	_spine(k,-1.244,-1.013,.199,.273,"hull")
	_spine(k,-1.013,-.938,.277,.28,"gold")
	_spine(k,-.938,-.754,.28,.212,"dark")
	_spine(k,-.754,-.564,.214,.107,"paint")
	_spine(k,-.57,.58,.092,.092,"black")
	_spine(k,.56,.789,.112,.25,"metal")
	_spine(k,.789,1.055,.257,.29,"hull")
	_spine(k,1.055,1.151,.29,.249,"paint")
	_spine(k,1.151,1.248,.255,.19,"dark")
	_spine(k,1.248,1.32,.175,.118,"gold")
	_spine(k,1.32,1.455,.11,.028,"glass")
	k.egg(Vector3.ZERO,Vector3(.242,.242,.418),"glass")
	_spine(k,-.036,.036,.25,.25,"glow",12)
	for index in 3:
		var c:=Vector3(0,0,(index-1)*.437)
		var spin:=Vector3(.42 if index!=1 else -.59,(index-1)*.4,0.)
		k.ring(c,.371,.045,"gold" if index==1 else "metal",spin)
		# Tiny porcelain tabs turn each continuous hoop into a segmented dial.
		var turn:=Basis.from_euler(spin)
		for j in 6:
			var rotation:=turn*Basis(Vector3.BACK,j*TAU/6.)
			var ink:="paint" if j%3==0 else "hull"
			k.box(c+rotation*Vector3(.372,0,0),Vector3(.107,.131,.108),ink,rotation.get_euler())
	for side in [-1,1]:
		_facet(k,side,0.,.0,.128,"dark",[
			Vector2(.169,-1.1),Vector2(.42,-.984),Vector2(.571,-.46),Vector2(.219,-.773)])
		_facet(k,side,0.,.0,.149,"hull",[
			Vector2(.201,-1.137),Vector2(.411,-1.068),Vector2(.59,-.673),Vector2(.31,-.826)])
		_facet(k,side,0.,.0,.076,"gold",[
			Vector2(.531,-.805),Vector2(.612,-.664),Vector2(.555,-.422),Vector2(.502,-.621)])
		_facet(k,side,0.,.0,.159,"hull",[
			Vector2(.202,.742),Vector2(.466,.526),Vector2(.58,.89),Vector2(.212,1.144)])
		_facet(k,side,0.,.0,.165,"paint",[
			Vector2(.455,.553),Vector2(.57,.469),Vector2(.609,.816),Vector2(.554,.943)])
		_facet(k,side,0.,.0,.09,"dark",[
			Vector2(.232,1.065),Vector2(.447,.931),Vector2(.33,1.48),Vector2(.211,1.196)])
		k.box(Vector3(side*.26,0,-.057),Vector3(.041,.044,.96),"gold")

static func _flash(k):
	# 长空一闪. The wafer-thin, split quill has two swept enamel facets
	# either side of one continuous luminous seam and a forked end.
	_spine(k,-1.497,-.76,.009,.089,"metal",5)
	_spine(k,-.76,.54,.089,.127,"glass",5)
	_spine(k,.54,.83,.143,.157,"gold",6)
	_spine(k,.83,1.16,.158,.112,"black",6)
	_spine(k,1.16,1.227,.116,.118,"glow",6)
	_spine(k,1.227,1.328,.118,.024,"paint",6)
	for crown in [-1,1]:
		var a:=Vector3(0,.055*crown,-1.071)
		var b:=Vector3(0,.129*crown,.532)
		k.rod(a,b,.015,"glow",.043,5)
		k.rod(b,Vector3(0,.236*crown,.78),.044,"light",.018,5)
	for side in [-1,1]:
		_facet(k,side,-.022,.08,.11,"dark",[
			Vector2(.034,-1.276),Vector2(.244,-.474),Vector2(.33,.311),
			Vector2(.23,.818),Vector2(.057,.693)])
		_facet(k,side,-.025,.081,.07,"gold",[
			Vector2(.031,-1.465),Vector2(.294,-.411),Vector2(.392,.455),Vector2(.209,-.164)])
		for face in [-1,1]:
			var height:float=.042*face
			var fold:float=.36*face
			_facet(k,side,height,fold,.069,"hull",[
				Vector2(.043,-1.298),Vector2(.254,-.422),Vector2(.345,.408),
				Vector2(.129,.182),Vector2(.074,-.376)])
			_facet(k,side,height,fold,.079,"paint",[
				Vector2(.126,.067),Vector2(.345,.301),Vector2(.34,.489),Vector2(.146,.257)])
			_facet(k,side,height,fold,.072,"metal",[
				Vector2(.112,.264),Vector2(.339,.506),Vector2(.237,.832),Vector2(.136,.663)])
			# Swept split tail. Both surfaces frame an actual empty slot.
			_facet(k,side,-.019*face,.554*face,.054,"dark",[
				Vector2(.091,.612),Vector2(.242,.635),Vector2(.59,1.472),Vector2(.173,1.023)])
			_facet(k,side,-.019*face,.554*face,.063,"hull",[
				Vector2(.235,.668),Vector2(.432,.859),Vector2(.602,1.483),Vector2(.494,1.324)])
			_facet(k,side,-.019*face,.554*face,.072,"paint",[
				Vector2(.393,.998),Vector2(.49,1.098),Vector2(.575,1.384),Vector2(.517,1.305)])
			k.box(Vector3(side*.176,.134*face,.734),Vector3(.076,.091,.067),"gold")

static func _gale(k):
	# 疾风六连. Three separated, stepped feathers per side. Each has
	# a deep graphite root, broad enamel face and a tucked gold edge.
	_spine(k,-1.494,-1.218,.017,.119,"gold",6)
	_spine(k,-1.218,-.889,.119,.201,"paint")
	_spine(k,-.889,-.816,.211,.218,"glow")
	_spine(k,-.816,-.492,.223,.206,"hull")
	_spine(k,-.492,.822,.194,.168,"black")
	_spine(k,.822,1.124,.189,.164,"metal")
	_spine(k,1.124,1.261,.169,.118,"paint")
	_spine(k,1.261,1.31,.112,.096,"light",6)
	_spine(k,1.31,1.418,.096,.018,"glass",6)
	for h in [-1,1]:
		k.box(Vector3(0,.197*h,.098),Vector3(.179,.075,1.116),"metal")
		k.box(Vector3(0,.243*h,.023),Vector3(.091,.023,.933),"glass")
		for j in 3:
			k.box(Vector3(0,.265*h,-.32+.34*j),Vector3(.055,.022,.231),"glow")
	for side in [-1,1]:
		for j in 3:
			var start:=-.85+.52*j
			var reach:=.481+.057*j
			var slope:=-.385+j*.44
			var lift:=(j-1)*.036
			var angle:=Vector3(0,0,side*atan(slope))
			k.box(Vector3(.185*side,lift+.185*slope,start+.211),Vector3(.166,.157,.191),"gold",angle)
			_facet(k,side,lift,slope,.102,"dark",[
				Vector2(.134,start),Vector2(reach-.086,start+.493),
				Vector2(reach-.014,start+1.131),Vector2(.153,start+.411)])
			_facet(k,side,lift,slope,.122,"hull",[
				Vector2(.191,start+.089),Vector2(reach-.026,start+.417),
				Vector2(reach,start+1.253),Vector2(.321,start+.723)])
			_facet(k,side,lift,slope,.135,"paint",[
				Vector2(reach-.079,start+.493),Vector2(reach-.021,start+.45),
				Vector2(reach,start+1.201),Vector2(reach-.064,start+.898)])
			_facet(k,side,lift,slope,.142,"metal",[
				Vector2(.216,start+.233),Vector2(.33,start+.33),
				Vector2(reach-.094,start+.718),Vector2(.296,start+.483)])
			_facet(k,side,lift,slope,.134,"gold",[
				Vector2(.339,start+.697),Vector2(reach-.052,start+.969),
				Vector2(reach-.017,start+1.196),Vector2(.377,start+.856)])
