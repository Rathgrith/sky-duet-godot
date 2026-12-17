extends SceneTree
## Offline die for the Caldera airframes. Run with --headless --path godot
## --script res://solstice/wings/die.gd. Keep the existing sockets, normal
## data, hinge tags, authored lacquer and airframe scale independent.
const Forge=preload("res://magic/ordnance/forge.gd")
const P:="res://solstice/wings/"
var k
var failed:=false

func save(mesh:Mesh,slug:String):
	if ResourceSaver.save(mesh,P+slug+".res",ResourceSaver.FLAG_COMPRESS)!=OK:failed=true
	print(slug,"  ",mesh.get_faces().size()/3," tri ",mesh.get_aabb())

func stock(source:String,slug:String,wing:Vector4,tail:Vector3,nose:float):
	var original:Mesh=load("res://contacts/"+source+".res")
	var a:=original.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var tags:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	# Same vertex map as the source. Apply a piecewise affine sweep to each
	# hinged span, and the inverse transpose to all surface normals.
	for i in v.size():
		var at:=v[i]
		var side:=signf(at.x)
		var basis:=Basis.IDENTITY
		var origin:=Vector3.ZERO
		if absf(tags[i].x)>.45:
			origin=Vector3(side*3.17,.51,-1.67)
			basis=Basis(Vector3(wing.x,side*wing.y,side*wing.z),Vector3.UP,Vector3.BACK*wing.w)
		elif at.y>2.85:
			origin=Vector3(0.,2.85,0.)
			basis.y=Vector3(side*tail.x,tail.y,tail.z)
		elif at.z< -6.:
			origin=Vector3(0.,0.,-6.)
			basis.z=Vector3(0.,0.,nose)
		v[i]=origin+basis*(at-origin)
		normals[i]=(basis.inverse().transposed()*normals[i]).normalized()
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=normals
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	save(mesh,slug)

func begin(tint:String,color:String):
	k=Forge.new()
	k.setup(Color(tint))
	k.colors.paint=Color(color)

func panel(coords:Array,y:float,thick:float,material:String):
	var p:=[]
	for pair in coords:p.append(Vector3(pair[0],y,pair[1]))
	k.plate(p,thick,material)

func facet(a:Vector3,b:Vector3,c:Vector3,m:String,w:=.1):
	k.plate([a,b,c],w,m)

func jewel(p:Vector3,r:float,mat:String):
	k.egg(p,Vector3(r,r*.67,r),mat)

func pivot(r:float):
	k.rod(Vector3.DOWN*1.3,Vector3.UP*1.2,r,"black",r*.92,12)
	k.rod(Vector3.UP*1.2,Vector3.UP*1.8,r*.9,"gold",r*.58,12)
	k.ring(Vector3.UP*1.7,r*.63,.125,"glow",Vector3(PI*.5,0.,0.))
	jewel(Vector3.UP*1.9,r*.33,"glass")

func plume():
	# White enamel and vermilion vanes split around a suspended solar spine.
	begin("ffd066","b93115")
	var tip:=Vector3(5.5,1.7,28.)
	var front:=Vector3(-1.,.0,-1.7)
	var back:=Vector3(2.2,1.2,17.)
	var leading:=Vector3(7.,.3,12.6)
	var ridge:=Vector3(3.9,2.14,10.65)
	facet(front,ridge,leading,"gold",.65)
	facet(front,ridge,back,"paint",.67)
	facet(ridge,tip,leading,"hull",.52)
	facet(back,tip,ridge,"gold",.44)
	facet(front.lerp(ridge,.2),ridge.lerp(leading,.16),back.lerp(ridge,.37),"black",.54)
	k.rod(front,tip,.31,"gold",.056,7)
	k.rod(ridge,tip,.23,"glow",.06,6)
	k.rod(ridge,leading,.28,"gold",.09,6)
	for i in 4:
		var x:=i*.145
		k.rod(ridge.lerp(tip,.08+x)+Vector3.UP*.39,leading.lerp(tip,.11+x)+Vector3.UP*.34,.175,"paint",.14,5)
	k.egg(ridge+Vector3.UP*.46,Vector3(.75,.36,1.75),"glow")
	pivot(1.83)
	save(k.bake(),"plume")

func talon():
	begin("3dffcb","23888b")
	# Paired forward grapples with an open serrated return edge.
	var point:=Vector3(5.1,1.5,-19.2)
	var root:=Vector3(-1.,.0,3.)
	var joint:=Vector3(7.4,.72,-5.75)
	var top:=Vector3(5.6,1.99,-7.9)
	var hook:=Vector3(-1.2,.48,-15.3)
	facet(root,joint,top,"metal",.65)
	facet(joint,point,top,"paint",.58)
	facet(point,hook,top,"black",.61)
	facet(top,root,Vector3(3.,-.1,-6.),"black",.63)
	k.rod(joint,root,.38,"dark",.4,6)
	k.rod(point,hook,.27,"glow",.065,6)
	k.rod(top,point,.39,"light",.04,6)
	k.rod(root,top,.37,"glow",.13,6)
	for i in 4:
		var a:=root.lerp(top,.28+i*.157)
		k.rod(a,a+Vector3(-1.7,.0,-2.2),.35,"hull",.013,5)
	var stanchion:=Vector3(-5.,-1.9,7.)
	k.rod(stanchion,Vector3.ZERO,1.23,"dark",1.44,8)
	k.rod(stanchion+Vector3.UP,Vector3.UP*1.4,.26,"glow",.2,5)
	k.rod(Vector3(5.8,.19,-7.4),point,.29,"metal",.08,6)
	for i in 4:
		var f:=float(i)*.14
		var a:=joint.lerp(point,.15+f)
		var b:=top.lerp(point,.15+f)
		k.rod(a+Vector3.UP*.39,b+Vector3.UP*.39,.13,"glow",.14,6)
	pivot(2.)
	save(k.bake(),"talon")

func helio():
	begin("ff592f","b62b27")
	panel([[-2.,-2.],[13.,-6.],[21.,-2.],[19.,2.],[9.,4.],[-2.,1.]],.0,1.37,"black")
	panel([[-1.,-1.8],[12.,-5.2],[16.,-3.],[9.,2.]],.86,.47,"gold")
	panel([[.0,-1.],[12.,-4.6],[15.,-3.],[8.,1.]],1.1,.33,"paint")
	k.rod(Vector3(2.,.83,1.),Vector3(14.,.83,1.),.16,"glow",.25,7)
	pivot(2.4)
	save(k.bake(),"yoke")
	begin("ff422b","bd2620")
	k.ring(Vector3.ZERO,9.8,.74,"dark")
	k.ring(Vector3.ZERO,10.5,.24,"gold")
	k.ring(Vector3.ZERO,8.98,.28,"glow")
	k.ring(Vector3.ZERO,6.24,.42,"gold")
	for j in 12:
		var a:=j*TAU/12.
		var v:=Vector3(cos(a),sin(a),0.)
		var up:=Vector3(-v.y,v.x,0.)
		var tip:=v*(13.2 if j%3==0 else 11.14)
		var r:=v*7.35
		k.plate([r-up*1.3,tip,r+up*1.3,v*6.1],.98,"paint")
		k.plate([r-up*.65,tip*.92,r+up*.65,v*6.7],1.16,"gold")
		k.rod(r+Vector3.BACK*.65,tip+Vector3.BACK*.65,.17,"glow",.04,5)
		if j%3==0:
			k.rod(Vector3.ZERO,r,.24,"gold",.36,5)
	k.ring(Vector3.ZERO,3.03,.33,"black")
	k.egg(Vector3.ZERO,Vector3(2.82,2.82,1.56),"glow")
	save(k.bake(),"wheel")
	begin("ff341f","cd3521")
	for j in 8:
		var a:=j*PI*.25
		var v:=Vector3(cos(a),sin(a),.0)
		var up:=Vector3(-v.y,v.x,.0)
		k.plate([v*3.,v*5.3+up*.42,v*5.8+up*2.93,v*3.26+up*1.61],.6,"hull" if j%2 else "glass")
		k.rod(v*3.04,v*5.8+up*2.8,.15,"glow",.26,5)
	k.ring(Vector3.ZERO,5.86,.3,"glow")
	save(k.bake(),"iris")

func crescent():
	begin("49dbff","337ee9")
	var a:=Vector3(0.,.0,0.)
	var b:=Vector3(9.,.4,-8.)
	var c:=Vector3(19.6,1.,-10.4)
	var d:=Vector3(15.,.6,-3.)
	var e:=Vector3(10.5,.3,4.)
	var f:=Vector3(4.4,.0,2.)
	var s:=Vector3(9.6,2.3,-3.4)
	facet(a,b,s,"dark",.63)
	facet(a,f,s,"paint",.8)
	facet(b,c,s,"hull",.7)
	facet(c,d,s,"glass",.65)
	facet(d,e,s,"paint",.67)
	facet(e,f,s,"dark",.73)
	k.rod(a,b,.32,"metal",.19,7)
	k.rod(b,c,.22,"glow",.06,7)
	k.rod(s,c,.31,"light",.1,6)
	k.rod(f,e,.23,"glow",.28,6)
	k.rod(e,d,.26,"hull",.16,5)
	k.rod(a,s,.37,"glow",.17,6)
	for i in 3:
		var tip:=e.lerp(d,.14+i*.22)
		k.rod(tip,tip+Vector3(3.2,.17,.53),.31,"glow",.02,6)
	# Raised ceramic chevrons travel with each free blade.
	var lift:=(c-b).cross(s-b).normalized()*.51
	if lift.y<0.:lift=-lift
	for i in 3:
		var q:=.25+.125*i
		var front:=b.lerp(c,q)
		var fold:=s.lerp(c,q+.1)
		var back:=d.lerp(c,q)
		for sign_ in [-1.,1.]:
			var offset:Vector3=lift*sign_
			k.rod(front+offset,fold+offset,.16,"paint" if i!=1 else "gold",.24,6)
			k.rod(fold+offset,back+offset,.24,"glow",.12,6)
	var inlay:=s.lerp(c,.27)+lift*1.24
	k.rod(inlay-Vector3.UP*.6,inlay+Vector3.UP*.24,1.34,"black",.85,8)
	jewel(inlay+Vector3.UP*.33,.6,"glow")
	pivot(1.89)
	save(k.bake(),"crescent")

func prism():
	# Six long facets remain separated by an open channel. The moving
	# shutters close into a gemstone around the fold axis.
	begin("f490ff","6939ad")
	var origin:=Vector3(-1.,.0,-2.1)
	var a:=Vector3(6.,1.,-4.)
	var b:=Vector3(18.,.0,3.4)
	var c:=Vector3(22.,1.4,27.)
	var d:=Vector3(12.,.0,8.1)
	var e:=Vector3(2.8,.0,4.)
	var apex:=Vector3(13.,4.8,5.)
	facet(origin,a,e,"metal",.87)
	facet(e,a,apex,"dark",.67)
	facet(apex,b,a,"paint",.59)
	facet(apex,c,b,"glass",.66)
	facet(c,d,apex,"paint",.68)
	facet(c,b,d,"metal",.71)
	facet(d,e,apex,"black",.5)
	k.rod(origin,a,.4,"gold",.16,7)
	k.rod(a,b,.27,"glow",.17,7)
	k.rod(apex,c,.29,"light",.05,6)
	k.rod(c,d,.19,"glow",.28,6)
	k.rod(c,b,.05,"gold",.24,6)
	k.rod(e,apex,.35,"gold",.18,6)
	for i in 4:
		var n:=.16+i*.127
		k.rod(apex.lerp(c,n)+Vector3.UP*.44,b.lerp(c,n)+Vector3.UP*.44,.125,"glow",.16,5)
	pivot(2.04)
	save(k.bake(),"prism")

func _initialize():
	stock("bandit","sunbird_body",Vector4(.93,.18,-.13,.81),Vector3(.0,.83,.53),1.15)
	stock("raider","mantis_body",Vector4(.79,.1,-.48,.78),Vector3(.13,.75,.44),1.42)
	stock("crow","guard_body",Vector4(.52,.1,.27,.71),Vector3(.35,.56,.59),.79)
	stock("bandit","sundog_body",Vector4(.79,-.25,.3,.8),Vector3(.4,.48,.43),1.31)
	stock("crow","quartz_body",Vector4(.65,.03,.65,.67),Vector3(-.16,1.03,.06),1.55)
	plume()
	talon()
	helio()
	crescent()
	prism()
	quit(int(failed))
