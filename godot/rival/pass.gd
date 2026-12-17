extends RefCounted
## A separate camera pass for the smaller, player-derived rival airframes.
## Sample absolute poses so skipping cannot affect the live entry vector.
const Sheet=preload("res://rival/ledger.gd")
const TITLES:=["朱翼俯冲","三星阵","冰翼裂隙","黑日追影"]
const ADVICE:=["红圈落定后减速或侧移，让苍隼扑空","贴近铜星干扰，或让搭档直接夺星","飞穿绿色缺口，干扰可扩大缺口","黑日合拢前切换搭档，反射光焰"]
const TYPES:=["Su-35","F/A-18F","F-14","Rafale"]
var index:=-1
var plane
var transform:=Transform3D.IDENTITY
var fall:=false
var flared:=false
var previous:=Vector3.ZERO

func start(g,u,i:int,down:bool):
	index=i
	plane=u.body
	transform=plane.transform
	fall=down
	flared=false
	g.movie("rival",1.74 if fall else 2.92,u.pos,Sheet.IDS[index])
	sample(g,0.)

func end():
	if is_instance_valid(plane):
		if fall:plane.queue_free()
		else:plane.transform=transform
	plane=null

func sample(g,dt:float):
	if not is_instance_valid(plane):return
	var s:=clampf(1.-g.cut_left/g.cut_duration,0.,1.)
	var t:=smoothstep(0.,1.,s)
	var sign_:=-1. if index in [1,2] else 1.
	var b:=transform.basis
	var p:=transform.origin
	var tint:Color=Sheet.COLORS[index]
	var size:float=[1.06,.94,1.1,.86][index]
	var eye:Vector3
	if not fall:
		# Start ahead of the approaching jet, arc over its dorsal markings.
		p+=b.z*(1.-s)*338.
		plane.transform=Transform3D(b*Basis.from_euler(Vector3(.11*(1.-t),.0,sign_*(.41-.76*t))),p)
		g.Aircraft.animate_unit(plane,dt,.25*sin(s*PI),true)
		eye=p+b*Vector3(sign_*(18.+13.*sin(t*PI)),9.+19.*sin(t*PI),lerpf(-43.,37.,t))*size
		for side in [-1.,1.]:
			var wing:Vector3=p+plane.basis*Vector3(side*5.,.35,2.)
			g.fx.streak(wing,wing+b.z*(58.+35.*t),.24,Color(tint,.51))
			g.fx.orb(wing,.34,Color(tint,.86))
	else:
		var height:=maxf(0.,p.y-g.sky.height_at(p.x,p.z)-70.)
		p+=b*Vector3(sign_*s*8.,0.,-88.*s)
		p.y-=minf(38.,height)*s*s
		p.y=maxf(p.y,g.sky.height_at(p.x,p.z)+38.)
		plane.transform=Transform3D(b*Basis.from_euler(Vector3(-.86*t,.15*s,sign_*(.16+4.16*t))),p)
		eye=p+b*Vector3(sign_*(27.+50.*t),8.+t*40.,21.+s*31.)*size
		if s<.67:
			if dt>0.:
				g.fx.streak(previous,p,.85,Color("ff9b41"))
				g.fx.trail(p,Vector3.UP*12.,3.1+3.*s,Color(.17,.126,.09,.84),.92)
		elif not flared:
			flared=true
			g.sound.play("impact",-6.,.81)
			g.fx.burst(p,47.)
			plane.hide()
		previous=p
	eye.y=maxf(eye.y,g.sky.height_at(eye.x,eye.z)+26.)
	g.cam.position=eye
	g.cam.look_at(p+b.x*sign_*(-4.5*size),Vector3.UP)
	g.cam.rotate_object_local(Vector3.BACK,sign_*(.10-.19*t))
	g.cam.fov=38.+8.*t if fall else 34.+10.*(1.-t)

func strip(h,g):
	var tone:Color=Sheet.COLORS[index]
	var t:=smoothstep(.0,.22,clampf(1.-g.cut_left/g.cut_duration,.0,1.))
	var left:=71.-50.*(1.-t)
	h.box(0,0,1600,74,Color("050d19"))
	h.box(0,817,1600,83,Color("050d19"))
	h.accent(70,47,("CONTACT LOST" if fall else "SPECIAL CONTACT")+"    /    0%d"%(index+1),tone)
	h.txt(1525,49,"A    跳过" if g.host.pad else "ENTER    跳过",17,Color("e1ecff"),true,2)
	var dim:=Color("04111def")
	h.box(left,591,498.,178.,dim)
	h.box(left,591,4,178,tone)
	h.draw_texture_rect(g.host.waves.portrait(Sheet.IDS[index].to_lower()),Rect2(left+22.,609.,108.,108.),false)
	h.txt(left+152.,635.,TYPES[index]+"    /    "+Sheet.NAMES[index],18,tone,true)
	h.txt(left+150.,689.,Sheet.IDS[index],44,Color.WHITE,true)
	h.txt(left+24.,746.,g.rival.victory if fall else ADVICE[index],20,tone,true)
	h.radio(871)
