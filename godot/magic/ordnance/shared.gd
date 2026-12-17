extends RefCounted
## Six folded spell housings. All dimensions are in the local frame of
## the equipment preview. The lower and aft faces carry the identifying
## motifs as these are also the faces visible from the chase camera.
static func build(k,mode:int):
	match mode:
		1:_familiar(k)
		2:_prism(k)
		3:_fan(k)
		4:_clock(k)
		5:_lattice(k)
		6:_blossom(k)
		_:return
	# Identical mounting shoes tie the six designs into the same set.
	for z in [-.48,.48]:
		k.box(Vector3(0,.226,z),Vector3(.135,.31,.17),"dark")
		k.box(Vector3(0,.381,z),Vector3(.236,.073,.24),"metal")
		k.box(Vector3(0,.422,z),Vector3(.147,.039,.164),"black")

static func _rad(a:float)->Vector3:
	return Vector3(cos(a),sin(a),0.)

# Radial profile in (radius, longitudinal station) coordinates.
static func _vane(k,a:float,profile:Array,width:float,mat:String,offset:=0.):
	var pts:=[]
	var axis:=_rad(a)
	var tangent:=Vector3(-axis.y,axis.x,0.)
	for q in profile:pts.append(axis*q.x+Vector3.BACK*q.y+tangent*offset)
	k.plate(pts,width,mat)

# A faceted collar joins two cross sections of one bent petal.
static func _scale(k,a:float,lo:Vector3,hi:Vector3,w:float,mat:String):
	var axis:=_rad(a)
	var edge:=Vector3(-axis.y,axis.x,0.)
	var base:=axis*lo.x+Vector3.BACK*lo.z
	var tip:=axis*hi.x+Vector3.BACK*hi.z
	k.plate([base-edge*lo.y,base+edge*lo.y,tip+edge*hi.y,tip-edge*hi.y],w,mat)

static func _axis(k,z:float,end:float,r:float,r2:float,mat:String,sides:=10):
	k.rod(Vector3(0,0,z),Vector3(0,0,end),r,mat,r2,sides)

static func _familiar(k):
	# Six individually nested diamond familiars. The middle two project
	# beyond the shorter pairs like the pinions of a folded wing.
	_axis(k,-1.46,-.68,.038,.202,"hull",6)
	_axis(k,-.68,1.11,.202,.169,"dark",6)
	_axis(k,1.11,1.46,.181,.085,"metal",6)
	_axis(k,1.46,1.49,.065,.049,"glow",6)
	for side in 2:
		var a:=PI*side
		_vane(k,a,[Vector2(.05,-1.12),Vector2(.409,-.56),Vector2(.456,.48),Vector2(.13,.91)],.085,"metal")
		for i in 3:
			var s:=side*3+i
			var center:=Vector3((1.-2.*side)*(.388 if i==1 else .212),(i-1)*.228,0.)
			var angle:=atan2(center.y,center.x)
			var v:=_rad(angle)
			var start:float=[-1.13,-.88,-1.13][i]
			var tail:float=[1.17,1.427,1.17][i]
			var z0:=center+Vector3.BACK*start
			var z1:=center+Vector3.BACK*tail
			k.rod(center*.19+Vector3.FORWARD*.49,center+Vector3.FORWARD*.36,.067,"black",.112,6)
			k.rod(center*.19+Vector3.BACK*.31,center+Vector3.BACK*.44,.064,"metal",.108,6)
			k.rod(z0,center+Vector3.FORWARD*.48,.018,"paint",.122,4)
			k.rod(center+Vector3.FORWARD*.48,center+Vector3.BACK*.59,.126,"hull",.149,6)
			k.rod(center+Vector3.BACK*.59,z1-Vector3.BACK*.11,.148,"dark",.101,6)
			k.rod(z1-Vector3.BACK*.11,z1,.111,"metal",.081,6)
			k.rod(z1,z1+Vector3.BACK*.031,.063,"glow",.032,6)
			var root:=center.length()
			_vane(k,angle,[Vector2(root+.069,-.86),Vector2(root+.161,-.23),
				Vector2(root+.195,.81),Vector2(root+.082,.44)],.061,"paint")
			k.rod(center+v*.164+Vector3.FORWARD*.164,center+v*.19+Vector3.BACK*.604,.014,"glow",.008,5)
			for j in 1+(s%3):
				var mark:=center+v*.111+Vector3.BACK*(.772+j*.081)
				k.rod(mark-v*.013,mark+v*.024,.024,"gold",.021,5)

static func _prism(k):
	# Four diagonal ceramic buttresses frame a suspended amber crystal.
	# The square-on-square facets repeat the fourfold pattern in flight.
	_axis(k,-1.483,-.68,.017,.287,"paint",4)
	_axis(k,-.68,.01,.287,.119,"glass",4)
	_axis(k,.01,.386,.119,.29,"gold",4)
	_axis(k,.386,.87,.29,.173,"dark",8)
	_axis(k,.87,1.46,.173,.019,"glow",4)
	for i in 4:
		var a:=PI*(.25+.5*i)
		var v:=_rad(a)
		var b:=_rad(a+PI*.5)
		var aa:=Vector3(.23,.086,-1.19)
		var bb:=Vector3(.43,.108,-.326)
		var cc:=Vector3(.334,.101,.71)
		var dd:=Vector3(.179,.052,1.414)
		_scale(k,a,aa,bb,.075,"hull")
		_scale(k,a,bb,cc,.091,"paint")
		_scale(k,a,cc,dd,.061,"metal")
		_scale(k,a,Vector3(.469,.029,-.352),Vector3(.382,.049,.683),.015,"gold")
		var elbow:=v*.433+Vector3.FORWARD*.326
		k.rod(elbow,v*.157+Vector3.FORWARD*.593,.036,"dark",.076,5)
		k.rod(v*.336+Vector3.BACK*.69,v*.143+Vector3.BACK*.54,.057,"dark",.078,5)
		for s in [-1.,1.]:
			var edge:Vector3=b*s*.086
			k.rod(v*.25+edge+Vector3.FORWARD*1.1,elbow+edge,.016,"gold",.019,5)
			k.rod(elbow+edge,v*.336+edge+Vector3.BACK*.69,.015,"glow",.009,5)
		k.rod(v*.329+Vector3.BACK*.68,b*.329+Vector3.BACK*.68,.023,"metal",.023,5)
	for a in [0.,PI]:
		_vane(k,a,[Vector2(.197,-.31),Vector2(.577,.174),Vector2(.28,.69)],.079,"gold")
		_vane(k,a,[Vector2(.233,-.15),Vector2(.496,.196),Vector2(.252,.52)],.09,"glass")
		k.egg(_rad(a)*.437+Vector3.BACK*.18,Vector3(.053,.064,.124),"paint")

static func _fan(k):
	# Seven mirrored leaves sit on the outside of an open orrery. Each
	# leaf has a dark enamel recess, a silver face and a gilt perimeter.
	_axis(k,-1.472,-.85,.043,.186,"hull")
	_axis(k,-.85,.91,.184,.125,"dark")
	_axis(k,.91,1.464,.135,.041,"paint")
	for z in [-.737,.746]:
		k.ring(Vector3.BACK*z,.292,.046,"metal")
		k.ring(Vector3.BACK*(z+.065),.273,.016,"glow")
		_axis(k,z-.054,z+.05,.222,.222,"gold")
	for i in 7:
		var a:float=TAU*i/7.-.5*PI
		var v:=_rad(a)
		var b:=_rad(a+PI*.5)
		var z:=.237*cos(a*3.)
		var high:=Vector3(.35,.127,z)
		var low:=Vector3(.299,.06,-.827)
		var end:=Vector3(.289,.053,.862)
		_scale(k,a,low,high,.044,"dark")
		_scale(k,a,high,end,.043,"paint")
		# A swept tooth on each of the seven vanes gives the spreading fan
		# its leading edge while preserving clearance under the wings.
		k.plate([v*.314+Vector3.FORWARD*.72,v*.412+b*.086+Vector3.FORWARD*.53,v*.387+b*.018+Vector3.FORWARD*.21],.017,"hull")
		k.rod(v*.314+Vector3.FORWARD*.72,v*.412+b*.086+Vector3.FORWARD*.53,.012,"glow",.006,5)
		var center:=v*.374+Vector3.BACK*z
		k.plate([center-Vector3.BACK*.387,center+b*.118-Vector3.BACK*.036,
			center+Vector3.BACK*.381,center-b*.118-Vector3.BACK*.036],.031,"gold")
		center+=v*.023
		k.plate([center-Vector3.BACK*.295,center+b*.095-Vector3.BACK*.031,
			center+Vector3.BACK*.296,center-b*.095-Vector3.BACK*.031],.017,"glass")
		k.rod(center+v*.013-Vector3.BACK*.198,center+v*.013+Vector3.BACK*.125,.012,"light",.008,5)
		k.rod(v*.286+Vector3.BACK*.748,v*.105+Vector3.BACK*1.263,.035,"hull",.017,6)
		k.rod(v*.286-Vector3.BACK*.744,v*.105-Vector3.BACK*1.272,.031,"hull",.019,6)
		k.rod(v*.137+Vector3.BACK*.705,v*.282+Vector3.BACK*.746,.027,"gold",.042,6)
		k.rod(v*.188-Vector3.BACK*.682,v*.282-Vector3.BACK*.738,.031,"gold",.041,6)

static func _clock(k):
	# A two-sided chronometer marks the waist of the hourglass. The
	# branched white vanes make the snowflake visible in profile too.
	_axis(k,-1.47,-.941,.055,.251,"glass",6)
	_axis(k,-.941,-.294,.257,.084,"paint",6)
	_axis(k,.294,.941,.084,.251,"paint",6)
	_axis(k,.941,1.474,.251,.042,"hull",6)
	for z in [-.96,.96]:
		_axis(k,z-.063,z+.063,.294,.294,"metal",12)
		k.ring(Vector3.BACK*z,.294,.023,"glow")
	for i in 6:
		var a:=i*TAU/6.
		var v:=_rad(a)
		var edge:=_rad(a+PI*.5)
		k.rod(v*.277+Vector3.FORWARD*.966,v*.277+Vector3.BACK*.966,.031,"hull",.031,5)
		for w in 4:
			var q:=v*.309+Vector3.BACK*(.22+.161*w)
			k.rod(q-Vector3.BACK*.047,q+Vector3.BACK*.063,.041,"glow" if w%2 else "glass",.016,5)
		var r:=.561 if i%3==0 else .418
		var p:=v*r
		k.rod(v*.205,p,.071,"paint",.022,6)
		for s in [-1.,1.]:
			var tip:Vector3=p*.93+edge*s*.111
			k.rod(p*.675,tip,.033,"hull",.018,4)
		_vane(k,a,[Vector2(.209,.79),Vector2(.399,1.184),Vector2(.234,1.351)],.052,"hull")
	k.rod(Vector3.UP*.234,Vector3.DOWN*.234,.35,"dark",.35,12)
	for sign_ in [-1.,1.]:
		var normal:Vector3=Vector3.UP*sign_
		var center:=normal*.246
		k.rod(center-normal*.027,center+normal*.014,.327,"glass",.327,12)
		k.ring(center,.314,.034,"hull",Vector3(PI*.5,0,0))
		for i in 12:
			var a:=i*TAU/12.
			var point:=center+normal*.021+Vector3(sin(a),0.,cos(a))*.254
			k.box(point,Vector3(.025,.024,.074 if i%3==0 else .039),"glow" if i%3==0 else "metal",Vector3(0.,a,0.))
		var pivot:=center+normal*.042
		k.rod(pivot,pivot+Vector3(.162,0,-.138),.022,"gold",.009,5)
		k.rod(pivot,pivot+Vector3(-.109,0,-.061),.025,"light",.014,5)
		k.rod(pivot-normal*.026,pivot+normal*.028,.049,"gold",.028,8)

static func _lattice(k):
	# Open fork with a zigzag inlay and two braids of conductive filigree.
	_axis(k,-.413,.168,.031,.21,"glass",6)
	_axis(k,.168,.754,.223,.257,"dark",8)
	_axis(k,.754,1.33,.257,.104,"hull",8)
	for side in 2:
		var a:=side*PI
		var v:=_rad(a)
		var line:=v*.33
		k.rod(line+Vector3.BACK*1.471,line+Vector3.BACK*.938,.093,"metal",.171,8)
		k.rod(line+Vector3.BACK*1.476,line+Vector3.BACK*1.496,.069,"glow",.051,8)
		k.rod(line+Vector3.BACK*.938,line+Vector3.BACK*.225,.176,"paint",.103,8)
		k.rod(line+Vector3.BACK*.249,line-Vector3.BACK*1.13,.105,"dark",.067,6)
		k.rod(line-Vector3.BACK*1.13,line-Vector3.BACK*1.477,.078,"gold",.017,6)
		_vane(k,a,[Vector2(.295,-1.425),Vector2(.568,-.617),Vector2(.357,-.351)],.096,"hull")
		_vane(k,a,[Vector2(.211,-.782),Vector2(.551,-.301),Vector2(.311,.656)],.101,"metal")
		_vane(k,a,[Vector2(.29,-.624),Vector2(.518,-.308),Vector2(.312,.459)],.127,"paint")
		for y in [-.076,.076]:
			var low:Vector3=Vector3.UP*y
			k.rod(low+v*.321-Vector3.BACK*1.218,low+v*.469-Vector3.BACK*.668,.02,"glow",.012,5)
			k.rod(low+v*.469-Vector3.BACK*.668,low+v*.295-Vector3.BACK*.796,.018,"glow",.012,5)
			k.rod(low+v*.295-Vector3.BACK*.796,low+v*.49-Vector3.BACK*.32,.018,"glow",.012,5)
		for j in 5:
			var z:=.309+j*.123
			k.ring(line+Vector3.BACK*z,.141+j*.013,.019,"gold" if j%2==0 else "black")
		k.rod(line+Vector3.BACK*.924,v*.05+Vector3.BACK*1.15,.112,"metal",.097,6)
	for y in [-.18,.18]:
		var sign_y:=signf(y)
		for j in 4:
			var point:=Vector3(0,y,.177+j*.189)
			k.box(point+Vector3.UP*sign_y*.085,Vector3(.46,.142,.088),"metal")
			k.box(point+Vector3.UP*sign_y*.164,Vector3(.324,.025,.049),"black")
		k.box(Vector3(0.,y*1.36,.962),Vector3(.123,.131,.31),"warning")

static func _blossom(k):
	# Two offset whorls cup a gold calyx. Alternating blade angles and
	# tapered tips leave visible gaps between the five folded petals.
	_axis(k,-1.485,-.851,.023,.143,"gold",6)
	_axis(k,-.851,.284,.143,.098,"paint",8)
	_axis(k,.284,1.199,.098,.139,"dark",8)
	_axis(k,1.199,1.368,.144,.073,"gold",10)
	k.egg(Vector3(0,0,1.36),Vector3(.097,.097,.105),"glow")
	for j in 2:
		for i in 5:
			var a:=TAU*(i+.5*j)/5.+PI*.5
			var axis:=_rad(a)
			var tangent:=_rad(a+PI*.5)
			var low:=Vector3(.118,.027,-1.24+j*.429)
			var fold:=Vector3(.296-j*.104,.121-j*.049,-.676+j*.486)
			var shoulder:=Vector3(.359-j*.108,.177-j*.064,.442+j*.21)
			var flare:=Vector3(.332-j*.11,.141-j*.051,.973+j*.031)
			var tip:=Vector3(.193+j*.112,.011,1.388-j*.165)
			_scale(k,a,low,fold,.046,"hull" if not j else "gold")
			_scale(k,a,fold,shoulder,.043,"paint" if not j else "glass")
			_scale(k,a,shoulder,flare,.051,"hull" if not j else "paint")
			_scale(k,a,flare,tip,.038,"paint" if not j else "gold")
			var joint:=axis*shoulder.x+Vector3.BACK*shoulder.z
			var heel:=axis*fold.x+Vector3.BACK*fold.z
			k.rod(heel,joint,.041,"hull" if not j else "glow",.024,5)
			k.rod(joint,axis*.083+Vector3.BACK*.37,.043,"dark",.069,5)
			if j:continue
			k.rod(heel+axis*.037,joint+axis*.024,.017,"glow",.009,5)
			for s in [-1.,1.]:
				var edge:Vector3=joint+tangent*shoulder.y*s
				var peak:Vector3=axis*flare.x+Vector3.BACK*flare.z+tangent*flare.y*s
				k.rod(edge,peak,.013,"gold",.011,4)
				k.rod(peak,axis*tip.x+Vector3.BACK*tip.z,.011,"gold",.006,4)
			var gem:=joint+axis*.041
			k.rod(gem-Vector3.BACK*.092,gem,.016,"gold",.042,5)
			k.rod(gem,gem+Vector3.BACK*.12,.043,"glass",.007,5)
