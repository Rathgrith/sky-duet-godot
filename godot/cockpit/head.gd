extends RefCounted
## The eye follows the aircraft's own local axes, independent of chase lag.
const M=preload("res://air/motion.gd")
const EYES:=[Vector2(1.63,4.31),Vector2(1.52,4.12),Vector2(1.38,4.66),Vector2(1.46,3.47)]
const YAW=PI*.75/.78
const UP_LIMIT=2.31
const DOWN_LIMIT=4.2
var phase:=-1.
var blend:=0.
var glass:=0.
var active:=false
var glance:=Vector2.ZERO
var rate:=Vector2.ZERO
var head:=Basis.IDENTITY
var offset:=Vector3.ZERO
var panel:=0.

static func curve(x:float,limit:float)->float:
	return x*(1.+(limit-1.)*x*x)

static func input_vector(stick:Vector2,left:bool,right:bool,up:bool,far:bool)->Vector2:
	var x:=stick.x
	var y:=-stick.y
	var panel_down:=far and stick.is_zero_approx() and not (left or right or up)
	var angle:=curve(x,2.73)+signf(x)*(YAW-2.73)*smoothstep(.78,1.,absf(x))
	angle+=(float(right)-float(left))*(YAW if far else 1.)
	var lift:=-DOWN_LIMIT if panel_down else curve(y,UP_LIMIT if y>0. else DOWN_LIMIT)+float(up)*(UP_LIMIT if far else 1.)
	return Vector2(.78*clampf(angle,-YAW,YAW),(.56 if lift>0. else .16)*clampf(lift,-DOWN_LIMIT,UP_LIMIT))

func advance_eyes(goal:Vector2,dt:float):
	# Exact solution for a critically damped spring. Preserve velocity at
	# the instant the player reverses the stick or releases a held key.
	for i in 2:
		var w:=14.6 if goal[i]!=0. else 18.5
		var delta:=glance[i]-goal[i]
		var k:=rate[i]+w*delta
		var decay:=exp(-w*dt)
		glance[i]=goal[i]+(delta+k*dt)*decay
		rate[i]=(rate[i]-w*k*dt)*decay
		if absf(glance[i]-goal[i])<.000001 and absf(rate[i])<.00001:
			glance[i]=goal[i]
			rate[i]=0.

func apply(g,dt:float,transfer:bool,stick:Vector2):
	var entering:bool=g.host.cockpit and not (g.human or transfer or g.down or g.tracking or g.lock_cam) and g.tracker.look<.025
	var span:=.41 if entering else .21 if transfer or g.tracker.look>.01 else .34
	if phase<0.:phase=1. if entering else 0.
	else:phase=clampf(phase+(dt if entering else -dt)/span,0.,1.)
	blend=smoothstep(0.,1.,phase)
	glass=smoothstep(.5,.97,phase)
	active=glass>.44
	panel=0.
	if blend<=0.:
		glance=Vector2.ZERO
		rate=Vector2.ZERO
		return
	var goal:=Vector2.ZERO
	if entering:
		goal=input_vector(stick,Input.is_action_pressed("glance_left"),Input.is_action_pressed("glance_right"),Input.is_action_pressed("glance_up"),Input.is_action_pressed("glance_far"))
	advance_eyes(goal,dt)
	panel=glass*smoothstep(.28,.48,-glance.y)
	var yaw:=glance.x
	var shoulder:=smoothstep(.65,2.13,absf(yaw))
	var reach:=Vector3(.093*yaw+.088*signf(yaw)*shoulder,.036*shoulder,-.149*shoulder)
	var pressure:float=g.control.high
	var drift:=1. if g.host.hud_shake else .24
	var wave:float=g.shake if g.host.hud_shake else 0.
	var t:float=g.time
	var lean:float=g.lean
	var force:float=g.load_pitch
	var kick:float=g.kick
	offset=reach+Vector3(drift*(-.052*lean+.018*g.kick_side)+.018*wave*sin(84.*t),
		drift*(.004*sin(2.75*t)+.003*sin(t*5.18)-.035*pressure-.023*force)+wave*.017*sin(t*68.),
		.052*g.throttle+drift*(.026*pressure+.023*kick))
	head=M.attitude(.009*lean+wave*.004*sin(53.*t),-.044-drift*(.014*force-.006*kick)+wave*.007*sin(71.*t),.018*lean*drift)
	if glance.length()>.00002:
		var dip:=.087*smoothstep(1.1,2.12,absf(yaw))*(1.-smoothstep(.02,.6,absf(glance.y)))
		head=M.attitude(yaw,glance.y-dip)*head
	var basis:Basis=g.hero.basis.orthonormalized()
	var socket:Vector2=EYES[g.host.plane]
	var eye:Vector3=g.hero.position+basis*(Vector3(0.,socket.x,-socket.y)+offset)
	var cam:Camera3D=g.cam
	cam.position=cam.position.lerp(eye,blend)+basis.y*(sin(blend*PI)*4.5)
	cam.basis=cam.basis.slerp(basis*head,blend).orthonormalized()
	cam.fov=lerpf(cam.fov,58.8+g.pace*1.76+g.throttle*5.2+pressure*2.48,blend)
