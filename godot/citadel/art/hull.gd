extends Node3D
## All contacts and hinge pivots are in the moving shrine's local space.
## The parent owns the slide, pitch and descent, including cutscene skips.
const Source:=preload("res://scenery/fortress.gd")
const Hardware:=preload("res://citadel/art/hardware.gd")
const Ward:=preload("res://citadel/art/ward.gd")
const Wreck:=preload("res://citadel/art/wreck.gd")
const Embers:=preload("res://citadel/art/embers.gd")
var wreck:=Wreck.new()
var embers:=Embers.new()
var wards:Array[Ward]=[]
var scars:Array[MeshInstance3D]=[]
var broken_at:=[-1.,-1.,-1.,-1.]
var contacts:Array[Vector4]=[]
var field:=ShaderMaterial.new()
var membrane:MeshInstance3D
var shell:Node3D
var wheel:MeshInstance3D
var iris:MeshInstance3D
var sigil:MeshInstance3D
var halo:MeshInstance3D
var lock:MeshInstance3D
var loss_at:=-1.

func setup(g):
	name="Citadel"
	Hardware.new().prepare()
	shell=g.boss.body.get_node("FlyingShrine")
	for m in shell.get_children():
		if m is MultiMeshInstance3D:
			# The baked preview ends with placeholder glows over all five
			# sockets. In a campaign only the two outer stations and the
			# heart contain live jewels. Their light follows the guard.
			var lights:MultiMesh=m.multimesh
			for i in lights.instance_count:
				var data:=lights.get_instance_custom_data(i)
				if data.g==4.:
					lights.visible_instance_count=i
					break
				if data.g==3.:
					data.r*=.72
					lights.set_instance_custom_data(i,data)
					lights.set_instance_color(i,lights.get_instance_color(i)*.56)
		if not m is MeshInstance3D: continue
		if m.mesh==Source.WHEEL: wheel=m
		elif m.mesh==Source.IRIS: iris=m
		elif m.mesh is QuadMesh:
			if m.position.z<0.: sigil=m
			elif m.position.z>200.: lock=m
			elif is_zero_approx(m.position.x): halo=m
			else: m.visible=false
	for node in [wheel,iris,sigil,halo,lock]:
		node.material_override.set_shader_parameter("spin",.0)
	# The rear sigil fades for a few tenths after the body partitions.
	sigil.reparent(self,false)
	var stars=sigil.material_override.get_shader_parameter("disc")
	var gold=lock.material_override.get_shader_parameter("disc")
	for i in g.bastion.seals.size()+1:
		var stone:=Ward.new()
		var unit=g.boss if i==2 else g.bastion.seals[i if i<2 else i-1]
		add_child(stone)
		stone.build(i if i<3 else i-3,unit.station,stars,gold)
		wards.append(stone)
		if i!=2:
			var scar:=Hardware.part(self,Hardware.scar,unit.station,Hardware.finish)
			scar.visible=false
			scars.append(scar)
	var bubble:=SphereMesh.new()
	bubble.radius=1.
	bubble.height=2.
	bubble.radial_segments=72
	bubble.rings=52
	field.shader=preload("res://citadel/art/field.gdshader")
	field.render_priority=2
	membrane=Hardware.part(self,bubble,Vector3.ZERO,field)
	membrane.scale=Vector3(583,227,271)
	add_child(wreck)
	add_child(embers)
	embers.build(g)
	advance(g,.0)

func strike(g,u,magic:bool,broken:bool):
	if u.kind not in ["SEAL","FORTRESS"] or g.bastion.lost:return
	var id:int=2 if u==g.boss else u.socket+int(u.socket>=2)
	var t:float=g.bastion.age
	wards[id].impact=1.
	var ruined:bool=id!=2 and u.hp<=.0
	if ruined:
		broken_at[u.socket]=t
		wards[id].hide()
	var surge:bool=broken or ruined
	var p:Vector3=u.station
	if not surge and not contacts.is_empty():
		var previous:=contacts.front() as Vector4
		if previous.x==p.x and previous.y==p.y and t-previous.z<.215:return
	contacts.push_front(Vector4(p.x,p.y,t,(-1. if magic else 1.)*(1.4 if surge else .96)))
	if contacts.size()>3:contacts.pop_back()

func _weave(g,t:float,exposed:float,quiet:bool):
	var ship=g.bastion
	var stress:=1.-clampf(g.boss.guard/maxf(.001,g.boss.armor),.0,1.)
	var power:=(.16+.18*maxi(0,2-ship.down))*(1.-.68*exposed)*(1.-.27*stress)
	var timer:float=g.boss.armor_time
	var opening:=smoothstep(.0,.47,9.-timer)*smoothstep(.0,1.,timer)
	var feed:=Vector2.ONE
	for i in 2:
		if broken_at[i]>=.0:feed[i]=1.-smoothstep(.0,.84,t-broken_at[i])
	var pulses:=PackedVector4Array()
	for i in 3:
		var hit:=Vector4(.0,.0,-1.,.0)
		if i<contacts.size():
			hit=contacts[i]
			hit.z=t-hit.z
		pulses.append(hit)
	field.set_shader_parameter("power",power)
	field.set_shader_parameter("charge",g.storm_pattern.charge)
	field.set_shader_parameter("strain",stress)
	field.set_shader_parameter("opening",maxf(exposed,opening))
	field.set_shader_parameter("feed",feed)
	field.set_shader_parameter("clock",.0 if quiet else t)
	field.set_shader_parameter("reduced",.43 if quiet else 1.)
	field.set_shader_parameter("contact",pulses)

func advance(g,dt:float):
	var ship=g.bastion
	var quiet:bool=not g.host.hud_shake
	if ship.lost and loss_at<.0: loss_at=ship.age
	var fall:float=ship.sink
	var t:float=loss_at+fall if ship.lost else ship.age
	var phase:=Wreck.phase(fall)
	var exposed:=clampf(ship.open,.0,1.)
	var life:=clampf(g.boss.hp/maxf(.001,g.boss.health),.0,1.)
	wreck.prepare(false)
	wreck.place(t,phase)
	shell.visible=not wreck.visible
	membrane.visible=not ship.lost
	for node in [iris,lock,halo]:
		node.visible=not ship.lost and not g.boss.offline
	sigil.visible=phase<.36
	sigil.rotation.z=-t*.068
	var strength:=(.46+.26*life)*(1.-.37*exposed)*(1.-smoothstep(.125,.36,phase))
	sigil.material_override.set_shader_parameter("tint",Vector3(1.25,.082,.039)*strength/.72)
	if not ship.lost:
		_weave(g,t,exposed,quiet)
		wheel.basis=Basis.from_euler(Vector3(.04,0,t*.081),EULER_ORDER_XYZ)
		iris.rotation.z=t*.33
		lock.rotation.z=t*.33
		lock.material_override.set_shader_parameter("tint",Vector3(3.2,1.45,.33)*.12)
		halo.rotation.z=-t*.31
		var glow:=Vector3(1.,.105,.018).lerp(Vector3(1.,.407,.017),exposed)
		halo.material_override.set_shader_parameter("tint",glow*2.1*(.46-.31*exposed))
	embers.begin(g,t)
	for i in wards.size():
		var jewel:=wards[i]
		var socket:=i if i<2 else i-1
		var unit=g.boss if i==2 else ship.seals[socket]
		jewel.visible=not ship.lost and not unit.offline and unit.alive and (i==2 or broken_at[socket]<.0)
		if jewel.visible:
			jewel.update(unit,t,dt,quiet)
			var tint:Vector3=jewel.jewel.get_shader_parameter("tint")
			var p:=jewel.global_transform*Vector3(0,0,.60)
			embers.jewel(p,jewel.radius,Color(tint.x*.263,tint.y*.263,tint.z*.263),jewel.impact,jewel.phase)
		if i!=2 and broken_at[socket]>=.0:
			var mark:=scars[socket]
			mark.visible=true
			mark.transform=Transform3D(Basis(Vector3.BACK,1.65*i),unit.station)
			if wreck.visible and i<2:mark.transform=wreck.pieces[2+i].transform*mark.transform
			if i<2:embers.vent(mark,i,t-broken_at[i],fall,ship.q)
	if ship.lost:embers.collapse(wreck,phase,ship.center,ship.q)
	embers.finish()
