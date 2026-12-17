extends RefCounted
## The 108 pieces in the summit sequence share one eight-face glass mesh.
const PALETTE:=[Color(2.2,1.04,.16),Color(.62,.15,.02),Color(2.71,1.82,.78),Color(1.52,.45,.08)]
var batch:=MultiMesh.new()

func build(parent:Node3D):
	var geo:=SurfaceTool.new()
	geo.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		geo.set_color(PALETTE[i%4])
		geo.add_vertex(Vector3.UP if i<4 else Vector3.DOWN)
		for j in 2:
			var angle:=(i+j)*PI*.5
			geo.add_vertex(Vector3(sin(angle),0.,cos(angle)))
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.albedo_color=Color(1.45,1.14,1.)
	geo.set_material(m)
	batch.mesh=geo.commit()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.instance_count=108
	batch.visible_instance_count=0
	var view:=MultiMeshInstance3D.new()
	view.multimesh=batch
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)

func _tip(p:Vector3,a:float,r:float,d:float,h:float)->Vector3:
	return p+Vector3((r+d)*cos(a),h-61.,(r+d)*sin(a))

func sample(f,p:Vector3,u:float):
	var t:=u-.24
	var pulse:=smoothstep(.0,.22,u)*(1.-smoothstep(.26,.48,u))
	var light:=pulse*(.51 if f.quiet else 1.)
	if t<.08:
		for i in 4:
			var a:=PI*(i*.5+.25)
			var last:=p
			for j in 11:
				var v:=j*.1
				var arc:=a+v*.36+sin(v*PI)*sin(i*4.+j*6.+u*32.)*.09
				var next:=_tip(p,arc,129.*(1.-v),.0,19.+56.*sin(v*PI)+50.*v)
				if j:f._line(last,next,.95,.95,Color(1.,.84,.448,pulse*.86),3.)
				last=next
		f.lamp(p,175.,Color(1.,.68,.187,.52*light),3.)
		f.lamp(p,208.,Color(1.,.42,.027,.28*light))
	if t<.0:return
	if t<.46:
		for i in 24:
			var a:=i*TAU/24.+.34*t
			var r:float=168.+(191.+i%4*96.)*sqrt(t)
			var left:=_tip(p,a+.055,r,23.,6.)
			var right:=_tip(p,a-.055,r,23.,6.)
			var k:=(1.-smoothstep(.06,.46,t))*.85
			f._line(_tip(p,a+.081,r,.0,.0),left,1.51,1.51,Color(1.,.396,.012,k),3.)
			f._line(left,right,1.1,1.1,Color(1.,.855,.381,k),2.5)
			f._line(right,_tip(p,a-.081,r,.0,.0),1.51,1.51,Color(1.,.41,.051,k),3.)
	var n:=0
	for i in (108 if f.level else 58):
		var big:=i<15
		var a:=2.4*i+.7
		var dt:=maxf(.0,t-(.0 if big else .094*absf(sin(i*86.))))
		var energy:=1.-exp(-dt*3.6)
		var r:=(53.+energy*(96.+189.*(.5+.5*sin(i*5.26))))*(.81 if f.quiet else 1.)
		var h:=cos(2.17*i)*16.+dt*(327.+238.*sin(94.*i))-440.*dt*dt
		if h< -96.:continue
		var size:=(8.3+4.9*cos(i*47.) if big else 1.79+1.05*cos(i*8.31))*(1.-smoothstep(.4,.82,dt))
		var arc:=a+dt*.32
		var point:=_tip(p,arc,r,.0,61.+h)
		var rot:=Basis.from_euler(Vector3(a+dt*6.4,a*.76-dt*4.1,dt*3.16+i),EULER_ORDER_XYZ)
		var stretch:=Vector3(1.,2.6 if big else 2.1,.54)*size
		batch.set_instance_transform(n,Transform3D(rot*Basis.from_scale(stretch),point))
		n+=1
		if big or i%2:
			var length_:=(63. if big else 38.)*(1.-energy*.62)
			var tail:=_tip(p,arc,r,-length_,61.+h-(.7-.85*dt)*length_)
			f._line(point,tail,1.91 if big else .95,.12,Color(1.,.436,.033,.96*(1.-smoothstep(.09,.66,dt))),2.31)
			f.lamp(point,size*(2.4 if big else 4.9),Color(1.,.623,.107,.55*(1.-smoothstep(.22,.68,dt))),3.,a+dt*3.)
	batch.visible_instance_count=n
	f.blast(p,82.,t*1.93,3)
