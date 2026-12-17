extends RefCounted
## World-space flash pool from src/battle-light.js. Keep all twelve sources
## alive even when a different three are visible this frame. Uses sortie
## simulation seconds, so slow motion and pause do not detach the light.

# Peak, linear tint, extent in metres, lifetime.
const DETONATION=[2.8,Vector3(1,.255,.042),325.,1.39]
const TOWER=[3.3,Vector3(1,.299,.058),485.,1.66]
const VEHICLE=[2.4,Vector3(1,.234,.036),167.,1.06]
const AIR=[2.48,Vector3(1,.298,.084),406.,1.13]
const ELITE=[3.05,Vector3(1,.32,.092),525.,1.43]
const IMPACT=[1.42,Vector3(1,.425,.149),180.,.39]
const SPARK=[.49,Vector3(1,.49,.17),75.,.19]
const REIMU=[.98,Vector3(1,.143,.256),127.,.32]
const MARISA=[1.07,Vector3(1,.655,.134),139.,.32]
const SHORT=[1.68,Vector3(.201,.684,1),232.,.57]
const MAGIC=[1.83,Vector3(.76,.201,1),263.,.59]

class Flash:
	var uid:=0
	var strike:=false
	var profile:Array
	var at:=0.
	var intensity:=0.
	var start:=Vector3.ZERO
	var velocity:=Vector3.ZERO
	var member:WeakRef
	var local:=Vector3.ZERO
	var hinge:=0
	var rank:=0.
	var sphere:=Vector4.ZERO
	var rgb:=Vector3.ZERO

var spheres:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
var radiance:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var pool:Array[Flash]=[]
var active:Array[Flash]=[]
var age:=-1.
var probes:={}
var precise:=0

func _init():
	for i in 12:pool.append(Flash.new())

func reset():
	age=-1.
	precise=0
	active.clear()
	for p in pool:
		p.intensity=0.
		p.member=null
	spheres.fill(Vector4.ZERO)
	radiance.fill(Vector3.ZERO)

func _emit(t:float,u,profile:Array,point:Vector3,velocity:Vector3,strike:bool)->Flash:
	if t<age:reset()
	age=t
	var uid:int=u.get_instance_id()
	var slot:Flash
	for p in pool:
		if p.intensity and t-p.at>=p.profile[3]:
			p.intensity=0.
			p.member=null
		if p.intensity and uid==p.uid:
			# Upgrade the existing flash when a hull shatters or falls.
			if strike and not p.strike:return null
			slot=p
			break
		if not slot or slot.intensity>p.intensity:slot=p
	if slot.intensity>profile[0] and slot.uid!=uid:return null
	slot.uid=uid
	slot.at=t
	slot.strike=strike
	slot.profile=profile
	slot.intensity=profile[0]
	slot.start=point
	slot.velocity=velocity*(.75 if strike else .42)
	slot.member=null
	slot.hinge=0
	return slot

func kill(g,u,point:Vector3):
	var profile:=AIR
	if u.kind in ["CROWN","GUARD","FORTRESS","SEAL"]:profile=ELITE
	elif u.kind=="CORE":profile=TOWER
	elif not u.air and u.deck_id<0 and u.kind!="GATE":
		profile=VEHICLE if u.radius<22. else DETONATION
	_emit(g.duo.simulation_time,u,profile,point,u.vel,false)

func hit(g,u,covered:bool,spell:bool,heavy:bool,where):
	if u.hp<=0. or u.retreat:return
	var t:float=g.duo.simulation_time
	var broken:bool=covered and u.guard<=0.
	if not heavy and not broken and t>=u.light_at and t-u.light_at<=.046:return
	u.light_at=t
	var point:Vector3=g.aim(u)
	if broken:
		_emit(t,u,MAGIC if g.aegis.magic(u) else SHORT,point,Vector3.ZERO,false)
		return
	var profile:=IMPACT if heavy else (MARISA if g.host.pilot else REIMU) if spell else SPARK
	var slot:=_emit(t,u,profile,where if where!=null else point,u.vel,true)
	if not slot or not u.air:return
	var dir:Vector3=slot.start-u.pos
	if dir.length_squared()<.01:dir=g.pos-u.pos
	if dir.length_squared()<1.e-8:dir=Vector3.UP
	dir=u.body.basis.orthonormalized().inverse()*dir.normalized()
	var r:=clampf(u.radius,4.,64.)
	slot.member=weakref(u)
	slot.local=dir*(.49*r/sqrt(1.+15.*dir.y*dir.y))
	if precise<3 and u.pos.distance_squared_to(g.pos)<1650.*1650.:
		precise+=1
		_surface(u.body,dir,2.5*r+12.,slot)

# A local read-only mesh query. Reuse each model's acceleration structure
# across the formation and leave physics space and damage tests untouched.
# UV2 separates rigid fuselage, two moving wings, and the rotating disc.
# Cache a tree per rigid part once. The bases come directly from enamel's
# current uniforms, including the reduced-motion pose.
func _trees(mesh:Mesh,animated:bool)->Dictionary:
	if probes.has(mesh):return probes[mesh]
	var groups:={}
	if animated:
		var arrays:=mesh.surface_get_arrays(0)
		var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var tags:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in range(0,ids.size(),3):
			var hinge:=roundi(tags[ids[i]].x)
			if not groups.has(hinge):groups[hinge]=PackedVector3Array()
			var faces:PackedVector3Array=groups[hinge]
			faces.append(vertices[ids[i]])
			faces.append(vertices[ids[i+1]])
			faces.append(vertices[ids[i+2]])
	else:groups[0]=mesh.get_faces()
	var trees:={}
	for hinge in groups:
		var probe:=TriangleMesh.new()
		if groups[hinge].size() and probe.create_from_faces(groups[hinge]):trees[hinge]=probe
	probes[mesh]=trees
	return trees

func _hinge(body:Node3D,index:int)->Transform3D:
	var label:=&"dial" if index==2 else &"port" if index<0 else &"starboard"
	var axis:Basis=body.lacquer.get_shader_parameter(label)
	var anchor:=Vector3(0.,1.22,2.8) if index==2 else Vector3(index*3.17,.51,-1.67)
	return body.get_node("Airframe").transform*Transform3D(axis,anchor-axis*anchor)

func _surface(body:Node3D,dir:Vector3,reach:float,slot:Flash):
	var hull:=body.get_node_or_null("Airframe") as MeshInstance3D
	var parts:=[hull] if hull else body.find_children("*","MeshInstance3D",true,false)
	for part:MeshInstance3D in parts:
		if not part.visible or not part.mesh is ArrayMesh or part.name in [&"Navigation",&"Silhouette"]:continue
		var pose:Transform3D=part.transform
		var node:=part.get_parent()
		while node!=body:
			if node is Node3D:pose=node.transform*pose
			node=node.get_parent()
		var trees:=_trees(part.mesh,hull!=null)
		for hinge in trees:
			var frame:=_hinge(body,hinge) if hinge else pose
			var inverse:=frame.affine_inverse()
			var result:Dictionary=trees[hinge].intersect_segment(inverse*(dir*reach),inverse.origin)
			if not result:continue
			var point:Vector3=frame*result.position
			var distance:=dir.dot(point)
			if distance>reach:continue
			reach=distance
			slot.hinge=hinge
			slot.local=point+dir*.14
			if hinge:slot.local=inverse*slot.local

func sample(g,camera:Camera3D)->int:
	var t:float=g.duo.simulation_time
	if t<age:reset()
	age=t
	precise=0
	active.clear()
	spheres.fill(Vector4.ZERO)
	radiance.fill(Vector3.ZERO)
	var pose:=camera.global_transform if camera.is_inside_tree() else camera.transform
	var forward:=-pose.basis.z.normalized()
	for p in pool:
		if not p.intensity:continue
		var elapsed:=t-p.at
		var u:float=elapsed/p.profile[3]
		var member=p.member.get_ref() if p.member else null
		if u>=1. or p.member and (not member or not member.alive or not is_instance_valid(member.body)):
			p.intensity=0.
			p.member=null
			continue
		var heat:=exp(-4.4*u)
		var bloom:=1.-smoothstep(.34,.96,u)
		p.intensity=p.profile[0]*(heat+.265*bloom)*(1.-smoothstep(.74,1.,u))
		if p.intensity<.007:continue
		var point:Vector3
		if member:
			var local:Vector3=_hinge(member.body,p.hinge)*p.local if p.hinge else p.local
			point=member.pos+member.body.basis.orthonormalized()*local
		else:point=p.start+p.velocity*((1.-exp(-elapsed*3.))/3.)
		if not p.strike:point.y+=elapsed*14.
		var r:float=p.profile[2]*(.79+.27*smoothstep(0.,.21,u))
		if forward.dot(point-pose.origin)<-r:continue
		var d:=pose.origin.distance_to(point)
		var gain:=p.intensity*(1.-smoothstep(4260.,10900.,d))*(.32+.68*smoothstep(.21,.9,d/r))
		if gain<.008:continue
		var tint:Vector3=p.profile[1]
		p.rank=gain*r/maxf(110.,d)
		p.sphere=Vector4(point.x,point.y,point.z,1./(r*r))
		p.rgb=tint*Vector3(1.,.66+.64*heat,.5+heat)*gain
		# Stable order for simultaneous equal-rank neighbours.
		var i:=active.size()
		while i>0 and active[i-1].rank<p.rank:i-=1
		active.insert(i,p)
	var count:=mini(active.size(),[0,2,3][g.host.quality])
	var scale:=1. if g.host.hud_shake else .22
	for i in count:
		spheres[i]=active[i].sphere
		radiance[i]=active[i].rgb*scale
	return count
