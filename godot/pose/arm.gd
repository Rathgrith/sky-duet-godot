extends RefCounted
## Grip and reach are solved in the pilot's metre-scale frame, independent
## of world position and pod expansion. The baked skeleton already has the
## skeleton facing correction, a half turn around Y.
const CURLS=[.68,.71,.60,.84,.77,.67,.78,.74,.61,.52,.66,.54]
const HALF_TURN=Basis(Vector3(-1,0,0),Vector3(0,1,0),Vector3(0,0,-1))
var side:float
var key:String
var aim:=Vector3.ZERO
var shaft:=Vector3.FORWARD
var mount:=Vector3.ZERO
var fingers:=PackedInt32Array()
var arm:=-1
var elbow:=-1
var hand:=-1
var elbow_axis:Vector3
var wrist_axis:Vector3
var a:=0.
var b:=0.

func _init(s:float):
	side=s
	key="right" if s>0. else "left"

func setup(u,scale:float):
	arm=u.joints[key+"UpperArm"]
	elbow=u.joints[key+"LowerArm"]
	hand=u.joints[key+"Hand"]
	var upper:Vector3=u.rig.get_bone_rest(elbow).origin
	var lower:Vector3=u.rig.get_bone_rest(hand).origin
	a=upper.length()*scale
	b=lower.length()*scale
	elbow_axis=upper.normalized()
	wrist_axis=lower.normalized()
	for finger in ["Index","Middle","Ring","Little"]:
		for joint in ["Proximal","Intermediate","Distal"]:
			fingers.append(u.joints.get(key+finger+joint,-1))

func seat(u,t:float,bank:float,travel:float,outer:float):
	var frame:=Basis.from_euler(Vector3(-.073+.067*cos(t*3),-.457-bank*.31,0),EULER_ORDER_YXZ)
	u.broom.position=Vector3(0,-.28,.114)
	u.broom.basis=frame
	u.grip=frame*Vector3(0,0,-.493+.087*outer+.057*(1.-travel))+Vector3(.016,-.168-.022*travel,.114)
	shaft=frame*Vector3(0,-.016/2.096,-1).normalized()
	mount=frame*Vector3(0,.016*1.29/2.096,0)+u.broom.position
	var rig:Skeleton3D=u.rig
	var spine:int=u.joints.spine
	var neck:int=u.joints.neck
	var support:Vector3=u.body.transform*rig.get_bone_global_pose(spine).origin
	var offset:Vector3=u.body.transform*rig.get_bone_global_pose(arm).origin-support
	var grasp:Vector3=u.grip-support
	var limit:=(a+b)*.975
	var divisor:=2.*offset.length()*grasp.length()
	if offset.distance_squared_to(grasp)<=limit*limit or divisor<2e-5: return
	var theta:=offset.angle_to(grasp)
	var bound:=acos(clampf((offset.length_squared()+grasp.length_squared()-limit*limit)/divisor,-1.,1.))
	var before:=rig.get_bone_global_pose(neck).basis
	var parent:Basis=u.body.basis*rig.get_bone_global_pose(rig.get_bone_parent(spine)).basis
	var axis:Vector3=(parent.transposed()*offset.cross(grasp)).normalized()
	if axis.length_squared()<.99: return
	var turn:=Quaternion(axis,clampf(theta-bound,0.,.81))
	rig.set_bone_pose_rotation(spine,turn*rig.get_bone_pose_rotation(spine))
	var compensation:=rig.get_bone_global_pose(rig.get_bone_parent(neck)).basis.transposed()*before
	rig.set_bone_pose_rotation(neck,rig.get_bone_pose_rotation(neck).slerp(compensation.get_rotation_quaternion(),.86))

func point(rig:Skeleton3D,i:int,axis:Vector3,d:Vector3,weight:float):
	var parent:=rig.get_bone_global_pose(rig.get_bone_parent(i)).basis
	var local:Vector3=(parent.transposed()*d).normalized()
	if local.length_squared()<.99: return
	var q:=Quaternion(axis,local)
	if weight<1.: q=rig.get_bone_pose_rotation(i).slerp(q,weight)
	rig.set_bone_pose_rotation(i,q)

func reach(u,pole:Vector3,weight:float):
	if a<.01 or b<.01: return
	var start:Vector3=u.body.transform*u.rig.get_bone_global_pose(arm).origin
	var delta:=aim-start
	var length:=clampf(delta.length(),absf(a-b)+.008,(a+b)*.996)
	var axis:=delta.normalized()
	var along:float=(a*a-b*b+length*length)/(2.*length)
	var bend:=(pole-axis*pole.dot(axis)).normalized()
	var upper:=axis*along+bend*sqrt(maxf(0,a*a-along*along))
	var inv:Basis=u.body.basis.orthonormalized().transposed()
	point(u.rig,arm,elbow_axis,inv*upper,weight)
	point(u.rig,elbow,wrist_axis,inv*(axis*length-upper),weight)

func hold(u) -> float:
	var rig:Skeleton3D=u.rig
	var across:Vector3=u.body.transform*rig.get_bone_global_pose(hand).origin-mount
	across-=shaft*across.dot(shaft)
	if across.length_squared()<1e-8: return 0.
	var curl:=clampf((.095-across.length())*27,-.29,.26)
	across=across.normalized().rotated(shaft,-.402)
	var grip:=Basis(across,shaft.cross(across),shaft)*HALF_TURN
	var forearm:Basis=u.body.basis.orthonormalized()*rig.get_bone_global_pose(elbow).basis
	var q:Quaternion=(forearm.transposed()*grip).orthonormalized().get_rotation_quaternion()
	var part:=wrist_axis*wrist_axis.dot(Vector3(q.x,q.y,q.z))
	var twist:=Quaternion(part.x,part.y,part.z,q.w)
	if twist.length_squared()<1e-9: twist=Quaternion.IDENTITY
	else: twist=twist.normalized()
	rig.set_bone_pose_rotation(elbow,rig.get_bone_pose_rotation(elbow)*twist)
	rig.set_bone_pose_rotation(hand,twist.inverse()*q)
	return curl

func apply(u,m,t:float,h:float,reset:bool,flight:float,witch:bool):
	var grip:=witch and side>0
	var lead:=side<0 if witch else side>0
	var g=m.gesture
	var arc:float=g.arc
	var flick:float=g.flick
	var strike:float=g.strike
	var drift:=sin(t*2.6+side*1.8)
	var spread:=.298+.024*drift
	var curl:=0.
	m.rotate(u,key+"UpperArm",0,0,side*(spread-PI*.5))
	m.rotate(u,key+"LowerArm",0,side*.18,0)
	m.rotate(u,key+"Hand",-side*.06,.101*side,side*.09)
	if flight>.001:
		var tip:Vector3
		var pole:Vector3
		if grip:
			tip=u.grip
			pole=Vector3(.92,.04,.66)
		else:
			var width:=maxf(.223,(.366 if witch else .433)+.031*drift-.128*m.fold-.084*m.flow.y-.079*m.dash+.087*m.brake)
			tip=Vector3(side*width-.058*m.slide,
				(-.055 if witch else .186)+side*(m.bank*.215-.079*m.slide)+.044*m.pulse-.059*m.fold-.174*m.flow.y-.064*m.heave+.092*absf(m.glance),
				(-.037 if witch else .015)+.13*m.speed+.033*drift-.211*m.fold+.212*m.rush-.181*m.reverse-.119*m.brake)
			pole=Vector3(side*.98,-.54,.32)
			if lead:
				var spell:=Vector3(side*(.119+.092*m.cast)+(.138 if witch else .214)*arc+.18*g.look,
					(.156 if witch else .422+.08*m.cast)+.116*flick+.038*strike+.175*g.elevation,
					(-.746 if witch else -.613)+.075*strike+.065*absf(arc))
				tip=tip.lerp(spell,m.throw_arm)
				pole.y-=m.throw_arm*.34
			else:
				tip.x-=side*m.fire*.048+.104*arc
				tip.y+=.116*m.fire-.094*flick
				tip.z+=.116*arc
				tip=tip.lerp(Vector3(side*.31,.41,-.506),m.cast)
			tip=tip.lerp(Vector3(side*.158,.246 if witch else .372,-.344),m.windup)
			if m.flinch:
				var flinch_tip:=Vector3(side*(.164 if lead else .461),(.12 if witch else .359) if lead else .135,(-.453 if witch else -.286) if lead else .024)
				tip=tip.lerp(flinch_tip,m.flinch)
			var extend:float=m.throw_arm if lead else m.cast
			var wrist:=Vector3(-side*(.092+.185*extend),side*(.087+.077*m.cast),side*(.114+.043*drift+.216*extend))
			if lead:
				wrist.y+=.38*arc
				wrist.x-=side*(.213*flick+.18*strike)
			tip=g.counter_arm(tip,side,lead,witch,m.fire)
			wrist.y+=side*(.32*g.bank_in-.17*g.cast_out)
			m.rotate(u,key+"Hand",wrist.x,wrist.y,wrist.z)
		aim=tip if reset or grip else aim+((tip-aim)*(1.-exp(-18*h))).limit_length(4.2*h)
		reach(u,pole,flight)
		if grip: curl=hold(u)
	if grip:
		m.rotate(u,"rightThumbMetacarpal",0,0,-flight*(.93+curl))
		m.rotate(u,"rightThumbProximal",0,0,flight*(.268+1.78*curl))
		m.rotate(u,"rightThumbDistal",0,0,flight*.69)
	for i in fingers.size():
		if fingers[i]<0: continue
		var knuckle:=i%3==0
		var amount:float
		if grip: amount=lerpf(.14*.82 if knuckle else .14,CURLS[i]+(curl if knuckle else 0.),flight)
		else: amount=lerpf(.14,(.195+.061*floori(i/3.))*(1.-.84*m.throw_arm),flight)*(.82 if knuckle else 1.)
		u.rig.set_bone_pose_rotation(fingers[i],Quaternion(Vector3.BACK,-side*amount))
