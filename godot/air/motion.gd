extends RefCounted
## Heading is measured from -Z toward +X, with pitch positive above the horizon.
static func bearing(v:Vector3) -> float:
	return atan2(v.x,-v.z)

static func attitude(yaw:float,pitch:=0.,bank:=0.) -> Basis:
	return Basis.from_euler(Vector3(pitch,-yaw,bank))

static func local(origin:Vector3,yaw:float,x:float,y:float,z:float) -> Vector3:
	return origin+Basis(Vector3.UP,-yaw)*Vector3(x,y,-z)

static func direction(yaw:float,pitch:=0.) -> Vector3:
	return Vector3(sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))

# The previous fight may end with any heading. Keep the complete next leg
# inside the patrol circle by rotating the spawn around the player. Choose
# the smallest turn, and keep the original bearing whenever it still fits.
static func route(origin:Vector3,yaw:float,scene:String)->float:
	var r:=Vector2(origin.x,origin.z).length()
	var run:=9680. if scene=="pursuit" else 7020. if scene in ["recon","convoy"] else 4950.
	var rim:=15900. if scene=="pursuit" else 16000.
	if r+run<=rim:return yaw
	var outward:=bearing(origin)
	var side:=wrapf(yaw-outward,-PI,PI)
	var cosine:=clampf((rim*rim-r*r-run*run)/(2.*r*run),-1.,1.)
	var angle:=acos(cosine)
	if absf(side)>=angle:return yaw
	return outward+(-angle if side<0. else angle)

static func advance(v:Vector3,y:float,nose:Vector3,dt:float,bank:float,cruise:float,demand:float,load_:float,response:float,grip:float,drift=null,spin:=0.) -> Vector3:
	var edge:=pow(sin(bank),2)
	var pull:=clampf(load_,0,1.25)
	var slow:=1.-smoothstep(.39,.80,v.length()/cruise)
	var sink:=23.*slow+18.*edge+4.*maxf(0,-cos(bank))
	var slope:=nose.y
	if drift!=null:
		sink=0.
		slope=v.y/maxf(.001,v.length())
	var grade:=signf(slope)*maxf(0,absf(slope)-.06)
	var drag:=(.15*pull*pull+.042*edge+.035*spin*spin)*(1.-.6*slow)
	var speed:=lerpf(v.length(),maxf(75.,demand-cruise*(.4*grade+drag)),1.-exp(-response*dt))
	var path:=nose-Vector3.UP*sink/maxf(1.,speed)
	if drift!=null: path+=drift/maxf(1.,speed)
	path=path.normalized()
	v=v.normalized()
	if v.dot(path)<-.98: v=path
	else: v=v.lerp(path,1.-exp(-grip*(1.-.22*slow)*dt)).normalized()
	var limit:=maxf(0.,7140.-y)*4./maxf(1.,speed)
	if v.y>limit:
		v.y=0.
		if v.length_squared()<1e-10: v=direction(bearing(nose))
		v=v.normalized()*sqrt(maxf(0.,1.-limit*limit))
		v.y=limit
	return v*speed

static func fly(u,nose:Vector3,dt:float,bank:float,cruise:float,demand:float,load_:float,response:float,grip:float):
	u.vel=advance(u.vel,u.pos.y,nose,dt,bank,cruise,demand,load_,response,grip)
	u.pos+=u.vel*dt

static func enter(u,yaw:float,pitch:float,speed:float,axis:float,side:int,serial:int,runner:=false):
	u.vel=direction(yaw,pitch)*speed
	u.body.basis=attitude(yaw,pitch)
	var pair:int=floori(u.site*.5) if u.aux else ceili(u.site*.5)
	u.motion={"yaw":yaw,"pitch":pitch,"bank":0.,"rate":0.,"axis":axis,"tilt":pitch,
		"opening":0.,"level":yaw,"pressure":0.,"rest":0.,"spin":0.,"escape":yaw,"rise":pitch,"duration_roll":1.,
		"stage":"entry","age":0.,"duration":0. if u.sea_flight else 18. if runner else 1.75+pair*.13 if u.aux else 1.65+u.site*.7 if u.important else 2.8+pair*.73,
		"side":side,"pair":pair,"runner":runner,"pass_no":0,"wave":serial,"partner":null,"heading":yaw}

static func chase(g,f):
	f.stage="chase"
	f.age=0.
	var group:int=f.pair+f.pass_no
	var wing=g.friends.filter(func(a):return a.alive and a.kind=="FALCON")
	f.partner=null
	if wing.size()>0 and group%3!=0:
		f.partner=wing[(2*(group+f.wave)+(1 if f.side>0 else 0))%wing.size()]

static func course(g,u,dt:float):
	var f:Dictionary=u.motion
	var agile:bool=u.alert>0
	if not agile: f.age+=dt
	var range_:float=u.pos.distance_to(g.pos)
	var small:bool=u.aux and not u.sea_flight
	var cruise:=157. if small else 142.
	var dash:=209. if small else 200.
	var limit:=1.35 if small else 1.02
	var twist:=0.
	var squad:bool=u.important and not g.training_active()
	if u.important:
		var leader:bool=squad and u.site==0
		cruise=214. if leader else 222. if squad else 189.
		dash=325. if leader else 343. if squad else 278.
		limit=2.12 if leader else 2.13 if squad else 1.87
	if agile:limit=(3.63 if u.important else 2.85)*(.86+.14*[.82,1.,1.24][g.host.difficulty])
	# Flight phases and steering must share the slow-motion clock.
	# Otherwise an about-face can start on the opposite wing after release.
	var clock:float=g.duo.simulation_time if "duo" in g and "simulation_time" in g.duo else g.time
	var wave:=sin(clock*1.17+u.phase)
	var speed:=cruise
	var yaw:float=f.heading
	var pitch:=0.
	if f.stage=="cross" and f.age>=f.duration:
		f.stage="regroup"
		f.age=0.
		f.partner=null
		f.pass_no+=1
		f.duration=3.1
		var x:float=245.*sin((f.pair+f.pass_no)*2.4)+f.side*65.
		var y:float=142.*cos(f.pair*2+f.pass_no)+f.side*31.
		f.offset=local(Vector3.ZERO,bearing(g.front),x,y,420+85*(f.pair%3))
	if f.stage in ["entry","regroup"] and f.age>=f.duration: chase(g,f)
	if u.retreat:
		yaw=bearing(u.pos-g.pos)
		pitch=.31
		speed=dash
	elif agile:
		yaw=f.escape
		pitch=f.rise
		speed=dash*1.14
		if u.important:twist=f.spin*TAU*smoothstep(.1,.97,1.-u.alert/f.duration_roll)
	elif u==g.rescue.foe:
		var a=g.rescue.wing
		var d:float=a.pos.distance_to(u.pos)
		var follow:Vector3=a.pos-u.pos+a.vel*clampf((d-620.)/250.,-1.25,.52)+Vector3.UP*33.
		yaw=bearing(follow)
		pitch=asin(clampf(follow.normalized().y,-1.,1.))
		speed=clampf(a.vel.length()+(d-594.)*.28,116.,296.)
	elif f.opening>.15:
		yaw=f.level
		pitch=.045*wave
		speed=cruise
	elif f.stage=="entry":
		if f.runner:
			yaw=f.axis+.53*sin(f.age*.48)
			pitch=.09*wave
			speed=187.
		elif u.aux:
			speed=176.
			pitch=.115*wave
		else:
			yaw=f.axis-f.side*(.39 if u.important else .08*f.pair)+.065*wave
			speed=144. if u.important else 113.
			pitch=f.tilt*(1.-smoothstep(0,f.duration,f.age))+.087*wave
	elif u.important:
		# Rejoin the existing formation without reusing the heading that
		# preceded a break. Keep the motion angles current for the next one.
		f.partner=null
		var course_:Array=g.squad.move(g,u)
		g.steer_plane(u,course_[0],dt,course_[1],course_[2])
		var forward:Vector3=-u.body.basis.z
		f.yaw=bearing(forward)
		f.pitch=asin(clampf(forward.y,-1.,1.))
		f.bank=u.body.basis.get_euler().z
		f.rate=0.
		return
	elif f.stage=="cross":
		var t:float=f.age/f.duration
		yaw=f.heading+f.sweep*smoothstep(.13,1.,t)*.69
		pitch=lerpf(f.climb,f.sweep*.43,smoothstep(0,.64,t))
		speed=dash
	else:
		if range_>1650 or f.partner and not f.partner.alive: f.partner=null
		var delta:Vector3=(f.partner.pos if f.partner else g.pos)-u.pos
		if f.stage=="regroup":
			delta+=f.offset
			if delta.length_squared()<19600: chase(g,f)
		else:
			if delta.length()<190 or delta.length()<530 and f.age>4.6:
				f.stage="cross"
				f.age=0.
				f.heading=f.yaw
				f.climb=f.pitch
				f.duration=1.8+.16*(f.pair%3)
				f.sweep=f.side*(1 if f.pass_no%2 else -1)
			delta+=Vector3(f.side*57,f.side*38+wave*26,0)
		if f.stage=="cross":
			yaw=f.yaw
			pitch=f.pitch
		else:
			yaw=bearing(delta)
			pitch=asin(clampf(delta.normalized().y,-1,1))
			speed+=wave*13+smoothstep(410,1190,delta.length())*55.
		if range_>80:
			var out:float=g.velocity.dot(g.pos-u.pos)/range_
			speed=minf(dash*1.09,maxf(speed,out+lerpf(67,94,smoothstep(880,1840,range_))))
	# Don't chase the player off the map even if the runner is evading,
	# or has already left its scripted 18 s opening. Hysteresis keeps the
	# turn from oscillating at the edge. Use ordinary bank and turn limits.
	if u.kind=="JAMMER" and not u.retreat:
		var radius:=Vector2(u.pos.x,u.pos.z).length()
		if radius>17100.: f.returning=true
		elif radius<14500.: f.returning=false
		if f.get("returning",false):
			yaw=bearing(-u.pos)+f.side*.34
			pitch=clampf(pitch,-.15,.15)
	var error:=wrapf(yaw-f.yaw,-PI,PI)
	var sense:=signf(error)
	if absf(error)>3.: sense=signf(f.rate) if f.rate else float(f.side)
	var turn:=sense*minf(limit,absf(error)*(4.1 if agile else 2.85))
	f.rate=lerpf(f.rate,turn,1.-exp(-(13. if agile else 7.4)*dt))
	f.yaw+=f.rate*dt
	pitch=clampf(pitch,-.82,.82)
	if u.sea_flight: pitch=lerpf(.61,pitch,smoothstep(1740,2060,u.pos.y))
	elif u.pos.y<1940: pitch=lerpf(.5,pitch,smoothstep(1560,1940,u.pos.y))
	if u.pos.y>6680: pitch=lerpf(pitch,-.5,smoothstep(6680,7060,u.pos.y))
	var step:=clampf((pitch-f.pitch)*(1.-exp(-4.2*dt)),-limit*dt,limit*dt)
	f.pitch+=step
	f.bank=lerpf(f.bank,-1.17*f.rate/limit+wave*.083,1.-exp(-5.8*dt))
	var load_:float=Vector2(f.rate,step/dt if dt>0 else 0.).length()/limit
	fly(u,direction(f.yaw,f.pitch),dt,f.bank,cruise,speed,load_,3.45 if agile else 2.23,15. if agile else 9.)
	u.body.basis=attitude(f.yaw,f.pitch,f.bank+twist)
	g.animate_traffic(u,dt,f.bank,agile)
