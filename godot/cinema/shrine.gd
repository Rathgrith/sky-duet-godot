extends RefCounted
## The original camera and mist samples use the shrine's unscaled coordinates.
## A single transform places the display copy over the encounter's core.
const Fortress=preload("res://scenery/fortress.gd")
var root:Node3D
var shrine:Node3D
var jets:Array[Node3D]=[]
var apertures:Array[Node3D]=[]
var bed:Array[Vector4]=[]
var scroll:Array[Vector4]=[]
var sparks:Array[Vector4]=[]
var angles:=PackedFloat32Array()
var lamps:ShaderMaterial
var base:=Vector3.ZERO
var scale:=1.
var moon:=false
var keep:=1
var place:=Transform3D.IDENTITY

func build(g,scene):
	root=scene
	moon=g.host.night
	keep=1 if g.host.quality else 2
	base=g.subject
	base.y=maxf(base.y,3960.)
	var hull=Fortress.build()
	root.add_child(hull)
	shrine=hull.get_child(0)
	scale=shrine.scale.x
	for part in shrine.get_children():
		if part is MultiMeshInstance3D:
			lamps=ShaderMaterial.new()
			lamps.shader=preload("res://cinema/lanterns.gdshader")
			part.material_override=lamps
		if part is MeshInstance3D and part.mesh is QuadMesh:
			apertures.append(part)
	for i in 4:
		var jet=g.Aircraft.make_jet(5,2)
		root.add_child(jet)
		jets.append(jet)
	var rng:=RandomNumberGenerator.new()
	rng.seed=64048
	for i in 116:
		bed.append(Vector4((rng.randf()-.5)*1840,rng.randf()*97,rng.randf()*720-457,87+132*rng.randf()))
		angles.append(rng.randf()*TAU)
	for i in 98:
		scroll.append(Vector4(64+rng.randf()*493,rng.randf()*108,rng.randf(),rng.randf()*TAU))
	for i in 84:
		sparks.append(Vector4(rng.randf(),rng.randf(),rng.randf(),rng.randf()*TAU))

func _mist(fx,at:Vector3,r:float,c:Color,w:float,ratio:float,rot:float):
	fx._sprite(2,place*at,r*scale,Color(c,w),2.,0.,ratio,rot)

func _veil(fx,depth:float,t:float,u:float,rise:float):
	var low:=Color("162448" if moon else "4b6581")
	var high:=Color("445987" if moon else "b3cde9")
	var mid:=Color("24385a" if moon else "738eae")
	if u<.25 or u>=.5:
		for i in range(0,bed.size(),keep):
			var b:=bed[i]
			var a:=angles[i]
			var z:=b.z+t*34.
			var clear:=smoothstep(57.,221.,depth-z)
			if clear<.001: continue
			var p:=Vector3(b.x+t*13.+39.*sin(a+t*.33),30.-rise+b.y*.57+16.*cos(a+t)-.24*b.w,z)
			_mist(fx,p-Vector3.UP*(.42*b.w),1.31*b.w,low,.74*clear,.61,a*.05)
			_mist(fx,p,b.w,mid if i%4 else high,.69*clear,.73+.17*cos(a+t*.91),-.17+.074*sin(t+a))
			if not i%3: _mist(fx,p+Vector3(42,.13*b.w,14),b.w*.87,high,.24*clear,.69,a*.041)
	var strength:=1.-smoothstep(.33,.93,u)
	if strength<=0.: return
	for side in [-1.,1.]:
		if side>0 and u<.25: continue
		for i in range(0,scroll.size(),keep):
			var b:=scroll[i]
			var age:=fposmod(b.z+t*(.267+.071*sin(b.w)),1.)
			var spin:=b.w+age*4.1
			var z:=116.+b.y*.27+age*(98.+b.y)+cos(spin)*11.
			var clear:=smoothstep(27.,106.,depth-z)
			if clear<=0.: continue
			var x=side*(b.x+age*age*62+12*age*cos(spin))
			var y=20.+.086*maxf(b.x-262.,0.)-b.y*.27+age*(31.*sin(spin)-82.)-age*age*rise*.77
			var w=clear*strength*smoothstep(0.,.17,age)*(1.-smoothstep(.67,1.,age))
			_mist(fx,Vector3(x,y,z),14.+24.*b.z+age*39.,high if i%3 else mid,w*.43,.47+.17*age,side*.38+.25*sin(spin))

func _lanterns(fx,t:float,u:float):
	var tower:=u>=.25
	for i in sparks.size():
		var b:=sparks[i]
		var age:=fposmod(b.x+t*(.28+.16*b.z),1.)
		var a:=b.w+age*1.8
		var x:=(b.y*2.-1.)*132.+19.*sin(a) if tower else -547.+b.y*420.+age*37.
		var y:=99.+b.z*149.+50.*age if tower else 23.+b.z*73.+age*51.
		var p:=place*Vector3(x,y,58.+age*137. if tower else 124.+age*96.)
		var w:=smoothstep(0.,.25,age)*(1.-smoothstep(.71,1.,age))
		if i%9:
			var tint:=Color("ff9937" if i%5 else "ff3721")
			fx._sprite(1,p,(.61+b.z)*scale,Color(tint,w),3.,.82,1.1,a)
			if i%4==1: fx._sprite(1,p,(2.13+b.z)*scale,Color(tint,w*.36),0.,0.)
		else:
			fx._sprite(2,p,(.92+.52*b.y)*scale,Color(Color("ffddbb"),w),13.,0.,2.1,a+t*3.15)

func _track(i:int,phase:float) -> Vector3:
	var v:=maxf(-.17,phase-(.048 if i%2 else 0.))
	if i>=2:
		return Vector3((1 if i%2 else -1)*(272.+240.*v+231.*v*v),61.+54.*v+176.*v*v,215.+509.*v)
	if not i:
		return Vector3(-(149.-202.*v-100.*v*v+85.*pow(v,4.)+84.*pow(v-.16,2.)),120.+170.*v-194.*v*v,246.+1524.*v)
	return Vector3(264.-115.*v-145.*v*v,165.+205.*v-265.*v*v,246.+1524.*v)

func _launch(g,t:float,u:float):
	var p:=2.*(u-.5)
	for i in jets.size():
		var jet=jets[i]
		jet.visible=u>=.5
		if not jet.visible: continue
		var side:=1. if i%2 else -1.
		var loc:=_track(i,p)
		var dir:=(_track(i,p+.001)-loc).normalized()
		var bank:=side*(.48+.53*p if i>=2 else .31*cos(p*3.5)+.91*smoothstep(.51,.94,p))
		var tilt:=Basis.looking_at(dir,Vector3.UP)*Basis(Vector3.BACK,bank)
		jet.transform=Transform3D(tilt,place*loc)
		jet.time=t
		jet.thrust=.9
		g.Aircraft.animate_unit(jet,0.,0.,false)
		for edge in [-1,1]:
			var tip:=tilt*Vector3(edge*6.72,-.398,3.77)
			var prev:Vector3=jet.position+tip
			g.fx._sprite(1,prev,1.6,Color("ff744ca3"),3.,1.32)
			for j in range(1,12):
				var age:=j/11.
				var next:=place*_track(i,p-.134*age)+tip
				var r:=(.48 if i>=2 else .34)*(1.+age)*scale
				var weight:=1. if i>=2 else 1.-smoothstep(.77,.852,p-(.048 if i%2 else 0.))
				g.fx._line(3,prev,next,r,r,Color(Color("b0d5ff"),.47*(1.-age)*weight),1.26)
				prev=next

func _awaken(fx,u:float):
	lamps.set_shader_parameter("ignition",smoothstep(.57,.76,u))
	# A rear halo, two concentric rings, then two pairs of satellite seals.
	for i in apertures.size():
		var seal:=apertures[i]
		var beat:=.625 if i<3 else .6875 if i%2 else .75
		var light:=smoothstep(beat-.035,beat+.042,u)
		var amount:=light if i else .29+.71*light
		seal.scale=Vector3.ONE*maxf(.001,amount)
		if i<2 or i>4 or light==0. or light==1.: continue
		var w:=4.*light*(1.-light)
		var p:=place*(seal.position+Vector3.BACK*20.)
		var r:=(222. if i==2 else 150.)*scale
		var tint:=Color("5ad6ff" if i==4 else "ff7a28")
		fx._sprite(1,p,r,Color(tint,w*.67),3.,0.,.36,.13)
		fx._sprite(1,p,r*.39,Color(tint,w*.77),0.,0.)
		fx._sprite(1,p,r*light,Color(tint,w*.81),5.,0.)
	var expand:=smoothstep(.76,.886,u)
	if expand<=0. or expand>=1.: return
	var strength:=sin(PI*expand)
	fx._sprite(1,place*Vector3(0,28,236),157.*scale,Color(Color("ff4b26"),.67*strength),3.,2.,.18)
	for j in 158:
		var a:=TAU*j/158.
		var p:=place*Vector3(cos(a)*(89.+491.*expand),28.+sin(a)*(79.+145.*expand),261.*(1.-expand*.63))
		fx._sprite(1,p,(8.+7.*expand)*scale,Color(Color("ff7161"),strength*.21),0.,0.)

func sample(g,t:float,u:float):
	var lift:=346.*smoothstep(-.07,.875,u)
	shrine.position=base+Vector3(0,lift-346.,156.*(1.-smoothstep(0.,1.,u)))*scale
	place=shrine.transform
	var eye:Vector3
	var at:Vector3
	var roll:float
	if u<.25:
		var p:=4.*u
		eye=Vector3(-664.+388.*p,128.-36.*p+13.*sin(PI*p),287.-88.*p)
		at=Vector3(-508.+368.*p,88.-29.*sin(PI*p)+20.*p,144.-108.*p)
		g.cam.fov=46.-7.*p
		roll=-.121+.208*p
	elif u<.5:
		var p:=(u-.25)*4.
		eye=Vector3(-264.+157.*p,202.+98.*p,240.-39.*p)
		at=Vector3(-7.+7.*p,168.+145.*p,-59.-15.*p)
		g.cam.fov=44.-3.*p
		roll=.077-.107*p
	else:
		var p:=(u-.5)*2.
		var pull:=1.-pow(1.-p,2.35)
		eye=Vector3(459.*pow(1.-p,1.36)-22.*p,239.-148.*p+42.*sin(PI*p),734.+775.*pull)
		at=Vector3(98.*(1.-p)*(1.-p),89.-40.*pull,99.-57.*pull)
		g.cam.fov=47.-6.7*pull
		roll=.133*(1.-p)*(1.-p)-.026*p
	g.cam.position=place*eye
	g.cam.look_at(place*at,Vector3.UP)
	g.cam.rotate_object_local(Vector3.BACK,roll)
	_launch(g,t,u)
	_awaken(g.fx,u)
	_veil(g.fx,eye.z,t,u,lift)
	if u<.5: _lanterns(g.fx,t,u)
