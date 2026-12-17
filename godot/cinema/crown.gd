extends RefCounted
## Formation, port-fin insert, and tracking pass. All poses, including
## wake history, can be reconstructed from elapsed time without pre-roll.
const RUN := 181.
const BADGE := .275
const PORTRAIT := .41
const SKIN := preload("res://cinema/crown.gdshader")
const CREST := preload("res://cinema/crest.res")
const CODES := preload("res://cinema/codes.res")
var root: Node3D
var jets: Array[Node3D] = []
var skins := []
var frame := Basis.from_euler(Vector3(.066,1.936,0))
var hub := Vector3.ZERO
var moon := false
var dim := 1.

func _paint(jet,mat):
	for part in jet.get_child(0).find_children("*","MeshInstance3D",true,false):
		if part.name==&"Silhouette": continue
		for i in part.mesh.get_surface_count(): part.set_surface_override_material(i,mat)

func build(g,scene):
	root=scene
	moon=g.host.night
	dim=1. if g.host.hud_shake else .69
	for i in 3:
		var mat:=ShaderMaterial.new()
		mat.shader=SKIN
		mat.set_shader_parameter("tailArt",CREST)
		mat.set_shader_parameter("crownCodes",CODES)
		mat.set_shader_parameter("crownNo",i+1)
		var jet=g.Aircraft.make_jet(4,2)
		_paint(jet,mat)
		root.add_child(jet)
		jets.append(jet)
		skins.append(mat)
	for u in g.enemies:
		if u.alive and u.kind=="CROWN" and u.site in [0,1,2] and u.body.index==4:
			_paint(u.body,skins[u.site])

func _pose(idx:int,t:float,d:float) -> Transform3D:
	if not idx:
		var u=t/d
		var roll=.064+.31*smoothstep(.117,.324,u)+.38*smoothstep(.40,.79,u)+1.11*smoothstep(.787,1.004,u)
		return Transform3D(Basis(Vector3.BACK,roll),Vector3.ZERO)
	var port:=idx==1
	var side:=-1. if port else 1.
	var start:=.686 if port else .792
	var plane:=.394 if port else -.344
	var a:=maxf(0.,t-start)*1.27
	var travel:=RUN/1.27*(1.-cos(a))
	var pull:=smoothstep(start-.249,start+.141,t)
	var p:=Vector3(side*(20.5+cos(plane)*travel),(4.8 if port else -3.95)+sin(plane)*travel,(15. if port else 21.)+RUN/1.27*(a-sin(a)))
	var heading:=side*atan2(cos(plane)*sin(a),cos(a))
	var rot:=Vector3(asin(sin(plane)*sin(a)),-heading,.064-side*1.117*pull)
	return Transform3D(Basis.from_euler(rot),p)

func _fly(g,idx:int,t:float,u:float,strength:float):
	var jet=jets[idx]
	var pose=_pose(idx,t,g.cut_duration)
	jet.transform=Transform3D(frame,hub)*pose
	var pull:=smoothstep(.739,.907,u) if not idx else smoothstep(.437,.827,t) if idx==1 else smoothstep(.543,.933,t)
	jet.time=t
	jet.thrust=.52+.46*pull
	g.Aircraft.animate_unit(jet,0.,0.,false)
	var fx=g.fx
	var tint:=Color("89beef" if moon else "fff3db")
	for side in [-1.,1.]:
		fx._sprite(1,jet.transform*Vector3(1.522*side,-.066,9.13),2.72+.41*pull,Color("9756ff73"),0.,0.)
		fx._sprite(1,jet.transform*Vector3(7.45*side,.033,4.95),1.52,Color("ff531b9e" if side<0 else "71efff9e"),3.,0.)
		if strength<.01: continue
		for k in range(0,41,1 if g.host.quality else 2):
			var a=k*2.399
			var f=fposmod(k*.414+t*2.12,1.)
			var span=1.81+4.39*k/40.
			var p=jet.transform*Vector3(side*span,.59+.31*f+.12*sin(2*a),span*.79-2.78+f*(4.25+1.01*pull))
			fx._sprite(2,p,.83+.89*f,Color(tint,strength*(.068+.027*pull)*sin(PI*f)),2.,0.,.59,a+t*.31)
	var prev=[Vector3.ZERO,Vector3.ZERO]
	for j in 22:
		var f:=j/21.
		var age:=f*.56
		var at:=_pose(idx,t-age,g.cut_duration)
		at.origin.z+=age*RUN
		for n in 2:
			var swirl=f*.139*strength
			var tip:=Vector3((n*2-1)*(7.45+swirl*sin(f*17)),.033+swirl*cos(f*17),4.95)
			var p:=hub+frame*(at*tip)
			if j:
				var w:=(1.-f)*(.19+.45*strength+.12*pull)
				fx._line(3,prev[n],p,.066+f*.13,.07+f*.13,Color(tint,w),1.23)
				if strength>.08:
					fx._line(3,prev[n],p,.17+.79*f,.19+.79*f,Color(tint,w*.25*strength),1.26)
					fx._sprite(2,p,.36+f*1.32,Color(tint,.23*w*strength),2.,0.,.84,f*8.54+t*.41)
			prev[n]=p

func _clearing(fx,t):
	for k in 44:
		var a=k*2.39996
		var z=(t-.28)*RUN+36*sin(1.4*a)
		var x=(1 if k%2 else -1)*(4+absf(sin(a))*35+smoothstep(-7,45,z)*9)
		var y=-6+9*cos(a*1.365)+minf(0,-z*.182)
		var shade=Color("5a78b8" if k%3 else "a79bcd") if moon else Color("e9d6c9" if k%3 else "c0cee5")
		fx._sprite(2,hub+frame*Vector3(x,y,z),12+(k%6)*2.71,Color(shade,.291*(1.-smoothstep(31,170,z))*dim),2.,0.,.8,a+t*.23)

func _look(cam,eye,focus,fov,roll):
	cam.position=eye
	cam.look_at(focus,Vector3.UP)
	cam.rotate_object_local(Vector3.BACK,roll)
	cam.fov=fov

func sample(g,t:float,u:float):
	var cam=g.cam
	var aspect:=16./9.
	var span=(u-.5)*RUN*g.cut_duration
	hub=frame*Vector3(0,0,-span)+Vector3(1250-(g.time+t)*9,5520,3100-(g.time+t)*2)
	var wake=(1.-smoothstep(.078,.225,u))*.91+smoothstep(.736,.919,u)
	_fly(g,0,t,u,wake*dim)
	var local:=jets[0].transform
	var pearl:=Color("c2eeff" if moon else "ffedd6")
	for i in [1,2]:
		jets[i].visible=u<BADGE
		if jets[i].visible: _fly(g,i,t,u,.86*dim)
	if u<BADGE:
		_clearing(g.fx,t)
		var f:=u/BADGE
		var depth:=(105.-35.*f-46.*f*f)*1.74/aspect
		var eye:=hub+frame*Vector3(depth*(.235-.654*f),depth*(.175-.053*f),-depth)
		_look(cam,eye,hub+frame*Vector3(0,.48,3.*(1.-f)),31.-3.*f,.052-.158*f)
		var flash=4*smoothstep(.066,.175,u)*(1.-smoothstep(.095,.226,u))
		g.fx._sprite(1,hub+frame*Vector3(-1.16,1.15,-5.38),2.62,Color(pearl,.53*dim*flash),3.,0.,.43,-.03)
	elif u<PORTRAIT:
		var f:=(u-BADGE)/(PORTRAIT-BADGE)
		var offset:=Vector3(-1,.024+.16*f,.134-.418*f).normalized()*(5.74+.94*f)
		_look(cam,local*(Vector3(-3.455,1.46,6.97)+offset),local*Vector3(-3.455,1.39,7.58-1.19*f),35.3+5.*f,.073-.126*f)
		var key:=smoothstep(.02,.49,f)*(1.-smoothstep(.52,.88,f))
		g.fx._sprite(1,local*Vector3(-3.935,2.556,7.7-f*.75),1.22,Color(pearl,.94*dim*key),3.,0.,.27,-.016)
	else:
		var f:=(u-PORTRAIT)/(1.-PORTRAIT)
		var flyby:=smoothstep(.757,1,u)
		var pace:=smoothstep(.401,.85,u)
		cam.fov=33.3+1.73*pace+8.8*flyby
		cam.basis=Basis.from_euler(Vector3(-.134+.103*pace+.094*flyby,-.55+.628*pace+1.06*flyby,-.043+.109*pace-.22*flyby))
		var tangent:=tan(deg_to_rad(cam.fov*.5))
		var base:=maxf(31.8,20.4/(.567*aspect*2.*tangent))
		var depth:=base*(.953+.012*pace)-4.7*flyby+10.8*flyby*flyby
		var x:=.657+.027*(1.-f)-.787*flyby
		var y:=.478-.012*(1.-f)+.023*flyby
		cam.position=hub+cam.basis*Vector3(depth*tangent*aspect*(1.-2.*x),depth*tangent*(2.*y-1.),depth)
		var blaze=smoothstep(.43,.512,u)*(1.-smoothstep(.502,.587,u))
		g.fx._sprite(1,local*Vector3(-.29,1.31,-5.48),1.74,Color(pearl,.58*blaze*dim),3.,0.,.55,.054)
