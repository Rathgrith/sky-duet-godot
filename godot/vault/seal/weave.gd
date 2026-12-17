extends RefCounted
## Reliefs consist of hand-shaped folds. All folds on a pin depart together.
const DAWN:=[Color("371e38"),Color("b32238"),Color("ec493b"),Color("ff854d"),Color("ffe2a2"),Color("fff8dc")]
const DUSK:=[Color("160e39"),Color("352777"),Color("536aca"),Color("6da8f4"),Color("9de9ff"),Color("fff9eb")]
var colors:Array
var tool=SurfaceTool.new()
var count:=0

func _pin(x:float,y:float,kind:=0):
	count+=1
	tool.set_uv(Vector2(x,y))
	tool.set_uv2(Vector2(fmod(count*.618034,1.),float(kind)))

func _vertex(p:Vector3,n:int):
	tool.set_color(colors[n])
	tool.add_vertex(p)

func _tri(a:Vector3,b:Vector3,c:Vector3,n:int,m:=-1,o:=-1):
	_vertex(a,n)
	_vertex(b,n if m<0 else m)
	_vertex(c,n if o<0 else o)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:int,m:=-1):
	_tri(a,b,c,n,n,m)
	_tri(a,c,d,n,m,m)

func _line(a:Vector3,b:Vector3,width:float,n:int):
	var v:=Vector3(a.y-b.y,b.x-a.x,.0).normalized()*(width*.5)
	_quad(a+v,a-v,b-v,b+v,n)

func _tile(x:float,y:float,z:float,w:float,h:float,n:int,m:=-1):
	var p:=Vector3(x-w*.5,y-h*.5,z)
	var a:=Vector3.RIGHT*w
	var b:=Vector3.UP*h
	_quad(p,p+a,p+a+b,p+b,n,m)

func _jewel(p:Vector3,w:float,h:float,n:int):
	var x:=Vector3.RIGHT*w
	var y:=Vector3.UP*h
	var f:=p+Vector3.BACK*w*.52
	_tri(p-x,p+y,f,4,5,n)
	_tri(p+y,p+x,f,5,n,n)
	_tri(p+x,p-y,f,n,1,n)
	_tri(p-y,p-x,f,1,4,n)

func _ribbon(r:float,a:float,b:float,n:int,w:float,z:float,center:=Vector3.ZERO,steps:=10):
	for i in steps:
		var d:=lerpf(a,b,float(i)/steps)
		var e:=lerpf(a,b,float(i+1)/steps)
		var q:=Vector3(cos(d),sin(d),0.)
		var s:=Vector3(cos(e),sin(e),0.)
		var p:=center+Vector3.BACK*z
		_quad(p+q*(r-w),p+q*(r+w),p+s*(r+w),p+s*(r-w),n)

func _locket(r:float,z:float,n:int):
	for i in 12:
		var a:=TAU*i/12.
		var b:=TAU*(i+1)/12.
		var c:=Vector3(0,0,z)
		var x:=Vector3(cos(a),sin(a),0.)*r
		var y:=Vector3(cos(b),sin(b),0.)*r
		_pin(x.x*.5,x.y*.5,3)
		_tri(c+x,c+y,c+Vector3.BACK*60.,0,n-2,3)
		_tri(c+x,c+y,c+(x+y)*.65+Vector3.BACK*3.,3,2,1)
		_ribbon(r+1.,a,b,4,2.,z+1.)
		_ribbon(r+19.,a+.054,b-.054,0,4.,z+4.)
		_ribbon(r+20.,a+.054,b-.054,4,2.,z+4.)
		_ribbon(r+34.,a+.09,b-.09,4,1.5,z+4.)
	# Spark in the eye of the jewel.
	_pin(.0,.03,3)
	_quad(Vector3(-37,0,z+56.),Vector3(0,-5,z+58.),Vector3(37,0,z+56.),Vector3(0,5,z+58.),5)
	_quad(Vector3(0,47,z+56.),Vector3(-8,0,z+58.),Vector3(0,-47,z+56.),Vector3(8,0,z+58.),5)

func _feather(a:Vector3,b:Vector3,w:float,hand:float,c:int):
	_pin(lerpf(a.x,b.x,.52),lerpf(a.y,b.y,.52),1)
	var rib:=a.lerp(b,.46)+Vector3.BACK*18.
	var normal:=Vector3(a.y-b.y,b.x-a.x,0.).normalized()*hand*w
	var x:=a.lerp(b,.19)-normal
	var y:=a.lerp(b,.61)+normal
	var v:=a.lerp(b,.52)-normal*.71
	var q:=a.lerp(b,.28)+normal*.81
	_tri(a,q,rib,1,c,3)
	_tri(q,y,rib,c,5,c)
	_tri(y,b,rib,5,4,c)
	_tri(a,x,rib,0,1,c)
	_tri(x,v,rib,1,c-1,c)
	_tri(v,b,rib,c-1,4,c)
	_tri(a.lerp(b,.17),rib+normal*.077,b,4,5,3)
	_tri(a.lerp(b,.17),rib-normal*.077,b,1,1,3)
	_line(y,b,2.7,5)
	_line(v,b,3.,0)
	var spot:=a.lerp(b,.68)
	var span:=b-a
	_tri(spot+span*.12,spot-normal*.38,spot+span*.02,0,2,1)
	_tri(spot+span*.12,spot+normal*.38,spot+span*.02,1,4,2)
	_tri(spot+span*.064,spot+normal*.31,spot-span*.024,1,4,3)
	_tri(spot+span*.04,spot-normal*.42,spot-span*.017,1,1,2)

func _wing(side:float,owl:bool):
	# Layered primaries around the open centre leave a clear flight path.
	for i in 9:
		var t:=float(i)/8.
		var base:=Vector3(177.,-196.,21.).lerp(Vector3(214.,169.,-8.),t)
		var tip:=Vector3(440.+188.*t,-268.+593.*t,-58.-51.*t)
		if owl:
			base=Vector3(234.,-165.+t*316.,-42.)
			tip=Vector3(322.+243.*t,-438.+462.*t,-74.-64.*t)
		else:
			base.y+=sin(t*PI)*34.
			tip.x+=79.*sin(t*PI)
		base.x*=side
		tip.x*=side
		_feather(base,tip,31.+9.*t,side,4 if i>5 and not owl else 3)
	for i in 6:
		var t:=float(i)/5.
		var base:=Vector3(187.,-97.+258.*t,21.)
		var tip:=Vector3(374.+103.*t,-154.+376.*t,.0)
		if owl:
			base=Vector3(198.,-93.+271.*t,25.)
			tip=Vector3(308.+104.*t,-261.+316.*t,-64.)
		base.x*=side
		tip.x*=side
		_feather(base,tip,44.-t*11.,side,2 if i%3!=2 else 3)

func _chimes():
	for i in 3:
		var c:float=53.-i*16.
		var y:float=-368.+i*52.
		_pin(0.,y)
		for hand in [-1.,1.]:
			var x:float=hand*c
			_tri(Vector3(0,y,22.),Vector3(x,y+c,16.),Vector3(0.,y-55.,25.),2,3,1)
			_line(Vector3(x,y+c,16.),Vector3(0.,y-55.,25.),5.,4)
		_jewel(Vector3(0.,y,26.),7.,16.,4)
	_pin(0.,-449.,2)
	_line(Vector3(0.,-388,12.),Vector3(0.,-529.,34.),4.,4)
	_jewel(Vector3(0,-480,34),21.,46.,3)
	_jewel(Vector3(0,-524,34),8.,13.,5)
	for hand in [-1.,1.]:
		for i in 4:
			var x:float=hand*(92.+i*39.)
			var height:=sqrt(458.*458.-x*x)
			_pin(x,-height,2)
			var bottom:float=-height-68.+i*9.
			_line(Vector3(x,-height+9.,5.),Vector3(x,bottom,14.),3.,4)
			_jewel(Vector3(x,bottom,14.),8.,16.,3)

func _torii():
	for hand in [-1.,1.]:
		var x:float=200.*hand
		_pin(x,-8.)
		_tile(x,0.,24.,46.,584.,0)
		_tile(x,0.,26.,39.,578.,1)
		_tile(x-5.,0.,27.,26.,572.,2,3)
		_tile(x-15.,0.,28.,4.,538.,4)
		_pin(x,-217.)
		_tile(x,-242.,31.,48.,96.,0,1)
		for y in [-280.,-272.,-207.,-195.,159.,229.,284.]:
			_tile(x,y,32.,53.,5.,4)
		_jewel(Vector3(x,-244.,34.),11.,23.,3)
		_pin(x,188.)
		_tile(x,191.,31.,60.,69.,1)
		_tile(x,191.,32.,42.,59.,3)
		_tile(x,191.,33.,35.,48.,2)
		_jewel(Vector3(x,191.,37.),12.,23.,4)
		var corner:=Vector3(286.*hand,166.,8.)
		_pin(corner.x,148.,2)
		_line(corner,corner-Vector3.UP*36.,4.,3)
		_jewel(corner-Vector3.UP*60.,10.,26.,5)
		for i in 7:
			var a:=float(i)/7.
			var b:=float(i+1)/7.
			var p:=Vector3(181.*hand*a,133.+28.*a*a,42.)
			var q:=Vector3(181.*hand*b,133.+28.*b*b,42.)
			_pin(p.x,p.y)
			_line(p,q,14.,1)
			_line(p,q,8.,4)
			_line(p.lerp(q,.15)+Vector3.UP*6.,p.lerp(q,.57)-Vector3.UP*6.,5.,3)
			if i==3 or i==5:
				var u:=p.lerp(q,.34)
				_pin(u.x,u.y-7.,2)
				for j in 3:
					var offset:=Vector3(-9.,-14.,2.)
					_line(u,u+offset,11.,5)
					_line(u+offset,u+Vector3(7,-13,2),8.,4)
					u+=Vector3(4,-16,2)
		# Wide flaring roof with a bright lower rim.
		for i in 10:
			var a:=float(i)/10.
			var b:=float(i+1)/10.
			var p:=Vector3(352.*hand*a,260.+pow(a,3.)*62.,38.)
			var q:=Vector3(352.*hand*b,260.+pow(b,3.)*62.,38.)
			_pin(p.x,p.y)
			for row in [[-11.,40.,0],[.0,18.,2],[12.,6.,3],[17.,24.,0],[39.,5.,4],[-24.,4.,4]]:
				var shift:Vector3=Vector3.UP*row[0]
				_quad(p+shift,q+shift,q+shift+Vector3.UP*row[1],p+shift+Vector3.UP*row[1],row[2])
		_pin(145.*hand,198.)
		_tile(145.*hand,193.,41.,290.,36.,0)
		_tile(145.*hand,193.,42.,290.,27.,1,2)
		_tile(145.*hand,207.,43.,290.,5.,3)
		_tile(271.*hand,192.,43.,9.,32.,4)
		_jewel(Vector3(x,192,44),11.,22.,5)
	_pin(0.,225.)
	_tile(0.,228.,43.,71.,113.,0)
	_tile(0.,228.,44.,57.,101.,3)
	_tile(0.,228.,45.,46.,92.,0)
	_jewel(Vector3(0.,228.,46.),16.,33.,4)
	_pin(0.,381.,4)
	for i in 34:
		var a:=float(i)*PI/34.
		var b:=float(i+1)*PI/34.
		var origin:=Vector3(0.,321.,-42.)
		_tri(origin,origin+Vector3(cos(a),sin(a),0.)*116.,origin+Vector3(cos(b),sin(b),0.)*116.,2,4,3)
	_ribbon(116.,0.,PI,5,3.5,-40.,Vector3(0.,321.,0.),34)
	for i in 4:_tile(.0,339.+i*15.,-34.,224.-10.*i,5.+i*.69,2)

func _owl():
	for hand in [-1.,1.]:
		for j in 3:
			var base:=Vector3(hand*(55.+45.*j),202.-25.*j,8.)
			var tip:=Vector3(hand*(272.+77.*j),420.-68.*j,18.)
			_feather(base,tip,89.-7.*j,hand,4 if j==1 else 3)
		var eye:=Vector3(149.*hand,211.,37.)
		_pin(eye.x,eye.y)
		_ribbon(53.,0.,TAU,0,53.,37.,Vector3(eye.x,eye.y,0.),36)
		_ribbon(78.,0.,TAU,3,3.1,39.,Vector3(eye.x,eye.y,0.),36)
		_ribbon(63.,0.,TAU,2,12.,40.,Vector3(eye.x,eye.y,0.),36)
		_ribbon(39.,0.,TAU,4,10.,41.,Vector3(eye.x,eye.y,0.),36)
		_ribbon(29.,0.,TAU,5,4.,41.,Vector3(eye.x,eye.y,0.),36)
		_jewel(eye,9.,31.,3)
		var brow:=Vector3(4.*hand,193.,42.)
		_quad(brow,brow+Vector3(80.*hand,12.,0.),brow+Vector3(335.*hand,135.,-5.),brow+Vector3(59.*hand,48.,0.),1,3)
		_line(brow,brow+Vector3(335.*hand,135.,-5.),7.,5)
		_line(brow,brow+Vector3(109.*hand,19.,0.),7.,4)
		_pin(0.,167.)
		_tri(Vector3(0.,154.,44.),Vector3(31.*hand,206.,35.),Vector3(0.,227.,44.),2,3,5)
	_pin(0.,365.,4)
	for i in 42:
		var a:=PI+PI*i/42.
		var b:=PI+PI*(i+1)/42.
		var p:=Vector3(cos(a),sin(a),0.)
		var q:=Vector3(cos(b),sin(b),0.)
		var o:=Vector3(0.,401.,13.)
		_quad(o+p*132.,o+q*132.,o+q*Vector3(132.,84.,1.),o+p*Vector3(132.,84.,1.),3,5)
	_ribbon(132.,PI,TAU,4,3.,17.,Vector3(0.,401.,0.),42)
	_jewel(Vector3(0.,393.,12.),28.,58.,3)
	for i in 13:
		var x:=float(i)-6.
		var a:=PI*.5+x*PI/12.
		var p:=Vector3(cos(a),sin(a),0.)*458.
		_pin(p.x,p.y)
		_ribbon(22.,0.,TAU,0,22.,9.,p,23)
		_ribbon(37.,0.,TAU,4,2.45,10.,p,23)
		for j in 14:
			var a0:=PI*j/14.
			var a1:=PI*(j+1)/14.
			var left:=1. if x<0. else -1.
			var phase:=cos(x*PI/6.)
			var k:=p+Vector3.BACK*12.
			var u:=Vector3(cos(a0),sin(a0),0.)*26.
			var v:=Vector3(cos(a1),sin(a1),0.)*26.
			_quad(k+Vector3(left*u.y,u.x,0.),k+Vector3(left*v.y,v.x,0.),k+Vector3(-left*v.y*phase,v.x,0.),k+Vector3(-left*u.y*phase,u.x,0.),5,3)

func build(side:int)->ArrayMesh:
	colors=DUSK if side else DAWN
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var a:=i*TAU/24.
		var v:=Vector3(cos(a),sin(a),0.)
		_pin(v.x*435.,v.y*435.)
		_ribbon(432.,a+.061,a+.205,1,13.,0.)
		_ribbon(432.,a+.061,a+.205,3,5.,2.)
		if not side or v.y<.0:
			_jewel(v*433.,12.,24.,4)
	# Curled auspicious clouds against the foothills of the arch, or paired stars.
	for s in [-1.,1.]:
		for i in 3:
			var x:float=s*(97.+81.*i)
			var y:float=-306.+25.*i-44.*(i%2)
			_pin(x,y)
			if side:
				_jewel(Vector3(x,y,33.),11.,26.,5)
				_line(Vector3(x-21.,y,34.),Vector3(x+21.,y,34.),4.,4)
				if i:
					var origin:=Vector3(x-s*81.,-306.+25.*(i-1)-44.*((i-1)%2),32.)
					_line(origin,Vector3(x,y,32.),2.,3)
			else:
				_line(Vector3(x-s*54.,y-25.,23.),Vector3(x+67.*s,y-25.,23.),5.,3)
				_line(Vector3(x-s*39.,y-35.,24.),Vector3(x+54.*s,y-35.,24.),2.,4)
				_ribbon(26.,-.51,PI*.98,3,2.95,25.,Vector3(x,y,0.),23)
				_ribbon(16.,-1.14,PI*1.33,4,1.9,25.,Vector3(x,y,0.),18)
				_ribbon(17.,-.42,PI*.91,4,2.,26.,Vector3(x-34.,y-11.,0.),14)
				_ribbon(19.,-.48,PI*.84,3,2.,26.,Vector3(x+41.,y-9.,0.),14)
	for hand in [-1.,1.]:_wing(hand,side!=0)
	_chimes()
	if side:_owl()
	else:_torii()
	_locket(66.,48.,4)
	return tool.commit()
