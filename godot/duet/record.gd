extends RefCounted
## The motion and cloth solvers integrate previous frames. Store their result
## rather than running them on a different clock while scrubbing the album.
## Rest offsets and scales never change on this rig; each joint costs 16 bytes.
var body:Transform3D
var broom:Transform3D
var wind:=0.
var seal_light:=Vector3.ZERO
var seal_ray:=Vector3.ZERO
var joints:=PackedVector4Array()
var face:=PackedFloat32Array()

func _init(u):
	body=u.body.transform
	seal_light=u.finish_fx.seal.light
	seal_ray=u.finish_fx.seal.direction
	if u.broom:
		broom=u.broom.transform
		wind=u.broom.wind
	var rig:Skeleton3D=u.rig
	joints.resize(rig.get_bone_count())
	for i in joints.size():
		var q:=rig.get_bone_pose_rotation(i)
		joints[i]=Vector4(q.x,q.y,q.z,q.w)
	face.resize(u.face.size())
	for i in face.size():
		var key=u.face[i]
		face[i]=key[0].get_blend_shape_value(key[1])

static func restore(u,a,b,weight:float):
	# At a fold boundary only one end has a pose. Shrink it to the pod
	# without ever decomposing an invisible (zero-scale) transform.
	var size:=weight if not a else 1.-weight if not b else 1.
	u.body.visible=(a!=null or b!=null) and size>.001
	if u.broom: u.broom.visible=u.body.visible
	if not u.body.visible: return
	if not a: a=b
	if not b: b=a
	var tween:bool=a!=b and weight>0.
	u.body.transform=a.body.interpolate_with(b.body,weight) if tween else a.body
	if u.broom:
		u.broom.transform=a.broom.interpolate_with(b.broom,weight) if tween else a.broom
		u.broom.flutter(u.time,lerpf(a.wind,b.wind,weight))
	if size<1.:
		u.body.transform=u.body.transform.scaled(Vector3.ONE*size)
		if u.broom: u.broom.transform=u.broom.transform.scaled(Vector3.ONE*size)
	var rig:Skeleton3D=u.rig
	var one:PackedVector4Array=a.joints
	var two:PackedVector4Array=b.joints
	for i in one.size():
		var v:=one[i]
		var q:=Quaternion(v.x,v.y,v.z,v.w)
		if tween:
			v=two[i]
			q=q.slerp(Quaternion(v.x,v.y,v.z,v.w),weight)
		rig.set_bone_pose_rotation(i,q)
	for i in a.face.size():
		var key=u.face[i]
		key[0].set_blend_shape_value(key[1],lerpf(a.face[i],b.face[i],weight))
