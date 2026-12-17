extends RefCounted
## One paused encounter, sampled from the final pose of the actual contact.
## Cut time drives both the camera and the five separately painted fragments.
const Flames:=preload("res://citadel/art/embers.gd")
const SPLIT:=.64
const PIVOT:=[Vector3.ZERO,Vector3(-.54,.045,.18),Vector3(.54,.045,.18),Vector3(0,.14,.32),Vector3(0,.01,-.36)]
const FLY:=[Vector3(.14,-.17,-.22),Vector3(-1,.68,.44),Vector3(1,.31,-.05),Vector3(-.39,.99,1.25),Vector3(.25,-.38,-.92)]
const AXIS:=[Vector3(.36,.08,.94),Vector3(.41,.28,-.85),Vector3(.6,.33,.78),Vector3(-.97,-.65,.21),Vector3(-.87,.09,-.19)]
const RATE:=[2.67,4.17,3.5,5.37,2.83]
static var panels:Dictionary={}
var active:=false
var points:=0
var body:Node3D
var flames:Flames
var pieces:Array[Node3D]=[]
var hidden:Array[Node3D]=[]
var at:=Transform3D.IDENTITY
var split:=Transform3D.IDENTITY
var speed:=Vector3.ZERO
var crown:=false
var side:=1.
var felon:=false

func _path(t:float)->Vector3:
	return at*Vector3(side*5.*t*t,-27.*t*t,-64.*t)

func _pose(t:float)->Basis:
	return at.basis*Basis.from_euler(Vector3(-.77*t*t,-.26*t*side,side*(.21+2.75*t*t)))

func _tip(t:float)->Vector3:
	return _path(t)+_pose(t)*Vector3(-side*4.,1.25,8.)

func _panel(mesh:Mesh,s:int,local:Transform3D)->Array:
	var key:=[mesh,s]
	if panels.has(key):return panels[key]
	# Keep model-space coordinates intact. Both fin art and numbers are
	# projected by the live unit's paint shader in this coordinate frame.
	var a:=mesh.surface_get_arrays(s)
	var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(verts.size()))
	var bins:=[PackedInt32Array(),PackedInt32Array(),PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
	for n in range(0,ids.size(),3):
		var p:=local*((verts[ids[n]]+verts[ids[n+1]]+verts[ids[n+2]])/3.)
		var k:=(1 if p.x<.0 else 2) if absf(p.x)>3.4+.1*p.z else 3 if p.z>4.8 or p.y>1.1 else 4 if p.z< -2.7 else 0
		for j in 3:bins[k].append(ids[n+j])
	var result:=[]
	for i in 5:
		if bins[i].is_empty():continue
		a[Mesh.ARRAY_INDEX]=bins[i]
		var shape:=ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		result.append([i,shape])
	panels[key]=result
	return result

func _assemble():
	for i in 5:
		var node:=Node3D.new()
		flames.add_child(node)
		node.hide()
		pieces.append(node)
	var carrier:=body.get_node("Formation") as Node3D
	for m:MeshInstance3D in carrier.get_child(0).find_children("*","MeshInstance3D",true,false):
		if m.name==&"Silhouette":continue
		var local:=carrier.transform.affine_inverse()*body.global_transform.affine_inverse()*m.global_transform
		for s in m.mesh.get_surface_count():
			for pair in _panel(m.mesh,s,local):
				var part:=MeshInstance3D.new()
				part.mesh=pair[1]
				part.material_override=m.get_active_material(s)
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				part.transform=carrier.transform*local
				pieces[pair[0]].add_child(part)

func begin(g,u,score:int):
	if u.kind not in ["CROWN","GUARD"]:return
	if active:clear(g)
	active=true
	points=score
	body=u.body
	at=body.transform
	# Cut both motors. Their normal flight nozzles intersect the falling
	# plume in the close orbit, and the five pieces omit these lamps.
	for light in body.get_node("Formation").get_children().slice(1):
		light.hide()
	crown=u.kind=="CROWN" and u.site==0
	felon=u.body.index==4
	side=-1. if u.site%2 else 1.
	split=Transform3D(_pose(SPLIT),_path(SPLIT))
	speed=at.basis*Vector3(side*5.*1.281,-27.*1.281,-64.)/1.82
	flames=Flames.new()
	g.add_child(flames)
	flames.build(g)
	_assemble()
	var actors:=[g.hero,g.pilot,g.fx,g.vapour,g.portal,g.sigil._plane]
	for other in g.friends+g.enemies:
		if other.alive:actors.append(other.body)
	for node in actors:
		if is_instance_valid(node) and node.visible and node!=body:
			hidden.append(node)
			node.hide()
	sample(g,.0)

func _point(i:int,t:float)->Vector3:
	var drag:=.52 if i==0 or i==4 else .97
	var travel:=(1.-exp(-drag*t))/drag
	var v:Vector3=FLY[i]
	if i==1 or i==2:v.y+=v.x*.31*side
	else:v.x*=side
	return split*(PIVOT[i]*15.+v*(31.*travel))+speed*travel-Vector3.UP*(17.*t*t)

func _plume(i:int,t:float):
	var w:=.76 if i==3 else 1.24
	var head:=floori(t*22./.49)
	for j in range(head,maxi(0,head-22)-1,-1):
		var born:=j*.49/22.
		var age:=(t-born)/.49
		var a:=(1.-smoothstep(.4,1.,age))*(1.-smoothstep(.4896,.68,born))
		if a<.012:continue
		var seed:=i*17.+j*1.81
		var p:=_point(i,born)+w*age*Vector3(.88*sin(seed*2.77)+2.8,.84*sin(seed*1.8)+3.65*age,cos(seed*4.71))
		var r:=w*(.62+1.82*sqrt(maxf(.0,age)))*(1.+.22*sin(seed*3.37))
		flames._smoke(p,r,Color(Color("2c2632" if j%2 else "403944").srgb_to_linear(),.77*a),seed+.56*age,.84)
		if age<.37:
			var heat:=pow(1.-age/.37,2)*a
			flames.lamp(p,r*.92,Color(1.,.086,.003,heat*.91),11.,seed+age*2.,1.6)
			if age<.16:flames.lamp(p,r*.53,Color(1.,.51,.051,heat*.78))
	var strength:=1.-smoothstep(.3944,.68,t)
	var tip:=_point(i,t)
	flames.lamp(tip,w*1.06,Color(1.,.413,.056,strength*.8))
	flames._line(tip,_point(i,maxf(0.,t-.056)),w*.31,w*.038,Color(1.,.32,.025,strength),2.2)

func _trail(t:float):
	for i in 48:
		var k:=floorf(t/.009)*.009-i*.009
		if k<-.13 or k>SPLIT:continue
		var age:=t-k
		var p:=_tip(k)+Vector3.UP*age*(4.+3.*sin(k*67.))
		flames._smoke(p,1.31+14.*age,Color(.018,.014,.023,.89*(1.-age*1.9)),k*31.)
		flames.lamp(p,1.51+8.*age,Color(1.,.098 if i%4 else .534,.009,exp(-age*20.)),11.,k*71.)
	if t>=SPLIT:return
	var source:=_tip(t)
	var q:=_pose(t)
	var flash:=flames.flashes[0]
	flames.lit=1
	flash.show()
	flash.position=source+q.y*2.
	flash.omni_range=12.
	flash.light_energy=3.1+.59*cos(t*114.)
	flames.lamp(source,3.67,Color(1.,.156,.006,.85))
	flames.lamp(source,4.7,Color(1.,.58,.18,.64),3.)
	for i in 26:
		var r:=fposmod(i/26.+t*4.,1.)
		var p:=source+q*Vector3(sin(i*35.)*6.*r,sin(i*21.)*4.*r,r*19.)
		flames._line(p,p-q.z*(.5+2.*r),.04,.01,Color(1.,.48,.076,1.-r),3.)

func sample(g,_dt:float):
	if not active:return
	var t:=clampf(1.-g.cut_left/g.cut_duration,0.,1.)
	var sweep:=t if g.host.hud_shake else .32+.34*t
	var arc:float=side*((-2.58+2.25*sweep) if crown else (-.74-1.19*sweep) if felon else (-1.99+1.31*sweep))
	var aspect:float=g.cam.get_viewport().get_visible_rect().size.aspect()
	var dist:=(1.09 if crown else 1.)*maxf(1.,1.52/aspect)
	var center:=_path(minf(.74,t))
	g.cam.position=center+at.basis*Vector3(43.*sin(arc),7.+21.*t if crown else 15.+18.*t,43.*cos(arc))*dist
	g.cam.look_at(center+Vector3.UP*1.45)
	if g.host.hud_shake:g.cam.rotate_object_local(Vector3.BACK,side*(.11-t*.26))
	g.cam.fov=38.+9.*t+10.*smoothstep(.62,.85,t)
	flames.begin(g,t*g.cut_duration)
	body.visible=t<SPLIT
	body.transform=Transform3D(_pose(t),_path(t))
	_trail(t)
	var elapsed:=(t-SPLIT)*1.82
	for i in 5:
		pieces[i].visible=elapsed>=.0
		if elapsed<.0:continue
		var spin:=side*(elapsed+.54*(1.-exp(-elapsed*2.45)))
		var rot:=split.basis*Basis(AXIS[i].normalized(),spin*RATE[i])
		pieces[i].transform=Transform3D(rot,_point(i,elapsed)-rot*PIVOT[i]*15.)
		if i:_plume(i,elapsed)
	flames._fireball(_path(.65),13.,(t-.62)*1.54,2)
	flames._fireball(_path(.72),8.7,(t-.72)*2.48,4)
	flames.bloom(_path(.647),12.,(t-.62)*2.34,1)
	flames.bloom(_path(.72),8.6,(t-.72)*2.46,7)
	flames.finish()

func clear(_g):
	if not active:return
	for node in hidden:
		if is_instance_valid(node):node.show()
	hidden.clear()
	pieces.clear()
	for node in [body,flames]:
		if is_instance_valid(node):
			node.hide()
			if not node.is_queued_for_deletion():node.queue_free()
	body=null
	flames=null
	active=false
	points=0
