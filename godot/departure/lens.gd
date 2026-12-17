extends RefCounted
## Native shot list. Coordinates are relative to Deck 07 unless expressed
## in the moving aircraft frame. The last shot converges on the chase rig.
var glance := Vector2.ZERO

func bell(t,mid,width):
	return exp(-pow((t-mid)/width,2))

func compose(g,dt,t,origin,station,span,dist,pitch,bank,inside):
	var cam = g.cam
	var jet = g.hero
	var size = cam.get_viewport().get_visible_rect().size
	var aspect = size.x/maxf(size.y,1.)
	var crop = clampf(1.51/aspect,1,2.76)
	var tall = 1.-smoothstep(.62,1.28,aspect)
	var shake = g.host.hud_shake
	if inside:
		var axis = g.stick()
		axis += Vector2(float(Input.is_key_pressed(KEY_O))-float(Input.is_key_pressed(KEY_U)),float(Input.is_key_pressed(KEY_Y))*.57-float(Input.is_key_pressed(KEY_I)))
		glance = glance.lerp(axis.limit_length(1),1.-exp(-dt*13.))
		var close = (1.-smoothstep(2.94,3.5,t))*(1.-smoothstep(.06,.46,glance.length()))
		var roll = smoothstep(0.,48.,g.speed)*(1.-smoothstep(6.35,6.53,t))
		var hit = bell(t,3.62,.09)-.34*bell(t,3.81,.13) if shake else 0.
		var pull = bell(t,6.57,.30)
		var dip = (1.-smoothstep(7.82,9.4,t))*(.051+.027*tall)*(1.-smoothstep(.07,.56,glance.length()))
		var seams = sin((dist-1.)*PI*.5)*roll if shake else 0.
		cam.position = g.pos+jet.basis*Vector3(0,1.8+.005*seams-.014*hit,-4.)
		cam.basis = jet.basis*Basis.from_euler(Vector3(-dip-.274*close+.017*hit+.0022*seams-.024*pull-glance.y*1.05,-glance.x*2.3,0))
		cam.fov = lerpf(56.2+1.9*roll+2.1*pull,38.,close)
		return
	var eye: Vector3
	var aim: Vector3
	var fov = 51.
	var roll = 0.
	if t<2.35:
		var u = t/2.35
		var back = smoothstep(1.08,2.34,t)
		var lean = 1.-back
		eye = station+Vector3(-2.38-2.36*u-2.72*back,.376-.28*u+.98*back,-4.12+2.06*u-1.81*back)
		var stance = .125*(1-tall) if g.host.pilot==0 else 0.
		aim = (station+Vector3(.88*lean*(1.-tall),.046-stance,.63*lean*(1.-tall))).lerp(jet.to_global(Vector3(0,1.87,.84)),back)
		roll = -.043+.093*u
		fov = 35.+1.6*back+6.*tall
		eye = aim+(eye-aim)*(1.+.24*tall)
	elif t<4.02:
		var u = (t-2.35)/1.67
		var pull = smoothstep(2.91,4.28,t)
		eye = origin+Vector3((4.9+1.15*u+2.74*pull)*span,1.3+.48*u+1.52*pull,16*span+6*pull-dist*.34)
		aim = jet.to_global(Vector3(.3,.23+.71*pull,3.8*span))
		roll = .04-.07*u
		fov = 42+9*pull+10*tall
		eye = aim+(eye-aim)*(1.+.73*(crop-1.))
		eye.y += 2.85*tall
		aim.y += .42*tall
		if shake: eye.y+=sin(t*96)*.041*bell(t,3.57,.29)
	elif t<5.48:
		var u = (t-4.02)/1.46
		var crane = smoothstep(0.,1.23,u)
		eye = origin+Vector3(-16.3-17*crane*crane,3.8+17.3*crane,-21.9+22*crane)
		aim = jet.to_global(Vector3(0,1.1+5.65*crane,-2.4+1.56*u))
		eye = eye.lerp(origin+Vector3(-11.3-15*crane,16.2+20.4*crane,20.5-dist+8*crane),tall)
		aim = aim.lerp(jet.to_global(Vector3(0,2.8,-2)),tall)
		fov = 44.2+12.1*sin(PI*u)+4.2*crane+23*tall
		fov *= lerpf(.91,1.,clampf((span-.71)/.29,0,1))
		var width = 1.+clampf(1.61/aspect-1.,0.,.4)*(1.-tall*tall)
		fov = 360./PI*atan(tan(fov*PI/360.)*width)
		roll = -.084+.112*u
	else:
		var u = (t-5.48)/(9.4-5.48)
		var turn = smoothstep(5.47,7.07,t)
		var cross = bell(t,6.72,.57)
		var lock = smoothstep(7.22,9.34,t)
		var angle = lerpf(.041,-.076,turn)+.072*lock
		var boom = lerpf(26.8*span,28.1,turn)+6.6*cross+2.43*sin(u*PI)
		eye = g.pos+Basis.from_euler(Vector3(pitch,-angle*(1.-lock),-bank*.52))*Vector3(-8.6*(1.-turn)+4.1*cross,6.25+.86*turn+1.1*lock,boom)*(1.+.48*(crop-1.))
		aim = jet.to_global(Vector3(.6*(1.-turn),3.68+.66*lock-.1088*cross,-2.2))
		fov = 47+10.4*turn+6.8*cross-1.7*lock
		roll = bank*.85+.078*(1.-turn)
		eye.x = lerpf(eye.x,g.pos.x,.71*tall)
		eye.y += 1.72*tall
		if shake:
			eye.x += cross*.06*sin(t*78)
			eye.y += cross*.052*cos(t*64)
	cam.position = eye
	cam.look_at(aim)
	cam.rotate_object_local(Vector3.BACK,roll)
	cam.fov = fov
	if t>8.09:
		var blend = smoothstep(8.09,9.4,t)
		var boom = [27.8,26.5,27.5,24.4][g.host.plane]+.46
		cam.position = eye.lerp(g.pos+jet.basis*Vector3(0,8.64,boom),blend)
		cam.basis = cam.basis.slerp(jet.basis*Basis(Vector3.RIGHT,-.136),blend)
		cam.fov = lerpf(fov,57.2,blend)
