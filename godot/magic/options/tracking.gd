extends RefCounted
## Shared by the player's tracking SPs only. Return the fraction of usable
## steering lost, never a hit roll. A radial chase has no sideways load.
static func loss(u,axis:Vector3,offset:Vector3,edge:float)->float:
	if not u.air or offset.length_squared()<1.:return .0
	var ray:=offset.normalized()
	var lateral:float=u.vel.slide(ray).length()
	var rim:=1.-smoothstep(edge,lerpf(edge,1.,.87),axis.dot(ray))
	var crossing:=smoothstep(90.,285.,lateral)
	var sweep:=smoothstep(.19,.50,lateral/maxf(300.,offset.length()))
	# A quick crossing in the center stays viable. At close range the
	# angular rate also matters, even while the nose still covers the mark.
	return smoothstep(.18,1.,rim*(.64+.36*crossing)+.20*crossing+.62*sweep)
