extends Node3D
## Real-time presentation for the combat projectile list. Neither the small
## projection nor the wings ever move the pilot, escort or target actor.
const Rhythm=preload("res://magic/cadence.gd")
const ECHO=preload("res://magic/chant_echo.gdshader")
const WINGS=preload("res://magic/chant_wings.gdshader")
const LENGTH=[21.4,18.1,19.1,15.45]
const STEPS:=22
var weave:=preload("res://magic/chant_weave.gd").new()
var prism:=preload("res://magic/chant_prism.gd").new()
var wings:MeshInstance3D
var echo:Node3D
var shells:Array[ShaderMaterial]=[]
var gold:=Color("ffb930").srgb_to_linear()
var cyan:=Color("4ce6ff").srgb_to_linear()
var ivory:=Color("fff2cf").srgb_to_linear()
var note:=-1
var weight:=.0

func _init():
	name="Constellation"
	add_child(weave)
	add_child(prism)

func thread(shot,angle:float,index:int,nova:bool):
	weave.thread(shot,angle,index,nova)

func contact(g,shot,p:Vector3):
	weave.contact(g,shot,p)

func _feathers():
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=0
	for side in [-1.,1.]:
		for j in 5:
			for i in STEPS+1:
				for v in [-1.,0.,1.]:
					st.set_uv(Vector2(float(i)/STEPS,v))
					st.set_uv2(Vector2(j,side))
					st.add_vertex(Vector3(side*float(i)/STEPS,v,j))
				if i:
					for m in [count,count+1]:
						for id in [m-3,m-2,m,m,m-2,m+1]:st.add_index(id)
				count+=3
	wings=MeshInstance3D.new()
	add_child(wings)
	wings.mesh=st.commit()
	wings.custom_aabb=AABB(Vector3.ONE*-5.,Vector3.ONE*10.)
	wings.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pigment:=ShaderMaterial.new()
	pigment.shader=WINGS
	pigment.render_priority=3
	wings.material_override=pigment

func _project(g):
	echo=Node3D.new()
	echo.name="Starlight"
	add_child(echo)
	# The proxy borrows the original indexed exterior. Use a private hinge
	# matrix for the Tomcat. No texture, model import or material duplication.
	var jet=g.hero
	for part:MeshInstance3D in jet.get_child(0).find_children("*","MeshInstance3D",true,false):
		if part.name==&"Silhouette" or not part.mesh is ArrayMesh:continue
		var local:Transform3D=jet.global_transform.affine_inverse()*part.global_transform
		if part in jet.wings:local.basis=Basis(Vector3.UP,.35*signf(local.origin.x))
		local=local.scaled(Vector3.ONE/LENGTH[jet.index])
		var m:=MeshInstance3D.new()
		m.mesh=part.mesh
		m.transform=local
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var enamel:=ShaderMaterial.new()
		enamel.shader=ECHO
		enamel.render_priority=4
		enamel.set_shader_parameter("rest",local)
		m.material_override=enamel
		shells.append(enamel)
		echo.add_child(m)

func _shine(g,p:Vector3,r:float,c:Color,a:float,kind:=0.,ang:=.0):
	g.fx._sprite(1,p,r,Color(c,a),kind,.0,1.,ang)

func _join(g,q:Basis,side:float,age:float,quiet:bool,gain:float):
	var target:="RightHand" if side>0. else "LeftHand"
	var pilot=g.pilot
	if not pilot.joints.has(target):return
	var amount:=gain*(1.-smoothstep(.89,1.22,age))
	if amount<.008:return
	var hand:Vector3=pilot.rig.to_global(pilot.rig.get_bone_global_pose(pilot.joints[target]).origin)
	var wing:=echo.to_global(Vector3(-side*.267,.026,.167))
	var pulse:=.32 if quiet else smoothstep(.0,.98,age)
	_shine(g,hand,.338,gold,amount*.76,3.,.0 if quiet else age*.42)
	_shine(g,wing,.246,cyan,amount*.81,3.)
	for s in [-1.,1.]:
		var old:=hand
		for i in range(1,19):
			var u:=i/18.
			var h:=sin(PI*u)
			var phi:=TAU*(u-pulse)
			var p:Vector3=hand.lerp(wing,u)+q.y*((.09+.13*s*cos(phi))*h)+q.z*(s*.16*h*sin(phi))
			var width:=.014+.017*(1.-smoothstep(0.,.22,absf(u-pulse)))
			g.fx._line(0,old,p,width,width,Color(gold if s>0 else cyan,amount*.75),2.36)
			if i==roundi(pulse*18.):_shine(g,p,.095,ivory,amount*.75,3.)
			old=p

func _flyby(g,q:Basis,age:float,quiet:bool,aspect:float):
	var enter:=smoothstep(.015,.27,age)
	var flight:=.0 if quiet else smoothstep(.76,1.43,age)
	var gain:=enter*(1.-smoothstep(.98,1.4,age))*weight
	if gain<.002:return
	if not echo:_project(g)
	var span:=clampf(aspect/.99,.42,1.)
	var side:=-1. if g.host.pilot else 1.
	var motion:=float(not quiet)
	var portrait:=1.-smoothstep(.44,.88,aspect)
	var x:=side*span*(2.145+1.55*portrait+motion*((1.-enter)*.73+.86*flight))
	var y:=-.43*portrait+motion*(-.5*(1.-enter)+1.56*flight+.12*sin(3.63*age))
	var z:=-.17-motion*(.28*age+8.85*flight*flight)
	var rot:=Vector3(.69+.115*motion*cos(3.1*age)-.45*flight,side*(.693-.09*motion*enter-.24*flight),side*(.46-.33*motion*(1.-enter)+.34*flight))
	var scale_:=span*(2.62+motion*(.195*enter+.79*flight))
	echo.global_transform=Transform3D(q*Basis.from_euler(rot)*scale_,g.pilot.global_position+q*Vector3(x,y,z))
	echo.show()
	for m in shells:m.set_shader_parameter("moment",Vector4(.64 if quiet else age,gain,0.,0.))
	_join(g,q,side,age,quiet,gain)
	var port:Vector4=g.Aircraft.PORTS[g.hero.index]
	for s in [-1.,1.]:
		var tint:=cyan if s==side else gold
		var amount:=gain*(1.-smoothstep(.77,1.2,age))
		var jet:=Vector3(s*port.x,port.y,port.z)
		var p:=echo.to_global((jet+Vector3.BACK*.06)/LENGTH[g.hero.index])
		_shine(g,p,.33*span,tint,amount*.69)
		_shine(g,p,.174*span,ivory,amount*.77,3.)
		for j in range(1,13):
			var u:=j/12.
			var at:=echo.to_global((jet+Vector3.BACK*u*(7.8+motion*(2.54*enter+9.*flight)))/LENGTH[g.hero.index])
			at-=g.front*(.041*sin(u*4.1))
			g.fx._line(0,p,at,.074*(1.-u)*span,.055*(1.-u),Color(tint,amount*(1.-u)*.58),2.3)
			p=at

func _open(g,q:Basis,age:float,quiet:bool,aspect:float):
	var open:=smoothstep(.68,1.36,age)
	if open<.001:return
	if not wings:_feathers()
	var phase:=.0 if quiet else Rhythm.phase(age)
	note=Rhythm.note(age)
	var beat:=pow(sin(PI*phase),2.)
	var sustain:=1. if quiet else smoothstep(1.32,2.08,age)
	var fade:=smoothstep(0.,.76,g.double)
	var breath:=.0 if quiet else sin(age*3.86)
	var strength:=weight*open*(.54 if quiet else lerpf(.87,.64,sustain)+.053*beat)
	var speed:=.0 if quiet else smoothstep(90.,305.,g.speed)
	var size:=clampf(aspect/.99,.36,1.)*(1.07-.28*sustain+.025*breath+.03*beat)*(1. if quiet else .57+.43*fade)
	var bank:=.0 if quiet else clampf(g.bank,-.68,.68)
	wings.show()
	wings.global_transform=Transform3D(q,g.pilot.global_position)
	var mat:ShaderMaterial=wings.material_override
	mat.set_shader_parameter("strength",strength)
	mat.set_shader_parameter("witch",float(g.host.pilot))
	mat.set_shader_parameter("phase",phase)
	mat.set_shader_parameter("pulse",.0 if quiet else smoothstep(.96,1.31,age))
	mat.set_shader_parameter("chord",Vector4(age,size,fade,breath))
	mat.set_shader_parameter("pose",Vector3(bank,speed,float(not quiet)))
	if strength<.01:return
	for s in [-1.,1.]:
		for j in 5:
			var t:=j*.25
			var fan:=1. if quiet else .31+.69*smoothstep(.68+.19*t,1.24+.19*t,age)*fade
			var reach:=.21+size*(2.34-1.01*t+(.23*cos(j*PI) if g.host.pilot else .1*sin(j*.99)))*(.51+.49*fan)
			var lift:float=size*(fan*((1.11 if g.host.pilot else .91)-1.67*t)+.117*breath-.17*s*bank)
			var curl:=.0 if quiet else sin(3.8*age-j*.32+1.6)*.059
			var p:=wings.to_global(Vector3(s*reach,.12+.093*(1.-2.*t)+lift+curl-.33*(1.-fan),-.06+.75*speed+.73*(1.-fan)+.12*t))
			var focus:=beat if j==(note+(2 if s>0 else 0))%5 else .0
			var amount:=strength*(.33+.51*focus)
			var tint:=gold if s<0 else cyan
			_shine(g,p,size*(.19+.19*focus),tint,amount)
			_shine(g,p,size*(.089+.138*focus),ivory,amount,3.,s*.22)
			if not j%2:
				g.fx._sprite(2,p,size*(.059+.017*focus),Color(tint,strength*.94),20. if g.host.pilot else 21.,.0,1. if g.host.pilot else 1.7,s*(1.14+.23*t)+breath*.072)
			if quiet:continue
			var u:=fposmod(age*1.78+j*.741+s*.285+1.,1.)
			p+=q*Vector3(s*.16,.123-t*.29,.71)*u
			g.fx._sprite(2,p,.039*size,Color(tint,strength*4.*u*(1.-u)),20. if g.host.pilot else 21.,.0,1.,s*age)

func draw(g):
	if echo:echo.hide()
	if wings:wings.hide()
	note=-1
	weight=.0
	if g.cut or g.down or g.phase_done or g.mission==0 and g.air.pending:
		weave.clear()
		prism.hide()
		return
	# The orbiting satellite collar carries its own glow. The casting
	# wheel behind the pilot settles after the spell, even during a duet.
	if g.human and g.magic.stamp.visible:
		var wheel=g.magic.stamp
		var elapsed:float=g.duo.simulation_time
		var skill:float=g.rider.flash
		var out:float=smoothstep(.64,1.1,1.14-g.detach) if g.detach>0. else 1.
		wheel.rotation.z=elapsed*.79+g.bank
		wheel.scale=Vector3.ONE*(2.14+.25*sin(elapsed*1.2)+.66*skill)
		wheel.material_override.set_shader_parameter("intensity",(.081+.156*g.rider.fire+.35*skill)*out)
	weave.draw(g)
	prism.draw(g)
	if g.double<=.0 or not g.human or g.duo.recall or g.detach>0. or g.return_t>0.:return
	var age:float=Rhythm.DURATION-g.double
	var cast:float=1. if g.flash>0. else g.rider.flash
	weight=(1.-.68*cast)*(1.-smoothstep(.02,.37,g.tracker.look))*smoothstep(0.,.085,age)*smoothstep(0.,.39,g.double)
	if weight<.001:return
	var quiet:bool=not g.host.hud_shake
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	var q:Basis=g.rider.basis
	if age<1.41:_flyby(g,q,age,quiet,aspect)
	_open(g,q,age,quiet,aspect)
