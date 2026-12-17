extends RefCounted
## Update a single partner's anchor rig. All state is local to that pilot, so
## a flight, a paused photo and a formation preview can coexist.
const Arm=preload("res://pose/arm.gd")
const Leg=preload("res://pose/leg.gd")
var gesture=preload("res://pose/impulse.gd").new()
var arms=[Arm.new(-1.),Arm.new(1.)]
var legs=[Leg.new(-1.),Leg.new(1.)]
var model_scale:=1.
var speed:=0.
var bank:=0.
var fire:=0.
var magic:=0.
var windup:=0.
var rest:=1.
var detaching:=false
var flow:=Vector3.ZERO
var follow:=Vector3.ZERO
var dash:=0.
var wind:=Vector3.ZERO
var fold:=0.
var flinch:=0.
var glance:=0.
var slide:=0.
var brake:=0.
var heave:=0.
var rush:=0.
var reverse:=0.
var pulse:=0.
var cast:=0.
var throw_arm:=0.
var last:=-10.
var body_lean:=0.
var last_pos:=Vector3.ZERO
var prepared:=false
var reset:=true
var step:=0.

func setup(u):
	var rig:Skeleton3D=u.rig
	var head:=rig.get_bone_global_rest(u.joints.head).origin
	var foot:=rig.get_bone_global_rest(u.joints.leftFoot).origin
	model_scale=1.48/maxf(.2,head.y-foot.y)
	for arm in arms: arm.setup(u,model_scale)
	prepared=true

func rotate(u,key:String,pitch:float,yaw:float,roll:float,order:EulerOrder=EULER_ORDER_XYZ):
	if not u.joints.has(key): return
	var q:=Basis.from_euler(Vector3(pitch,yaw,roll),order).get_rotation_quaternion()
	u.rig.set_bone_pose_rotation(u.joints[key],q)

func drift(root:Basis,frame:Dictionary,h:float,unfold:float,airborne:bool):
	var axis:=Vector3.ZERO
	if airborne:
		axis=(root.orthonormalized().transposed()*frame.get("vel",Vector3.ZERO)/99.).limit_length(1.)*unfold
	var burst:=unfold if airborne and frame.get("dash",0.)>0. else 0.
	if reset:
		flow=axis
		follow=axis
		dash=burst
	else:
		flow=flow.lerp(axis,1.-exp(-h*(27 if burst else 15)))
		follow=follow.lerp(axis,1.-exp(-h*4.9))
		dash=lerpf(dash,burst,1.-exp(-h*(24 if burst else 9)))

func expression(u,t:float,witch:bool,speech):
	var cycle:=fposmod(t+u.index*.56,8.71)
	var blink:=maxf(flinch,maxf(1.-smoothstep(.009,.105,absf(cycle-2.08)),1.-smoothstep(.006,.091,absf(cycle-6.89))))
	var smile:=(.38 if witch else .25)+.061*sin(t*1.79)+.11*rest
	var intent:=minf(1.,.77*fire+.37*magic+.14*absf(bank)+flinch)
	if not speech: speech={}
	var amounts={
		"EA_blink":blink,"EA_happy_mouth":smile*(1.-.83*intent)*(1.-speech.get("power",0.)),
		"EA_brow_angry":intent*.47,"EA_brow_relaxed":rest*.14,"EA_angry_eye":intent*.164*(1.-blink),
		"EA_aa":speech.get("aa",.224*magic+.046*fire),"EA_oh":speech.get("oh",.094*magic),
		"EA_ih":speech.get("ih",0.),"EA_ee":speech.get("ee",0.),"EA_ou":speech.get("ou",0.)
	}
	for face in u.face:
		face[0].set_blend_shape_value(face[1],clampf(amounts.get(face[2],0.),0.,1.))

func apply(u,dt:float,frame:Dictionary):
	if not prepared: setup(u)
	var t:float=u.time
	var next_rest:float=frame.get("rest",0.)
	var gap:=t-last
	reset=gap<0. or gap>.25 or dt<0. or next_rest!=rest or frame.get("reset",false)
	last=t
	var h:=0. if reset else minf(.1,gap)
	step=h
	rest=next_rest
	var flight:=1.-rest
	var travel:float=frame.get("travel",0.)
	var lean:float=frame.get("bank",0.)
	var focus:float=frame.get("fire",0.)
	var charge:float=frame.get("magic",0.)
	speed=travel if reset else lerpf(speed,travel,1.-exp(-8.1*h))
	bank=lean if reset else lerpf(bank,lean,1.-exp(-13.*h))
	fire=focus if reset else lerpf(fire,focus,1.-exp(-h*(16 if focus>fire else 7)))
	magic=charge if reset else lerpf(magic,charge,1.-exp(-h*(21. if charge>magic else 5.1)))
	var witch:bool=u.index==1
	var tr=frame.get("tr",{})
	if not tr: tr={}
	var kind:String=tr.get("kind","")
	var elapsed:float=tr.get("elapsed",0.)
	var duration:=maxf(.0001,tr.get("duration",1.))
	var pickup=tr.get("recall")
	detaching=kind=="detach"
	var lift_off:=1.-smoothstep(.13,.79,elapsed/duration) if detaching else 0.
	glance=tr.get("side",1.)*smoothstep(0.,.28,elapsed)*(1.-smoothstep(pickup.turn-.11,pickup.duration,elapsed)) if pickup else 0.
	flinch=smoothstep(0.,.078,elapsed)*(1.-smoothstep(.11,.56,elapsed)) if tr.get("forced",false) else 0.
	var tuck:=smoothstep(.46,.99,elapsed/(pickup.duration if pickup else duration)) if kind in ["return","salute"] else 0.
	fold=maxf(lift_off,tuck)*flight
	var airborne:bool=frame.get("active",false) and frame.get("human",false)
	var unfold:=flight*(1.-lift_off)
	drift(frame.get("girl_rot",u.basis),frame,h,unfold,airborne)
	gesture.update(u,frame,self,t,h,reset,witch,unfold,airborne)
	var push:=clampf(2.*(flow.x-follow.x),-1,1)
	heave=clampf(2.*(flow.y-follow.y),-1,1)
	brake=clampf(2.*(flow.z-follow.z),-1,1)
	slide=flow.x*(1.+.45*dash)+.37*push
	reverse=maxf(0.,flow.z)
	var cross:=Vector2(flow.x,flow.y).length()
	var ready:=smoothstep(.82,.995,charge)
	windup=ready if reset else lerpf(windup,ready,1.-exp(-h*(16 if ready>windup else 11)))
	cast=magic*(1.-windup)
	var release:=cast*smoothstep(.46,.77,magic)
	throw_arm=smoothstep(.04,.82,fire)*(1.-.85*windup)
	rush=-flow.z*dash
	pulse=sin(t*2.32+(.75 if witch else 0.))
	var breathe:=sin(t*2.95+.53*pulse)
	upper_body(u,t,h,flight,witch,lean,cross,release,breathe)
	for arm in arms: arm.apply(u,self,t,h,reset,flight,witch)
	for leg in legs: leg.apply(u,self,t,h,reset,flight,fold,flinch,release,kind=="return")
	expression(u,t,witch,frame.get("speech") if airborne else null)
	var gust:=sin(t*4.39+1.34)
	wind=u.basis.orthonormalized()*Vector3(.36*bank+.041*breathe-.42*slide,-.067-.37*flow.y,
		flight*(.21+.57*speed+.036*gust-.69*reverse-.32*cross+.31*rush))

func upper_body(u,t:float,h:float,flight:float,witch:bool,lean:float,cross:float,release:float,breathe:float):
	var steer:float=gesture.turn.x
	var tilting:float=gesture.climb.x
	var stretch:=flight*(.255+.174*speed if witch else .15+.392*speed)
	var surge:=.073*rush-.051*reverse-.048*brake if witch else .274*rush-.596*reverse-.248*cross-.199*brake-.095*flow.y
	var tilt:float=stretch+flight*(.018*pulse+.17*fold-.098*cast-.102*gesture.load+.054*gesture.strike+.063*windup+surge
		+(0. if witch else .198*flinch-.094*release))
	var twist:float=flight*(.052*breathe-.096*bank+(.17 if witch else -.214)*throw_arm+.12*gesture.arc-.1*steer
		-(.035 if witch else .119)*slide*(1.-.76*fire))
	var outer:=smoothstep(.03,.86,bank) if witch else 0.
	var seat:=flight*(PI*.5-.457-.31*lean-.083) if witch else 0.
	var shoulder:=seat*(.72+.136*throw_arm)
	var pos:=Vector3(0.,-.15+.005*pulse-.013*outer+.008*heave if witch else
		.034*breathe+.048*heave+.031*flow.y-.049*windup-.054*dash+.044*gesture.load,.106 if witch else .044*brake)*flight
	var amount:=bank*(.21 if witch else .44)-(.093 if witch else .212)*slide
	if not witch:
		amount*=1.-.58*gesture.bank_in
		if not reset:
			var response:=1.-exp(-23.*h)
			pos=last_pos.lerp(pos,response)
			amount=lerpf(body_lean,amount,response)
	body_lean=amount
	last_pos=pos
	u.body.position=pos
	u.body.basis=Basis.from_euler(Vector3(0.,seat-bank*(0. if witch else .28),amount),
		EULER_ORDER_ZYX if witch else EULER_ORDER_YXZ).scaled(Vector3.ONE*model_scale)
	# The imported rest frame has already been rotated through pi around Y.
	# Conjugate the joint rotations once here, preserving the original orders.
	rotate(u,"spine",-tilt*.61,twist*.62-.49*shoulder,-.021*breathe,EULER_ORDER_YXZ)
	rotate(u,"chest",-tilt*.39,twist*.38-.51*shoulder,.042*bank,EULER_ORDER_YXZ)
	rotate(u,"neck",tilt*.24,-twist*.31-.152*glance-.105*steer-.27*gesture.look-.34*(seat-shoulder),.045*bank-.043*slide)
	var counter:float=gesture.slip_side*gesture.bank_in
	rotate(u,"head",tilt*.64+.026*cos(t*2.3)+.035*windup+.096*flow.y*(1.-fire)-.184*flinch-.14*tilting-.61*gesture.elevation,
		-.22*bank-.61*twist+(.071*sin(t*1.32)-.175*flow.x)*(1.-fire)-.472*glance-.275*steer-.64*gesture.look-.66*(seat-shoulder)+(.39 if witch else .14)*counter,
		-.028*sin(t*2.2+.71)+bank*.115-.047*slide-.18*counter)
	if witch:
		rotate(u,"rightShoulder",0.,0.,-(.328+.088*outer) if flight>.001 else 0.)
		if flight>.001: arms[1].seat(u,t,lean,speed,outer)
