extends RefCounted
const Hinge=preload("res://pose/hinge.gd")
var turn=Hinge.new()
var climb=Hinge.new()
var edge=Hinge.new()
var sweep=Hinge.new()
var lift=Hinge.new()
var catch_up=Hinge.new()
var arc:=0.
var flick:=0.
var strike:=0.
var bank:=0.
var load:=0.
var look:=0.
var elevation:=0.
var slip_side:=1.
var bank_in:=0.
var cast_out:=0.
var yaw:=0.
var pitch:=0.
var moving:=false
var count:=0
var start:=0
var last:=-10.

func update(u,frame:Dictionary,m,t:float,h:float,reset:bool,witch:bool,unfold:float,airborne:bool):
	var live:=airborne and moving and not reset and h>0.
	var facing:Vector3=frame.get("aim",-u.basis.z)
	var target_yaw:float=frame.get("yaw",atan2(facing.x,-facing.z))
	var target_pitch:float=frame.get("pitch",atan2(facing.y,Vector2(facing.x,facing.z).length()))
	var d_yaw:=clampf(angle_difference(yaw,target_yaw)/(5.25*h),-1,1)*unfold if live else 0.
	var d_pitch:=clampf((target_pitch-pitch)/(4*h),-1,1)*unfold if live else 0.
	yaw=target_yaw
	pitch=target_pitch
	moving=airborne
	var steer:float=turn.to(d_yaw,h,reset,13,10)
	var tilt:float=climb.to(d_pitch,h,reset,12,10)
	var f:Vector3=m.flow
	var slide:float=.9*(f.x-m.follow.x)+.83*m.dash*f.x+.22*f.x
	bank=edge.to(clampf(-slide-.49*steer,-1,1),h,reset,11.7,14)
	load=catch_up.to(clampf(2.6*(f.z-m.follow.z)+.48*m.dash*f.z,-1,1),h,reset,10.5,12)
	var head:=0.
	var nod:=0.
	var target=frame.get("target")
	var base:Basis=frame.get("girl_rot",u.basis)
	if airborne and target is Vector3:
		var aim:Vector3=base.orthonormalized().transposed()*(target-u.position).normalized()
		var amount:=1.-smoothstep(-.6,.18,aim.z)
		head=clampf(aim.x,-.55,.55)*amount
		nod=clampf(aim.y,-.42,.42)*amount
	look=lerpf(look,head,1. if reset else 1.-exp(-14*h))
	elevation=lerpf(elevation,nod,1. if reset else 1.-exp(-14*h))
	var slip=frame.get("slip")
	var at:float=slip.get("age",0.) if slip and airborne else 0.
	var weight:=unfold*(1. if frame.get("shake",true) else .42) if at>0 and at<.55 and not frame.get("tr") else 0.
	slip_side=-1. if slip and slip.get("side",1.)<0 else 1.
	bank_in=weight*smoothstep(0.,.165 if witch else .145,at)*(1.-smoothstep(.17,.326,at))
	cast_out=weight*smoothstep(.211,.343,at)*(1.-smoothstep(.393,.55,at))
	if frame.has("girl_rot") and frame.get("active",false):
		var v:=Vector3((.143*load-.13*tilt+.047*f.y)*(.76 if witch else 1.),
			steer*(.32 if witch else .39)+bank*.086,bank*(.46 if witch else .34))
		v.z=lerpf(v.z,-slip_side*(.41 if witch else .68),bank_in)+slip_side*.105*cast_out
		v.y=lerpf(v.y,-slip_side*(.67 if witch else .24),bank_in)+slip_side*(.145 if witch else .064)*cast_out
		v.x+=(.12 if witch else -.085)*bank_in+(-.076 if witch else .05)*cast_out
		var rel:=base.orthonormalized()*Basis.from_euler(v,EULER_ORDER_YXZ)
		u.basis=rel*Basis.from_scale(u.scale)
	var shots:int=frame.get("guns",0) if airborne else 0
	var firing:bool=airborne and frame.get("fire",0.)>0.
	if reset or not firing or shots<count:
		start=shots
		last=-10.
	elif count!=shots:
		last=t
	count=shots
	var phase:float=(count-start)*(.66 if witch else 1.01)
	var active:float=m.fire*(1.-m.magic) if firing else 0.
	arc=sweep.to(active*sin(phase),h,reset,15,13)
	flick=lift.to(active*cos(phase),h,reset,17,15)
	strike=active*maxf(0,1.-(t-last)/(.069 if witch else .105))

func counter_arm(tip:Vector3,side:float,lead:bool,witch:bool,focus:float) -> Vector3:
	if not bank_in and not cast_out: return tip
	var trailing:=side!=slip_side
	var begin:=Vector3(-.58,.242+.083*slip_side,.19) if witch else Vector3(
		side*(.646 if trailing else .304),.597 if trailing else .139,.127 if trailing else -.328)
	var end:=Vector3(side*.145+.081*slip_side,.224 if witch else .438,-.697 if witch else -.641) if lead else Vector3(side*.525,.227,.108)
	return tip.lerp(begin,.94*bank_in).lerp(end,cast_out*(.54+.36*focus))
