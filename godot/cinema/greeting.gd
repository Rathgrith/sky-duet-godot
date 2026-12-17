extends RefCounted
## Homeflight's greeting is sampled in the pilot's own metre frame. Steering,
## the gameplay target and the pilot's world transform belong to the director.
var _last:=-10.
var _id:=0

func sample(g,t:float,stack:float,dt:float) -> void:
	var u=g.pilot
	if not is_instance_valid(u) or not u.rig: return
	var fresh:bool=_id!=u.get_instance_id() or t<_last or t-_last>.25
	_last=t
	_id=u.get_instance_id()
	u.time=11.2+t
	u.bubble.visible=false
	u.glyph.visible=false
	u.body.visible=true
	u.body.scale=Vector3.ONE
	if u.broom:
		u.broom.visible=true
		u.broom.scale=Vector3.ONE
	var frame={"reset":fresh,"active":true,"human":false,"rest":0.,"unfold":1.,
		"bank":-.16+.12*sin(1.75*t),"travel":.92,"magic":0.,"fire":0.,
		"night":g.host.night,"quality":g.host.quality,"weather":g.sky._weather}
	# Insert the wave after the normal right-hand grip and before the sleeve
	# springs, so they follow the arm on this frame and never pull the broom.
	if g.homeflight.daylight:frame.weather=g.homeflight.weather
	u.actor_pose.apply(u,dt,frame)
	_wave(u,t,stack)
	u.finish_fx.update(u,dt,frame)
	if u.broom: u.broom.flutter(u.time,.7*frame.travel)

func _wave(u,t:float,stack:float) -> void:
	var look:=smoothstep(.72,1.66,t)*(1.-smoothstep(3.29,4.05,t))
	if look<=0.: return
	var rig:Skeleton3D=u.rig
	var head:int=u.joints.head
	var angles:=Basis(rig.get_bone_pose_rotation(head)).get_euler(EULER_ORDER_XYZ)
	angles.y+=look*lerpf(.52,.14,stack)
	# The imported VRM's rest frame has already been turned through pi.
	angles.z+=look*.09
	rig.set_bone_pose_rotation(head,Basis.from_euler(angles,EULER_ORDER_XYZ).get_rotation_quaternion())
	var w:=smoothstep(.98,1.88,t)*(1.-smoothstep(3.14,3.96,t))
	if w<=0.: return
	var wave:=sin((t-2.51)*(8.8 if u.index==1 else 7.))
	var left=u.actor_pose.arms[0]
	var local:Basis=u.body.basis.orthonormalized().transposed()
	left.point(rig,left.arm,left.elbow_axis,local*Vector3(-.94,-.125,-.193),w)
	left.point(rig,left.elbow,left.wrist_axis,local*Vector3(-.419+.241*wave,1.,-.47),w)
	var tangent:=Vector3(-.28+.51*wave,1.,-.26).normalized()
	var thumb:=tangent.cross(Vector3(.1,0.,1.)).normalized()
	var palm:=thumb.cross(tangent)
	var wrist:Basis=local*Basis(tangent,palm,thumb)*left.HALF_TURN
	var forearm:=rig.get_bone_global_pose(left.elbow).basis.orthonormalized()
	var target:=(forearm.transposed()*wrist).get_rotation_quaternion()
	rig.set_bone_pose_rotation(left.hand,rig.get_bone_pose_rotation(left.hand).slerp(target,w))
	for joint in left.fingers:
		if joint>=0:
			rig.set_bone_pose_rotation(joint,rig.get_bone_pose_rotation(joint).slerp(Quaternion.IDENTITY,.78*w))
	for layer in u.face:
		if layer[2]==&"EA_happy_mouth":
			var mesh:MeshInstance3D=layer[0]
			mesh.set_blend_shape_value(layer[1],lerpf(mesh.get_blend_shape_value(layer[1]),.78,w))
