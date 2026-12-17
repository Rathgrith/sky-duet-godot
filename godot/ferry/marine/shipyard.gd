extends RefCounted
## One opaque mesh per hull or lighthouse. UV carries finish and section ID.
## Local axes are x starboard, y above water and z towards the stern.
enum { SNOW, STEEL, INK, BLUE, TRIM, OAK, GLASS, CABIN, ROPE, HOT, RED, ORANGE, BEACON, LENS, BAND, MARK, GREEN, WHITE, FROST }
var xyz:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var order:=PackedInt32Array()

func mesh()->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=xyz
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_INDEX]=order
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return result

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,m:int):
	var j:=xyz.size()
	var normal:=(b-a).cross(d-a).normalized()
	for point in [a,b,c,d]:
		xyz.append(point)
		normals.append(normal)
		uv.append(Vector2(m,j))
	order.append_array(PackedInt32Array([j,j+1,j+2,j,j+2,j+3]))

func join_rings(a:Array,b:Array,m:int,cap:=false):
	var count:=a.size()
	for i in count:
		var next:=(i+1)%count
		quad(a[i],a[next],b[next],b[i],m)
	if cap:
		for i in range(1,count-1,2):
			var last:=mini(i+2,count-1)
			quad(b[0],b[i],b[i+1],b[last],m)
			quad(a[0],a[i],a[i+1],a[last],m)

func bar(p:Vector3,end:Vector3,w:float,m:int,h:=.0):
	var axis:=(end-p).normalized()
	var side:=axis.cross(Vector3.UP if absf(axis.y)<.99 else Vector3.FORWARD).normalized()
	var up:=side.cross(axis)*(.5*(h if h>0. else w))
	side*=w*.5
	join_rings([p-side-up,p+side-up,p+side+up,p-side+up],
		[end-side-up,end+side-up,end+side+up,end-side+up],m,true)

func box(x:float,y:float,z:float,w:float,h:float,d:float,m:int):
	var p:=Vector3(x,y,z)
	bar(p+Vector3.FORWARD*d*.5,p+Vector3.BACK*d*.5,w,m,h)

func ring(p:Vector3,r:float,segments:int,aspect:float)->Array:
	var points:=[]
	for i in segments:
		var t:=TAU*i/segments
		points.append(p+Vector3(sin(t)*r,0,cos(t)*r*aspect))
	return points

func roundel(y0:float,y1:float,r0:float,r1:float,m:int,p:=Vector3.ZERO,n:=20,aspect:=1.,sweep:=0.):
	join_rings(ring(p+Vector3.UP*y0,r0,n,aspect),
		ring(p+Vector3(0,y1,sweep),r1,n,aspect),m,true)

func deck(z0:float,z1:float,w:float,y:float,end:=3.)->Array:
	var e:=minf(end,w*.39)
	return [Vector3(-w+e,y,z0),Vector3(w-e,y,z0),Vector3(w,y,z0+e),
		Vector3(w,y,z1-e),Vector3(w-e,y,z1),Vector3(-w+e,y,z1),
		Vector3(-w,y,z1-e),Vector3(-w,y,z0+e)]

func tier(z0:float,z1:float,w:float,y0:float,y1:float,m:int,end:=3.):
	join_rings(deck(z0,z1,w,y0,end),deck(z0,z1,w,y1,end),m,true)

func lines(y:float,scale:float)->Array:
	var stations:=[Vector2(.34,-105),Vector2(8,-94),Vector2(13,-84),Vector2(18.7,-64),
		Vector2(20,-49),Vector2(20,74),Vector2(19,90),Vector2(15,99),Vector2(10,101)]
	var points:=[]
	for sign_ in [-1,1]:
		if sign_==1:stations.reverse()
		for s:Vector2 in stations:
			var sheer:=pow(maxf(0.,(-s.y-52.)/53.),2)
			points.append(Vector3(s.x*sign_*scale,y+2.55*sheer,s.y*(.65+.35*scale)))
	return points

func number(center:Vector3,across:Vector3,up:Vector3,unit:int,m:int):
	# Rounded-corner stencil numerals, modelled so no fonts are needed.
	var digits:=[[0,1,2,3,4,5],[1,2],[0,1,6,4,3],[0,1,6,2,3]]
	for digit in 2:
		var p:=center+across*(digit-.5)*.78
		for i in digits[unit if digit else 0]:
			var a:Vector3
			var b:Vector3
			if i in [0,3,6]:
				var mid:=p+up*(.45 if i==0 else -.45 if i==3 else .0)
				a=mid-across*.245
				b=mid+across*.245
			else:
				var mid:=p+across*(.24 if i<3 else -.24)+up*(.225 if i in [1,5] else -.225)
				a=mid-up*.222
				b=mid+up*.222
			bar(a,b,up.length()*.125,m)

func catwalk(points:Array,posts:float,h:float,m:=SNOW):
	# Deliberately disconnected at the head of the stairs.
	for i in range(1,points.size()):
		var a:Vector3=points[i-1]
		var b:Vector3=points[i]
		var upright:=Vector3.UP*h
		bar(a+upright,b+upright,.18,m)
		var count:=ceili(a.distance_to(b)/posts)
		for j in count:
			var p:=a.lerp(b,float(j)/count)
			bar(p,p+upright,.15,STEEL)

func passenger(id:int)->ArrayMesh:
	var lower:=lines(-9.,.68)
	for row in [[-2.,.92,RED],[1.,.965,RED],[2.,.97,TRIM],[5.,.98,INK],
		[6.3,.985,GLASS],[12.,1.,BLUE],[12.55,1.,ROPE],[13.75,1.,TRIM],[14.,1.,SNOW]]:
		var high:=lines(row[0],row[1])
		join_rings(lower,high,row[2])
		lower=high
	# A raised, ice-breaking prow and a rounded aft terrace.
	for side in [-1,1]:
		for i in 8:
			var j:=i if side<0 else 16-i
			var a:Vector3=lower[j]
			var b:Vector3=lower[j+1]
			var c:=b
			var d:=a
			c.x=0.
			d.x=0.
			quad(a,b,c,d,OAK if i>1 else STEEL)
			bar(a+Vector3.UP,b+Vector3.UP,.29,SNOW)
			bar(a,a+Vector3.UP,.33,STEEL)
		number(Vector3(20.07*side,9.25,-38),Vector3.FORWARD*side*5.2,Vector3.UP*5.2,id,WHITE)
		for k in 11:
			box(20.05*side,9.,-20+k*9.,.1,.67,3.9,MARK if k%4 else HOT)
	var stern:=87.-id*3.
	# Safety rails, capstan and foremast on the exposed upper deck.
	for side in [-1,1]:
		for z in [-89.,-85.,94.]:
			var bollard:=Vector3(side*(6. if z<0 else 8.),0,z)
			roundel(14.,16.4,1.18,1.18,STEEL,bollard,8)
			roundel(16.4,16.81,1.44,1.48,INK,bollard,8)
		bar(Vector3(side*4.,16.5,-95.),Vector3(0,22.,-96.),.16,STEEL)
		bar(Vector3(side*10.,16.,-78.),Vector3(side*11.,16.,-74.),.55,ORANGE)
	bar(Vector3(0,15.,-96.),Vector3(0,24.,-96.),.34,SNOW)
	box(0,24.,-96.,.49,.67,.53,MARK)
	tier(-68.,stern,17.,14.,16.1,SNOW,5.)
	tier(-68.,stern,16.7,16.1,18.5,GLASS,5.)
	tier(-68.7,stern+.5,17.5,18.5,19.,ROPE,5.)
	for i in 3:
		var start:=-66.+i*3.3+id*1.5
		var stop:=stern-i*7.
		tier(start,stop,16.7-i*.64,19.+i*3.4,21.65+i*3.4,CABIN,6.)
		tier(start-.4,stop+.25,17.1-i*.64,21.65+i*3.4,22.4+i*3.4,SNOW,6.)
	for side in [-1,1]:
		for i in 7:
			var z:=-40.+i*15.6
			var p:=Vector3(side*18.13,0,z)
			roundel(15.3,16.65,1.21,2.,ORANGE,p,10,3.)
			roundel(16.65,17.3,2.,1.76,SNOW,p,10,3.)
			roundel(17.3,17.85,1.74,1.18,ORANGE,p,10,3.)
			for e in [-1,1]:
				bar(p+Vector3(side*1.6,15.6,e*4.),p+Vector3(-side*1.6,19.75,e*4.),.43,STEEL)
		for i in 16:
			box(side*16.8,19.7,-51+i*6.8,.27,1.48,.36,SNOW)
		box(side*17.45,30.,-48.,2.9,1.98,4.,SNOW)
		box(side*18.35,31.3,-49.,1.12,.77,1.4,GREEN if side==1 else RED)
	# Side galleries and a stair to each of the staggered aft terraces.
	for side in [-1,1]:
		for i in 3:
			var w:float=(16.89-.64*i)*side
			var front:=-59.+i*3.3+id*1.5
			var stop:=stern-i*7.-6.
			var y:=19.+i*3.4
			bar(Vector3(w,y+.83,front),Vector3(w,y+.83,stop),.19,SNOW)
			bar(Vector3(w,y+.31,front),Vector3(w,y+.31,stop),.11,STEEL)
			if i==0:continue
			var stairs:=Vector3(side*9.,y+.1,stop+6.16)
			for j in 6:
				box(stairs.x,stairs.y+j*.54,stairs.z+5.48-.92*j,3.28,.43,1.04,STEEL)
			bar(stairs+Vector3(1.67*side,1.,5.68),stairs+Vector3(1.67*side,4.,.0),.19,SNOW)
		catwalk([Vector3(side*14.,29.2,-28.),Vector3(side*14.,29.2,stern-20.),
			Vector3(side*11.,29.2,stern-15.),Vector3(side*5.,29.2,stern-15.)],7.,1.22)
		# Compact deck davits over the gangways.
		var p:=Vector3(side*17.8,14.,75.)
		bar(p,p+Vector3(0,7.6,0),.76,SNOW)
		bar(p+Vector3(0,7.6,0),p+Vector3(0,9.,7.),.71,SNOW)
		bar(p+Vector3(0,5.,0),p+Vector3(0,8.6,4.5),.36,STEEL)
		bar(p+Vector3(0,9.,7.),p+Vector3(0,4.,7.),.14,INK)
		box(p.x,18.,82.,.55,.67,.55,ORANGE)
	# Wraparound bridge, illuminated roof cornice and observation windows.
	tier(-58.,-29.,16.,29.,30.,SNOW,6.)
	join_rings(deck(-57.,-30.,15.55,30.,5.),deck(-59.,-31.,16.46,32.85,6.),GLASS)
	tier(-59.5,-29.,17.,32.85,33.51,SNOW,6.)
	tier(-59.,-30.,16.84,33.51,33.89,ROPE,6.)
	tier(-50.,-34.,7.,33.89,35.9,STEEL)
	for side in [-1,1]:
		bar(Vector3(side*14.,34.,-42.),Vector3(side*14.,37.65,-42.),.22,STEEL)
		box(side*14.,37.65,-42.,.42,.73,.42,GREEN if side>0 else RED)
	var mast:=Vector3(0,0,-40.)
	roundel(35.9,51.,.97,.28,SNOW,mast,8)
	for i in 3:
		box(0,39.2+i*3.,-40.,12.-i*3.,.35,.54,SNOW)
	roundel(51.,52.2,.56,.51,RED,mast,8)
	for side in [-1,1]:
		bar(mast+Vector3(side*6,35.,0),mast+Vector3(0,45.,0),.32,STEEL)
		var orb:=Vector3(side*9.,0,-38.)
		roundel(33.9,36.8,1.14,1.23,STEEL,orb,10)
		roundel(36.8,38.9,1.22,2.7,SNOW,orb,12)
		roundel(38.9,40.3,2.7,2.46,SNOW,orb,12)
		roundel(40.3,41.5,2.46,1.02,SNOW,orb,12)
	for k in (2 if id==2 else 1):
		var base:=Vector3(0,0,-17.+k*17.+id*1.8)
		var top:=45.+(1 if id==1 else -3 if id==2 else 0)
		roundel(29.,32.,9.6,7.4,SNOW,base,16,1.13)
		roundel(32.,top-4.,7.4,6.6,TRIM,base,16,1.1,3.)
		base.z+=3.
		roundel(top-4.,top-3.3,6.6,6.65,ROPE,base,16,1.1)
		roundel(top-3.3,top,6.65,6.4,INK,base,16,1.1,1.)
		for side in [-1,1]:
			roundel(top,top+.5,2.,2.2,STEEL,base+Vector3(side*2.63,0,1.),10,1.9)
			roundel(top+.5,top+.57,1.7,1.7,INK,base+Vector3(side*2.63,0,1.),10,2.)
			box(7.2*side,35.4,base.z-1.,.26,4.,1.26,WHITE)
			box(7.22*side,35.4,base.z-1.,.22,1.26,4.,WHITE)
	tier(15.,48.,11.,29.,30.1,STEEL)
	tier(16.,47.,10.2,30.1,30.45,ROPE)
	tier(16.65,46.35,9.7,30.45,30.7,TRIM)
	number(Vector3(0,30.94,31.),Vector3.RIGHT*10.,Vector3.FORWARD*10.,id,WHITE)
	for z in [-76.,86.]:
		var h:=15.44 if z<0. else 14.44
		roundel(14.,h,9.4,9.4,STEEL,Vector3(0,0,z))
		roundel(h,h+.08,9.4,9.4,MARK,Vector3(0,0,z))
		roundel(h+.08,h+.14,8.8,8.8,BLUE,Vector3(0,0,z))
		box(0,h+.22,z,2.4,.16,10.,WHITE)
		box(0,h+.25,z,10.,.16,2.4,WHITE)
	for side in [-1,1]:
		for i in 8:
			box(12.78*side,30.2,8.+6.*i,2.49,1.63,3.5,SNOW)
		for z in [-78.,94.]:
			box(side*10.,15.,z,2.68,1.9,2.7,STEEL)
	return mesh()

func rail(y:float,r:float,n:int,m:int,width:float):
	var edge:=ring(Vector3.UP*y,r,n,1.)
	for i in n:bar(edge[i],edge[(i+1)%n],width,m)

func lighthouse()->ArrayMesh:
	# Steel ice collar and six breakwater piers. Snow collects on the lips.
	roundel(-12.,4.,36.,34.,INK,Vector3.ZERO,32)
	roundel(4.,6.,34.,32.,STEEL,Vector3.ZERO,32)
	roundel(6.,6.45,32.,32.,FROST,Vector3.ZERO,32)
	roundel(6.45,7.,27.,27.,BLUE,Vector3.ZERO,32)
	for i in 12:
		var r:=Basis(Vector3.UP,i*TAU/12.)
		bar(r*Vector3(0,1.,33.),r*Vector3(0,9.,22.),5.7,STEEL,4.)
		bar(r*Vector3(0,2.7,33.),r*Vector3(0,10.5,22.),4.6,FROST,.9)
		var p:=r*Vector3(0,0,30.)
		roundel(6.,11.2,1.46,1.33,INK,p,8)
		roundel(11.2,12.8,1.33,1.34,HOT,p,8)
		roundel(12.8,13.4,1.4,.81,FROST,p,8)
	roundel(7.,17.,22.,17.5,STEEL)
	roundel(17.,18.,17.5,17.5,BAND)
	roundel(18.,23.,17.5,16.4,BLUE)
	roundel(23.,25.,16.4,15.8,GLASS)
	roundel(25.,26.,17.6,17.6,FROST)
	# Landing gate and grated sea stairs on the channel-facing wall.
	box(0,11.,21.6,7.9,8.3,2.9,BLUE)
	for side in [-1,1]:
		box(side*1.24,10.45,23.12,2.28,6.63,.21,STEEL)
		box(side*1.24,12.31,23.27,1.7,1.92,.11,HOT)
		box(side*3.8,10.48,23.1,.21,7.11,.32,ORANGE)
		box(side*5.68,7.9,36.,.21,.21,21.,SNOW)
	box(0,14.83,23.29,8.8,.84,3.,FROST)
	for j in 8:
		box(0,7.-.84*j,48.+.78*j,5.2,.51,.94,STEEL)
	var walk:=ring(Vector3.UP*26.,17.2,20,1.)
	walk.append(walk[0])
	catwalk(walk,6.,1.93,STEEL)
	# Tapered ceramic tower. The three copper bands light in order at charge.
	for i in 3:
		var y:=26.+20.*i
		var r:=14.-2.*i
		roundel(y,y+8.,r,r-.8,SNOW)
		roundel(y+8.,y+15.4,r-.8,r-1.54,RED)
		roundel(y+15.4,y+16.8,r-1.39,r-1.53,BAND)
		roundel(y+16.8,y+20.,r-1.68,r-2.,SNOW)
	for i in 8:
		var rot:=Basis(Vector3.UP,i*TAU/8.)
		for j in 3:
			var y:=29.+j*20.
			var p:=rot*Vector3(0,y,13.62-j*2.)
			bar(p,p+Vector3(0,4.,0),1.82,INK)
			p+=rot*Vector3(0,.25,.86)
			bar(p,p+Vector3(0,3.5,0),.89,HOT)
		var base:=rot*Vector3(0,82.,7.95)
		bar(base,rot*Vector3(0,91.,14.),.92,STEEL)
		bar(base,rot*Vector3(4.,90.,11.),.52,STEEL)
	# Outside service ladder and small frost caps on the upper galleries.
	for side in [-1,1]:
		bar(Vector3(14.45,26.,side*1.38),Vector3(8.5,85.,side*1.38),.3,STEEL)
	for j in 29:
		box(14.36-.2*j,27.+j*2.,0,.27,.21,2.92,STEEL)
	for y in [46.,66.]:
		var r:float=17.-.1*y
		roundel(y-.5,y,r+.43,r+.54,STEEL)
		roundel(y,y+.52,r+.54,r-.06,FROST)
	roundel(86.,91.,8.9,14.9,BLUE)
	roundel(91.,92.,15.2,15.2,BAND)
	roundel(92.,92.6,15.44,15.44,FROST)
	roundel(92.6,94.,10.,10.,RED)
	roundel(94.,99.,10.,10.,GLASS,Vector3.ZERO,16)
	roundel(99.,101.,10.,11.8,INK,Vector3.ZERO,16)
	roundel(101.,102.,12.,12.,FROST,Vector3.ZERO,16)
	roundel(102.,104.,7.,7.,BLUE)
	roundel(104.,113.,6.6,6.6,LENS)
	roundel(113.,114.2,8.3,8.3,RED)
	roundel(114.2,119.,8.3,.93,RED)
	roundel(119.,123.,.54,.32,INK,Vector3.ZERO,8)
	roundel(123.,124.,.68,.68,RED,Vector3.ZERO,8)
	for i in 16:
		var dir:=Basis(Vector3.UP,i*TAU/16.)*Vector3.BACK
		bar(dir*14.6+Vector3.UP*92.6,dir*14.6+Vector3.UP*95.,.31,INK)
		bar(dir*11.3+Vector3.UP*102.,dir*11.3+Vector3.UP*104.,.28,INK)
		if i%2==0:bar(dir*6.98+Vector3.UP*104.,dir*6.98+Vector3.UP*113.,.61,INK)
	rail(95.,14.6,16,BAND,.33)
	rail(104.,11.3,16,SNOW,.32)
	rail(109.,6.99,16,STEEL,.25)
	# Landing platform projects towards the centre of the fairway.
	box(0,5.5,37.,13.,2.7,22.,BLUE)
	box(0,6.93,37.,13.1,.21,22.,FROST)
	for side in [-1,1]:
		for j in 3:
			var p:=Vector3(5.6*side,-3.,32.+7.*j)
			bar(p,p+Vector3.UP*13.,1.21,STEEL)
			bar(p+Vector3.UP*13.,p+Vector3.UP*14.2,1.12,HOT)
	return mesh()
