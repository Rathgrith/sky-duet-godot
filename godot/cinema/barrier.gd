extends RefCounted
## Chapter one. All geometry is reconstructed from the edit time and the
## frozen approach. The two scouts here never become combat contacts.
const M=preload("res://air/motion.gd")
const Hardware=preload("res://citadel/art/hardware.gd")
const Ward=preload("res://citadel/art/ward.gd")
const Art=preload("res://scenery/fortress.gd")
const Contacts=preload("res://contacts/models.gd")
const Eclipse=preload("res://cinema/eclipse.gd")
const LENGTH:=30./7.
var root:Node3D
var gates:Array[Node3D]=[]
var stations:Array[Vector3]=[]
var jets:Array[Node3D]=[]
var crest:=Eclipse.new()
var field:MeshInstance3D
var center:=Vector3.ZERO
var hub:=Vector3.ZERO
var q:=Basis.IDENTITY
var dim:=1.
var cue:=0
var focus:=Vector3.ZERO

func build(g,scene:Node3D):
	root=scene
	var yaw:=M.bearing(g.front)
	q=M.attitude(yaw)
	center=M.local(g.pos,yaw,0.,0.,730. if g.human else 1630.)
	center.y=clampf(lerpf(4140.,g.pos.y,.58),2650.,5470.)
	hub=center+q*Vector3(-13,-5,51)
	dim=1. if g.host.hud_shake else .56
	Hardware.new().prepare()
	var stars:=ImageTexture.create_from_image(Art.OUTER)
	var gold:=ImageTexture.create_from_image(Art.INNER)
	for i in 4:
		var a:=i*PI*.5+.48
		var p:=M.local(center,yaw,sin(a)*442.,sin(2.*a)*123.,cos(a)*341.)
		stations.append(p)
		var node:=Ward.new()
		root.add_child(node)
		node.build(0,p,stars,gold)
		node.phase=a
		node.dial.hide()
		gates.append(node)
	root.add_child(crest)
	crest.build(stars,gold)
	var plane:=QuadMesh.new()
	plane.size=Vector2.ONE*2.
	plane.subdivide_width=63
	plane.subdivide_depth=39
	var film:=ShaderMaterial.new()
	film.shader=preload("res://cinema/membrane.gdshader")
	film.set_shader_parameter("moon",float(g.host.night))
	film.render_priority=-1
	field=Hardware.part(root,plane,hub+q*Vector3(0,0,-126),film)
	field.basis=q*Basis.from_scale(Vector3(635,369,511))
	field.extra_cull_margin=.52
	if g.training_active():return
	for u in g.enemies:
		if u.kind!="JAMMER" or u.aux or not u.alive:continue
		var jet=Contacts.make("JAMMER",0,false,jets.size(),3)
		root.add_child(jet)
		jet.trail.hide()
		jet.lacquer.set_shader_parameter("moon",float(g.host.night))
		jets.append(jet)
		if jets.size()==2:break

func _pan(cam,u:float):
	var fit:=clampf(1.57/cam.get_viewport().get_visible_rect().size.aspect(),1.,4.8)
	var bank:float
	cue=int(u>=1./3.)
	if not cue:
		var a:=u*3.
		var angle:=-1.23+1.39*a
		var d:=(132.+103.*a*a)*lerpf(1.,fit,.79)
		cam.position=stations[2]+q*Vector3(d*sin(angle),-31.+58.*a,d*cos(angle))
		focus=stations[2]+q*Vector3(24.-39.*a,5.-9.*a,8.)
		cam.fov=41.+6.*a
		bank=-.31+.42*a
	else:
		var a:=(u-1./3.)*1.5
		var angle:=.67-.85*a
		var r:=lerpf(970.,1225.,smoothstep(0.,.82,a))*fit
		cam.position=hub+q*Vector3(r*sin(angle),394.-349.*a,r*cos(angle))
		focus=hub+q*Vector3(-33.+55.*a,3.,-62.)
		cam.fov=47.-11.*a
		bank=.138-.212*a
	cam.look_at(focus,Vector3.UP)
	cam.rotate_object_local(Vector3.BACK,bank)

# Braid two strands between the moving anchors. The displacement vanishes
# at both ends, even as the four outer sockets converge in the last shot.
func _cord(fx,tail:Vector3,head:Vector3,n:int,t:float,k:float,inner:bool,power:float):
	if k<.002 or power<.002:return
	var phase:=t*(3.32 if inner else 2.18)+n*1.71
	var strength:=(.66 if inner else 1.)*power
	var count:=36 if inner else 56
	var w:=1.14 if inner else 1.63
	var point:=tail
	for strand in 2:
		var tip:=tail
		for i in range(1,count+1):
			var u:=float(i)/count*k
			var a:=phase+u*(11. if inner else 21.)
			var bend:=Vector3(strand*sin(a)*4.5,(6. if inner else -15.)+sin(a*.42)*5.+strand*cos(a)*5.,cos(a*.29)*3.+3.7*strand*sin(a))
			point=tail.lerp(head,u)+q*bend*sin(u*PI)
			if strand:
				fx._line(0,tip,point,w*.54,w*.54,Color(Color("ffbeda"),.91*strength),1.74)
			else:
				fx._line(0,tip,point,w*4.4,w*4.4,Color(Color("ff082a"),.46*strength),1.4)
				fx._line(0,tip,point,w,w,Color(Color("ff8038"),.97*strength),2.74)
				if i%7==4 and not inner:
					var streamer:=point+q*Vector3(0,-9,1.8*cos(i+t))
					fx._sprite(2,streamer,5.93,Color(Color("ffb952"),k),13.,0.,1.83,sin(phase+i)*.39,1.33)
				if (i+3*n)%11==0:
					var glow:=.65+.35*sin(i+phase*4.8)
					fx._sprite(1,point,7.+6.*glow,Color(Color("ff7d40"),strength*glow),3.,0.,1.21,phase)
			tip=point
	if k<1.:
		fx._sprite(1,point,51.,Color(Color("ff692d"),.72*strength),0.,0.)
		fx._sprite(1,point,21.,Color(Color("ffe8c7"),.89*strength),3.,0.,.38,phase)

func _path(i:int,k:float)->Vector3:
	return Vector3((1. if i else -1.)*(36.+143.*k+50.*k*k)-131.*k*k,(-1. if i else 1.)*(13.+136.*k-104.*k*k)+64.*k,-150.+1250.*k+220.*k*k)

func _cross(g,t:float,u:float)->float:
	for i in jets.size():
		var jet=jets[i]
		var v:=(u-.675)*3.55-i*.098
		jet.visible=v>0.
		if not jet.visible:continue
		var local:=_path(i,v)
		var n:=local.direction_to(_path(i,v+.001))
		var bank:=(1. if i else -1.)*(.08+.91*smoothstep(.21,.96,v))
		var pose:=M.attitude(M.bearing(n),asin(n.y),bank)
		jet.transform=Transform3D(q*pose,hub+q*local)
		jet.time=g.time+t
		jet.turn=bank
		Contacts._hinges(jet,196.,not g.host.hud_shake)
		jet.light.set_shader_parameter("beat",jet.time*6.84+jet.phase)
		var power:=dim*smoothstep(.06,.26,v)
		for sign_ in [-1.,1.]:
			var tip:=pose*Vector3(sign_*36.,6.,18.)
			var first:=hub+q*(local+tip)
			g.fx._sprite(1,first,9.,Color(Color("ff9933"),.76*power),3.,1.)
			for j in range(1,9):
				var age:=j/8.
				var next:=hub+q*(_path(i,v-.136*age)+tip)
				var strength:=(1.-age)*power
				var w:=1.64*(1.+age)
				g.fx._line(0,first,next,w,w,Color(Color("ff5534"),.62*strength),1.42)
				w=.43*(1.+age)
				g.fx._line(0,first,next,w,w,Color(Color("ffedca"),.85*strength),1.82)
				first=next
	return 0. if jets.is_empty() else smoothstep(.822,.974,u)

func _nodes(g,t:float,fold:float):
	var fx=g.fx
	var link:=smoothstep(1.35,2.19,t)
	var pulse:=smoothstep(2.04,2.79,t)
	for i in 4:
		gates[i].position=stations[i].lerp(hub,fold)
	for i in 4:
		var ward=gates[i]
		var order:=(i+2)%4
		var pose:=q*Basis(Vector3.UP,.36*cos(t*1.56+i))
		var bloom:=(smoothstep(.09,.65,t) if not order else smoothstep(.228*order,.228*order+.52,t))*(1.-fold)
		var span:=maxf(.001,(bloom if order else 1.-fold)*(1.-smoothstep(.45,.76,fold)))
		ward.basis=pose.scaled(Vector3.ONE*38.*span)
		ward.visible=fold<=.76
		ward.update(null,g.time+t,0.,not g.host.hud_shake)
		ward.dial.hide()
		ward.outer.material_override.set_shader_parameter("tint",Vector3(1.,.309,.047)*2.5*.52)
		var p:Vector3=ward.position
		fx._sprite(1,p,75.,Color(Color("ff2f45"),4.*bloom*(1.-bloom)*dim*.46),0.,0.)
		for j in 3:
			var a:=j*TAU/3.+t*1.65+i
			var tip:=p+pose*Vector3(cos(a)*56.,sin(a)*56.,13.*sin(a*2.5)+9.)*bloom
			fx._sprite(2,tip,3.11,Color(Color("ffc961"),bloom),13.,0.,2.18,a-PI*.5)
			fx._sprite(1,tip,8.,Color(Color("ff8544"),.51*bloom),3.,0.,1.,a)
		_cord(fx,p,gates[(i+1)%4].position,order,t,smoothstep(.087*order,1.,link),false,dim*(1.-fold))
		_cord(fx,p,hub,order,t,pulse,true,dim*(1.-fold))

func sample(g,t:float,u:float):
	_pan(g.cam,u)
	var fold:=_cross(g,t,u)
	_nodes(g,t,fold)
	crest.turn(hub,q,t,fold)
	field.visible=t>2.69
	if field.visible:
		field.material_override.set_shader_parameter("age",t-2.69)
		field.material_override.set_shader_parameter("gain",dim*(1.-.84*fold))
	var fx=g.fx
	if fold>0.:
		fx._sprite(1,hub,357.,Color(Color("ff9632"),.54*dim*4.*fold*(1.-fold)),5.,0.)
	var flare:=smoothstep(2.57,3.23,t)
	if flare<=0.:return
	var burst:=4.*flare*(1.-flare)*dim
	fx._sprite(1,hub,215.*flare,Color(Color("ff7942"),.61*burst),3.,1.,1.,t)
	fx._sprite(1,hub,328.*flare,Color(Color("ff234a"),.72*burst),5.,0.)
	for j in 63:
		var life:=fposmod(j*.75488+t*.35,1.)
		var a:=j*2.3999+t*(.43+life*.37)
		var r:=(134.+207.*life)*(.405+.595*flare)
		var p:=hub+q*Vector3(cos(a)*r,sin(a)*r*.847,55.+147.*life+cos(j*.46)*87.)
		var opacity:=flare*(1.-smoothstep(.68,.98,life))*smoothstep(0.,.12,life)
		fx._sprite(2,p,3.+3.6*pow(cos(j+t*3.),2.),Color(Color.WHITE,opacity),13.,0.,2.07,a-1.42+.33*sin(a*4.))
		fx._sprite(1,p,13.,Color(Color("ff9c33"),opacity*.51),3.,1.,1.,t*.64)
