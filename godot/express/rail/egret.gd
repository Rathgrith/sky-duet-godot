extends RefCounted
## Three folded-paper egrets ride above the coaches. Their sockets in UV.x
## let the same draw call light the surviving train wards independently.
const WHITE=Color("e6fffec4")
const TEAL=Color("0ca9a66b")
const DARK=Color("08394a00")
const GOLD=Color("f7bc4a7f")
const CYAN=Color("75ffdefe")
const BONE=Color("f6ffed21")
var origin:=Vector3.ZERO
var st:=SurfaceTool.new()

func _face(a:Vector3,b:Vector3,c:Vector3,pigment:Color):
	st.set_color(pigment)
	st.add_vertex(origin+a)
	st.add_vertex(origin+b)
	st.add_vertex(origin+c)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,pigment:Color):
	_face(a,b,c,pigment)
	_face(a,c,d,pigment)

func _plume(a:Vector3,b:Vector3,width:float,color:Color):
	var side:=Vector3(a.z-b.z,0.,b.x-a.x).normalized()*width
	var stem:=a.lerp(b,.52)
	var ridge:=stem+Vector3.UP*width*.5
	for s in [-1.,1.]:
		var edge:Vector3=stem+side*s
		var stripe:=ridge.lerp(edge,.18)
		_face(a,ridge,stripe,GOLD)
		_face(stripe,ridge,b,GOLD)
		_face(a,edge,stripe,color)
		_face(stripe,edge,b,color)
		var point:=b.lerp(ridge,.21)
		_face(point,edge.lerp(b,.24),b,CYAN)

func _body():
	# Oval torso, folded neck, swept head and bill.
	var rows:=[Vector3(-6,-.3,.05),Vector3(-2,.0,1.35),Vector3(1,.0,1.66),
			Vector3(2.76,.07,.93),Vector3(1.96,1.35,.56),Vector3(2.4,2.11,.46),
			Vector3(4.66,2.4,.75),Vector3(5.6,2.3,.42),Vector3(8.7,1.54,.01)]
	var last:=[]
	for i in rows.size():
		var row:Vector3=rows[i]
		var dir:Vector3=rows[mini(i+1,rows.size()-1)]-rows[maxi(0,i-1)]
		var up:=Vector3(-dir.y,dir.x,.0).normalized()
		var ring:=[]
		for j in 8:
			var a:=TAU*j/8.
			ring.append(Vector3(row.x,row.y,0.)+(up*cos(a)+Vector3.BACK*sin(a))*row.z)
		if i:
			for j in 8:
				var col:Color=GOLD if i==8 else TEAL if j in [3,4] and i<4 else BONE
				_quad(last[j-1],last[j],ring[j],ring[j-1],col)
		last=ring
	for s in [-1.,1.]:
		_face(Vector3(5.35,2.47,s*.59),Vector3(4.6,2.64,s*.81),Vector3(4.65,2.25,s*.81),DARK)
		_plume(Vector3(4.49,2.67,.0),Vector3(1.4,3.1,.9*s),.38,WHITE)
		_plume(Vector3(-2,0.,.0),Vector3(-11,-.54,2.*s),.9,WHITE)
		_plume(Vector3(-3,.48,.0),Vector3(-13,-.2,1.*s),.5,GOLD)
		_plume(Vector3(.82,.38,.87*s),Vector3(1.43,3.46,9.32*s),1.83,BONE)
		for j in 9:
			var t:=j/8.
			var a:=Vector3(.83-2.15*t,3.42-3.2*t,(8.15-6.85*t)*s)
			var b:=Vector3(-2.-7.95*t,8.48-8.9*t,(15.4-10.3*t)*s)
			_plume(a,b,1.18,WHITE if j%3 else TEAL)
			_plume(a+Vector3.UP*.33,b.lerp(a,.47)+Vector3.UP*.42,.88,BONE)
		_plume(Vector3(.5,2.,4.*s),Vector3(1.06,6.95,14.56*s),.9,WHITE)
	# Three suspended halo segments leave the beak and tail free.
	for j in 54:
		if j%9==0:continue
		var a:=TAU*j/54.
		var b:=TAU*(j+1)/54.
		var v:=Vector3(cos(a),0.,sin(a))
		var w:=Vector3(cos(b),0.,sin(b))
		var center:=Vector3(-1.2,-1.65,0.)
		_quad(center+v*6.5,center+w*6.5,center+w*6.75,center+v*6.75,GOLD)
		_quad(center+v*7.2,center+w*7.2,center+w*7.41,center+v*7.41,CYAN)

func birds()->ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		origin=Vector3(201.-187.*i,23.,0.)
		st.set_uv(Vector2(i+1,0.))
		_body()
	return st.commit()

func canopy()->ArrayMesh:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 34:
		for i in 22:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var x:float=542.*(k+corner.x)/34.-271.
				var a:float=PI*(i+corner.y)/22.
				var r:=sqrt(clampf(1.-pow(maxf(.0,absf(x)-222.)/49.,2.),.002,1.))
				st.set_uv(Vector2(x,a))
				st.add_vertex(Vector3(x,2.+r*sin(a)*25.,r*cos(a)*14.7))
	return st.commit()

func streaks()->ArrayMesh:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.,1.]:
		for k in 87:
			var speed:=float(k%17)/17.
			for uv in [Vector2(0,-1),Vector2(0,1),Vector2(1,-1),Vector2(1,-1),Vector2(0,1),Vector2(1,1)]:
				st.set_color(Color(speed,0.,0.))
				st.set_uv(uv)
				st.add_vertex(Vector3(fmod(217.74*k,515.),1.4+float(k%5)*.24,s*(5.4+float(k%7)*.45)))
	# A burst of foil as a ward shatters. The shader places each shard
	# relative to the failed seal, using its vertex as launch velocity.
	for j in 54:
		var azimuth:=float(j)*2.39996
		var speed:=fmod(float(j)*.75488,1.)
		var v:=Vector3(cos(azimuth),.24+fmod(azimuth,1.1),sin(azimuth))
		for uv in [Vector2(0,-1),Vector2(0,1),Vector2(1,-1),Vector2(1,-1),Vector2(0,1),Vector2(1,1)]:
			st.set_color(Color(speed,1.,0.))
			st.set_uv(uv)
			st.add_vertex(v)
	return st.commit()
