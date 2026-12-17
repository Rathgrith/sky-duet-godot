extends RefCounted
## Osprey. Fixed root fairings hold the two winches. Wings and talons move
## around their own pivots while the line sockets stay in fuselage space.
const Trim=preload("res://ferry/chorus/plumes.gd")
const SOCKET:=Vector3(12.5,-3.3,-8.4)
const UP:=Vector3.UP
const AFT:=Vector3.BACK
static var sections:={}

static func display(u,time:float,power:float)->Node3D:
	var body=u.body
	var rig:=body.get_node_or_null("Osprey") as Node3D
	if not rig:
		rig=Node3D.new()
		rig.name="Osprey"
		body.add_child(rig)
		Trim.finish_hull(body,3)
		body.get_node("Airframe").scale=Vector3(1.68,1.16,1.68)
		if not sections:
			sections={"collar":_collar(),"fin":_fin(),"talon":_talon()}
		for i in 2:
			var side:=2.*i-1.
			for tag in ["collar","fin","talon"]:
				var panel:=MeshInstance3D.new()
				panel.name=tag+str(i)
				panel.mesh=Trim.paired(sections[tag],i)
				panel.material_override=body.lacquer
				panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if tag=="fin":panel.position=Vector3(16.5*side,2.46,1.)
				if tag=="talon":panel.position=SOCKET*Vector3(side,1.,1.)
				rig.add_child(panel)
	var f:=smoothstep(.0,1.,power)
	for i in 2:
		var s:=2.*i-1.
		var hinge:=rig.get_child(3*i+1) as MeshInstance3D
		var hook:=rig.get_child(3*i+2) as MeshInstance3D
		hinge.rotation=Vector3(.0,s*(-.76+.95*f),s*(.28-.59*f+.037*sin(time*2.2)))
		hook.rotation.x=.48-1.02*f
	return rig

static func _collar()->ArrayMesh:
	var k=Trim.kit(3)
	Trim.blade(k,Vector3(1.,2.,-12.),Vector3(21.,1.1,8.),Vector3(0.,1.3,-2.),7.7,"pearl","paint","edge",true)
	for j in 3:
		var p:=Vector3(2.+1.9*j,3.2+.64*j,-19.+j*3.)
		Trim.blade(k,p,p+Vector3(11.6,.0,14.9),Vector3(-1.,.77,1.),2.4,"pearl","pearl","gold")
	k.rod(Vector3(16.5,-1.,1.),Vector3(16.5,4.,1.),3.37,"dark",3.37,12)
	k.rod(Vector3(16.5,4.,1.),Vector3(16.5,4.4,1.),3.57,"gold",3.06,12)
	k.rod(Vector3(16.5,4.4,1.),Vector3(16.5,4.8,1.),2.8,"paint",2.62,12)
	k.rod(SOCKET+AFT*13.,SOCKET+UP*2.,2.59,"paint",1.83,10)
	k.rod(SOCKET-UP*.21,SOCKET+UP*3.15,1.99,"metal",2.12,10)
	k.ring(SOCKET,1.8,.43,"edge",Vector3(PI*.5,0.,0.))
	Trim.blade(k,Vector3(10.,.0,7.),Vector3(22.,4.,29.),Vector3(1.2,.3,1.),3.68,"gold","paint","edge",true)
	return Trim.cast(k)

static func _fin()->ArrayMesh:
	var k=Trim.kit(3)
	Trim.blade(k,Vector3(-1.,0.,.0),Vector3(28.,2.6,7.7),Vector3(1.,5.,-4.),6.37,"gold","paint","edge",true)
	Trim.blade(k,Vector3(.0,-.5,3.),Vector3(24.,1.3,15.),Vector3(-1.,3.9,-3.),5.19,"paint","shade","pearl",true)
	Trim.blade(k,Vector3(.0,-.5,7.),Vector3(16.,1.2,20.),Vector3(1.,2.,-1.),4.4,"pearl","paint","gold",true)
	return Trim.cast(k)

static func _talon()->ArrayMesh:
	var k=Trim.kit(3)
	for s in [-1.,1.]:
		var p:=Vector3(s*.78,.0,.0)
		var q:=p+Vector3(s*.25,-3.4,-5.9)
		var end:=q+Vector3(.0,-1.73,3.16)
		k.rod(p,q,1.13,"metal",.69,7)
		k.rod(p.lerp(q,.65),q,.89,"gold",.69,7)
		k.rod(q,end,.71,"gold",.31,7)
		k.rod(end,end+Vector3(.0,.88,1.18),.38,"ivory",.035,5)
	return Trim.cast(k)
