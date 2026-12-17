extends RefCounted
## A non-solid astronomical dial in the local XY plane. Each ring and hand
## shares one surface. UV.x is the enamel, UV.y the shaft it turns with.
enum {IRON,BRONZE,GILT,BONE,GLASS,EMBER,CHARGE,EDGE,SHADOW,PROGRESS}
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var data:=PackedVector2Array()
var order:=PackedInt32Array()
var rotor:=.0

func _side(p:Array,finish:int):
	var first:=points.size()
	var a:Vector3=p[0]
	var b:Vector3=p[1]
	var c:Vector3=p[2]
	var n:=(b-a).cross(c-a).normalized()
	for v in p:
		points.append(v)
		normals.append(n)
		data.append(Vector2(finish,rotor))
	for i in range(1,p.size()-1):
		order.append(first)
		order.append(first+i+1)
		order.append(first+i)

func _slab(p:Array,half:float,m:int):
	var top:=[]
	var bottom:=[]
	for xy:Vector2 in p:
		top.append(Vector3(xy.x,xy.y,half))
		bottom.append(Vector3(xy.x,xy.y,-half))
	_side(top,m)
	for i in p.size():
		var j:=(i+1)%p.size()
		_side([top[i],bottom[i],bottom[j],top[j]],m)
	bottom.reverse()
	_side(bottom,m)

func _piece(a:float,profile:Array,h:float,m:int):
	var radial:=Vector2.from_angle(a)
	var side:=radial.orthogonal()
	var path:=[]
	for p:Vector2 in profile:
		path.append(radial*p.x+side*p.y)
	_slab(path,h,m)

func _span(a:float,r:float,out:float,wa:float,wb:float,h:float,m:int):
	_piece(a,[Vector2(r,-wa),Vector2(out,-wb),Vector2(out,wb),Vector2(r,wa)],h,m)

func _arc(r:float,out:float,start:float,stop:float,h:float,m:int,n:int):
	# Side walls only at the terminal cuts, not between every division.
	var prev:=[]
	for i in n+1:
		var axis:=Vector2.from_angle(lerpf(start,stop,float(i)/n))
		var up:=Vector3.BACK*h
		var a:=Vector3(axis.x,axis.y,0.)*r
		var b:=Vector3(axis.x,axis.y,0.)*out
		var now:=[a+up,b+up,b-up,a-up]
		if i==0:_side(now,m)
		else:
			for j in 4:
				var k:=(j+1)%4
				_side([prev[j],prev[k],now[k],now[j]],m)
		if i==n:
			now.reverse()
			_side(now,m)
		prev=now

func _diamond(a:float,r:float,w:float,h:float,z:float,m:int):
	_piece(a,[Vector2(r-h,0.),Vector2(r,-w),Vector2(r+h,0.),Vector2(r,w)],z,m)

func _mesh()->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=data
	a[Mesh.ARRAY_INDEX]=order
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func gate()->ArrayMesh:
	# Deep azure stone behind the narrow copper ribs.
	for i in 12:
		var a:=TAU*i/12.
		_arc(454.,494.,a-.234,a+.234,29.,IRON,5)
		_arc(454.,461.,a-.228,a+.228,33.,GILT,5)
		_arc(482.,494.,a-.231,a+.231,34.,BRONZE,5)
		_arc(466.,472.,a-.215,a+.215,31.,EMBER,5)
		for sign_ in [-1,1]:
			_span(a+.22*sign_,444.,512.,4.,7.,38.,GILT)
			_span(a+.166*sign_,459.,487.,4.,3.,36.,BONE)
		_span(a,441.,517.,27.,18.,39.,BRONZE)
		_span(a,449.,511.,21.,14.,44.,SHADOW)
		_diamond(a,482.,14.,25.,46.,GILT)
		_diamond(a,482.,7.,17.,48.,GLASS)
	# Four compass points pierce the broken outer rim. Give the top
	# point a split crown so the horizon remains apparent in a bank.
	for i in 4:
		var a:=PI*.5*i
		for sign_ in [-1,1]:
			var u:float=a+.132*sign_
			_span(u,483.,545.,22.,17.,22.,IRON)
			_span(u,524.,589.,17.,3.,26.,GILT)
			_span(u,506.,574.,9.,2.,28.,BONE)
			_span(u,485.,527.,6.,7.,31.,EMBER)
		_diamond(a,524.,49.,104.,51.,IRON)
		_diamond(a,525.,41.,96.,54.,GILT)
		_diamond(a,530.,32.,78.,57.,SHADOW)
		_diamond(a,544.,20.,51.,59.,CHARGE)
		_diamond(a,548.,9.,34.,61.,BONE)
		_diamond(a,526.,10.,11.,64.,GLASS)
		_diamond(a,526.,6.,7.,66.,EMBER)
		for j in 3:
			_span(a,461.+j*12.,466.+j*12.,7.+j*2.,8.+j*2.,58.,GILT)
		if i==1:
			_span(a-.067,549.,643.,9.,2.,42.,GILT)
			_span(a+.067,549.,643.,9.,2.,42.,GILT)
	# Graduated dial. Each section lights when its share of the path
	# has been completed. The player always sees open sky through it.
	for i in 48:
		var a:=TAU*i/48.+PI*.5
		_arc(412.,442.,a+.008,a+.122,14.,SHADOW,2)
		_arc(414.,424.,a+.013,a+.117,17.,CHARGE,2)
		_span(a+.065,424.,440.,4.7 if i%4==0 else 2.6,2.6,19.,BONE if i%4==0 else BRONZE)
	# The exposed outer register is separate from the hot rim. A dark
	# backing isolates the short scarlet bars even against the sun.
	for i in 36:
		var a:=TAU*i/36.
		_arc(557.,578.,a+.009,a+.165,6.,SHADOW,2)
		_arc(561.,574.,a+.019,a+.155,9.,PROGRESS,2)
		if i%3==0:_span(a,551.,581.,3.5,4.3,11.,GILT)
	# Clockwork shutter. Twin vanes at the ends of each bronze crescent.
	rotor=1.
	for i in 6:
		var a:=TAU*i/6.
		_arc(516.,531.,a-.391,a+.391,13.,GILT,9)
		_arc(530.,546.,a-.348,a+.35,17.,IRON,8)
		_arc(546.,552.,a-.32,a+.32,14.,BONE,8)
		_arc(534.,539.,a-.285,a+.285,19.,EDGE,7)
		_diamond(a+.427,529.,31.,18.,17.,GLASS)
		for j in 6:
			var b:=a-.31+j*.113
			_span(b,531.,558.,4.,6.,21.,BRONZE)
	rotor=2.
	for i in 3:
		var a:=TAU*i/3.
		_arc(391.,399.,a-.685,a+.685,9.,EDGE,16)
		_arc(400.,407.,a-.43,a+.43,12.,BRONZE,10)
		_diamond(a,407.,43.,16.,17.,BONE)
		_diamond(a,408.,26.,9.,21.,GLASS)
	# An outer epicycle carries two floating hour markers.
	rotor=3.
	for i in 2:
		var a:=PI*i
		_arc(584.,589.,a-.54,a+.96,6.,BRONZE,17)
		_arc(594.,596.,a-.415,a+.61,5.,EDGE,11)
		_diamond(a,587.,51.,27.,14.,GILT)
		_diamond(a,587.,39.,21.,19.,SHADOW)
		_diamond(a,587.,23.,14.,22.,EMBER)
	var result:=_mesh()
	result.custom_aabb=AABB(Vector3(-660,-660,-80),Vector3(1320,1320,160))
	return result

func jewel()->ArrayMesh:
	# Two faceted pointed halves, eight alternating cuts and a thin inset
	# of mirror-dark glass at the equator. The facets throw moving glints.
	for i in 8:
		var a:=TAU*i/8.
		var b:=TAU*(i+1)/8.
		var p:=Vector3(cos(a),0,sin(a))
		var q:=Vector3(cos(b),0,sin(b))
		for sign_ in [-1,1]:
			var up:Vector3=Vector3.UP*sign_
			var tip:=up*1.62
			var hp:=p*.86+up*.29
			var hq:=q*.86+up*.29
			_side([tip,hp,hq],GILT if (i+sign_)%2 else BRONZE)
			_side([hp,p+up*.071,q+up*.071,hq],GLASS if i%2 else BONE)
			_side([p+up*.071,p,q,q+up*.071],EMBER)
			var s0:=p*.57+up*.78
			var s1:=q*.57+up*.78
			_side([hp*1.004,hq*1.004,s1,s0],EDGE if i%3 else BONE)
	return _mesh()
