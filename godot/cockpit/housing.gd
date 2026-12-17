extends RefCounted
## Original cabin-mirror profile. Both housings share an opaque draw.
## The two silvered panes share one rear image.
const SHOULDERS := [1.503,1.55,1.488,1.606]
const TRIM := [
	["0b1017",.89,.015],["303e4b",.57,.25],["445462",.49,.44],
	["72818a",.425,.63],["9da7aa",.36,.74],["19232e",.69,.18]
]
const PROFILE := [
	[.021,1.781,5],[.026,1.761,1],[.027,1.733,5],[.023,1.701,1],
	[.020,1.689,2],[.017,1.684,3],[.013,1.683,2],[.011,1.684,1],
	[.009,1.687,5],[.006,1.686,0],[.003,1.692,0],[.0015,1.694,3],[0.,1.697,5]
]
var side:float
var centre:float
var rim:=SurfaceTool.new()
var glass:=SurfaceTool.new()
var bounds:=[]

func point(x:float,y:float,d:float)->Vector3:
	return Vector3(side*(centre+x)*d*.5,(-.127+y+.062*x)*d*.5,-d)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,finish:int):
	var normal:Vector3=(b-a).cross(d-a).normalized()
	if normal.z<0.:normal=-normal
	rim.set_normal(normal)
	rim.set_uv(Vector2(TRIM[finish][1],TRIM[finish][2]))
	rim.set_color(Color(TRIM[finish][0]))
	for p in [a,b,c,a,c,d]:rim.add_vertex(p)

func shaft(a:Vector3,b:Vector3,r:float,s:float,finish:int,edges:=12):
	var axis:Vector3=(b-a).normalized()
	var u:Vector3=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()
	var v:Vector3=axis.cross(u)
	var previous:=u
	for i in range(1,edges+1):
		var next:Vector3=u*cos(TAU*i/edges)+v*sin(TAU*i/edges)
		quad(a+r*previous,a+r*next,b+s*next,b+s*previous,finish)
		quad(b,b+s*previous,b+s*next,b+s*next,finish)
		previous=next

func bracket():
	shaft(point(.232,-.05,1.742),point(.232,.05,1.742),.014,.014,5,10)
	for y in [-.051,.051]:
		shaft(point(.185,y,1.739),point(.227,y,1.739),.022,.018,0,10)
		shaft(point(.2,y,1.728),point(.23,y,1.721),.015,.011,2,10)
		var depth:=1.788
		var radius:=.024
		for row in [[1.726,.022,0],[1.704,.021,1],[1.699,.017,3],[1.695,.016,5],[1.69,.009,4],[1.688,.005,0]]:
			shaft(point(.23,y,depth),point(.23,y,row[0]),radius,row[1],row[2])
			depth=row[0]
			radius=row[1]

func build(index:int,metal:Material,silver:Material)->ArrayMesh:
	centre=SHOULDERS[index]-.239
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_x in [-1.,1.]:
		side=sign_x
		var prev:=PackedVector3Array()
		for section in PROFILE:
			var gap:float=section[0]
			var u:=.184+gap
			var v:=.089+gap
			var r:=.019+gap*.56
			var path:=[[-u+r,v],[u-r,v],[u,v-r],[u,-v+r],[u-r,-v],[-u+r,-v],[-u,-v+r],[-u,v-r]]
			path[5][0]=-u+r*1.52
			path[6][1]=-v+r*1.47
			var loop:=PackedVector3Array()
			for p in path:loop.append(point(p[0],p[1],section[1]))
			if gap==.023:bounds.append(loop)
			if prev.size()>0:
				for j in 8:
					var k:=(j+1)%8
					quad(prev[j],prev[k],loop[k],loop[j],section[2])
			else:
				for j in range(2,8):quad(loop[0],loop[j-1],loop[j],loop[j],5)
			prev=loop
			if gap==0.:
				for j in range(2,8):
					for k in [0,j-1,j]:
						glass.set_uv(Vector2(.5+side*path[k][0]/.368,.5+path[k][1]/.178))
						glass.add_vertex(loop[k])
		bracket()
	rim.set_material(metal)
	glass.set_material(silver)
	var shell:=rim.commit()
	glass.commit(shell)
	return shell
