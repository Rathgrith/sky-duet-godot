extends RefCounted
## The home formation is for the lens only. Simulation positions, elapsed
## time and the crew log have already stopped at the point of victory.
const M=preload("res://air/motion.gd")
const A=preload("res://aircraft.gd")
const LENGTH=[21.4,18.1,19.1,15.45]
const HEADING=-2.05
const RETURN_LIGHT=preload("res://cinema/homeflight.gdshader")
var daylight:=false
var cast:=[]
var stands:={}
var bounce:DirectionalLight3D
var weather:Vector4
var middle:Vector4
var goal:Vector4
var first:=4
var ready:=false
var salute=preload("res://cinema/greeting.gd").new()

func _start(g):
	ready=true
	g.hero.show()
	g.pilot.show()
	A.set_docked(g.pilot,false)
	A.set_casting(g.pilot,false)
	g.pilot.seal=0.
	g.pilot.cast=0.
	g.pilot.glyph.hide()
	g.pilot.bubble.hide()
	for obj in [g.portal,g.magic,g.plumes,g.vapour,g.storm_pattern]:obj.hide()
	g.magic.pivot.hide()
	g.fx.streams.clear()
	g.fx._shaders[2].shader=preload("res://cinema/charms.gdshader")
	for u in g.enemies+g.friends:
		if not is_instance_valid(u.body):continue
		if not u.alive or u.kind!="FALCON":
			u.body.hide()
			continue
		first=mini(first,u.site>>1)
		cast.append(u)
		# Unit.pos reads the local position. Animate the parent instead of
		# moving the crew to the cloud set in the mission's final snapshot.
		var stand:=Node3D.new()
		g.add_child(stand)
		u.body.reparent(stand,false)
		stands[u]=stand
		u.body.show()
	if g.boss and is_instance_valid(g.boss.body):g.boss.body.hide()
	if g.mission==0:g.sky.lane.home()
	daylight=not g.host.night
	if g.mission==1:
		# The return shot is in the source sky coordinate system. The
		# extra harbour runway and the mountain battle stay out of frame.
		g.sky._cloud.set_shader_parameter("deck",Vector2(-6400.,10600.))
		g.sky._cloud.set_shader_parameter("lift",0.)
		g.sky._cloud.set_shader_parameter("ridge",false)
	if daylight:
		# The flight ends here. This instance belongs to the local world,
		# and the next sortie constructs a fresh weather pass.
		var sky=g.sky
		# A fortress exercise leaves the storm at 18% of the last
		# colour cue. Crown and the short sortie reach full sunset.
		var sunset:=.52+.48*smoothstep(.04,.90,.18) if g.record_mode=="ship" else 1.
		goal=Vector4(.07,.93,0.,0.) if g.mission==1 else Vector4(0.,0.,1.-sunset,sunset)
		weather=goal if g.host.practice else sky._weather
		middle=goal if g.host.practice else sky._middle
		sky._overlay.shader=RETURN_LIGHT
		sky._overlay.set_shader_parameter("ridge",g.mission==1)
		sky._overlay.set_shader_parameter("sun",sky.SUN.normalized())
		sky._overlay.set_shader_parameter("layer",sky._buffer.get_texture())
		sky._overlay.set_shader_parameter("detail",sky._cloud.get_shader_parameter("detail"))
		sky._environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		sky._environment.ambient_light_color=Color("b7b5ed")
	g.cam.near=.12
	bounce=DirectionalLight3D.new()
	bounce.light_energy=.55 if g.host.night else .87
	bounce.light_color=Color("c2dafa")
	bounce.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	g.add_child(bounce)
	bounce.look_at(Vector3(.28,-.58,-.92),Vector3.UP)
	var fade:=ColorRect.new()
	fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fade.color=Color.BLACK
	fade.name="ReturnFade"
	g.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _trail(fx,p:Vector3,behind:Vector3,width:float,strength:float):
	var previous:=p
	for i in range(1,19):
		var f:=float(i)/18.
		var end:=p+behind*(80.*f)+Vector3.UP*(1.7*f*f)
		fx._line(0,previous,end,width*(1.+f),width*(1.05+f),Color("ffeacb",strength*pow(1.-f,1.28)),1.46)
		previous=end

func _place(camera,b:Basis,s:Vector2,x:float,y:float,z:float)->Vector3:
	return camera.position+b*(Vector3(s.x*(x-.5),s.y*(.5-y),-1.)*z)

func _wings(g,d:Vector2,t:float,u:float,aspect:float,dt:float):
	var crop:=maxf(1.,1.45/aspect)
	var full:bool=cast.size()==g.ALLY.size()
	for ally in cast:
		var row:int=(ally.site>>1)-first
		var side:=1 if ally.site%2 else -1
		var x:float
		var y:float
		var z:float
		var q:Basis
		if row:
			x=.716+.093*(row-1)+.017*side-.128*u
			y=.205-side*(.041+(row-1)*(.017+.012*u))-.009*u
			z=328.+row*54.+23.*side
			q=M.attitude(HEADING+.041*side,.045+.022*u,.19+.11*u+.058*side)
		else:
			var wave:=sin(PI*smoothstep(.45,3.64,t-(.38 if side>0 else 0.))) if full else 0.
			x=(.456 if side>0 else .301)-(.169 if full else .106)*u
			y=(.156 if side>0 else .229)-.021*u-.014*wave
			z=(158. if side>0 else 191.)-18.*u
			q=M.attitude(HEADING+.04*side,.039+.025*u,.19+.068*u+.46*wave)
		var p:=_place(g.cam,g.cam.basis,d,x,y,z*crop)
		stands[ally].transform=Transform3D(q,p)*ally.body.transform.affine_inverse()
		g.animate_traffic(ally,dt,.12,false)
		if row==0:
			for sign_ in [-1,1]:
				_trail(g.fx,p+q*Vector3(7.32*sign_,.46,5.86),q.z,.12,.42 if full else .25)
				g.fx._sprite(1,p+q*Vector3(1.19*sign_,-.18,8.93),2.31,Color("ffa059",.40),0.,1.)

func _motes(g,t:float,witch:bool):
	g.fx._shaders[2].set_shader_parameter("greeting_clock",t)
	var tint:=Color("ffab08") if witch else Color("ff294b")
	for i in 34:
		var f:=fposmod(i*.618+t*.54,1.)
		var a:=2.41*i+t*1.5
		var p:Vector3=g.pilot.to_global(Vector3(-.17-.67*f+.24*cos(a),-.27+.21*sin(a)+f*(.38*sin(i*7.4)-.153),.12+1.95*f))
		var intensity:=sin(PI*f)
		if i%5==0:g.fx._sprite(2,p,.087 if witch else .063,Color(tint,.958*intensity),20. if witch else 21.,1.,1. if witch else 1.83,a)
		g.fx._sprite(1,p,.12+.041*cos(a),Color(tint,.74*intensity),3. if i%3 else 0.,1.,1.,0.,1.81)

func sample(g,dt:float):
	if not ready:_start(g)
	var t:float=maxf(0.,g.cut_duration-g.cut_left)
	g.get_node("ReturnFade").modulate.a=1.-smoothstep(0.,.26,t)
	if daylight:
		var sky=g.sky
		sky._cloud.set_shader_parameter("wind",9.+t)
		sky._overlay.set_shader_parameter("moment",9.+t)
		# Same two-pole response as the closing shot in the flight renderer.
		var x:=3.1*dt
		var a:=exp(-x)
		weather=weather*a+middle*(x*a)+goal*(1.-a-x*a)
		middle=middle.lerp(goal,1.-a)
		var strength:=smoothstep(.55,1.,weather.w)
		sky._overlay.set_shader_parameter("gold",strength)
		sky._cloud.set_shader_parameter("weather",weather)
		sky._sky.set_shader_parameter("weather",weather)
		sky._sun.light_color=Color("ffded0").lerp(Color("ffd9aa"),strength)
		sky._environment.ambient_light_energy=.53
		sky._sun.light_energy=1.29
		bounce.light_energy=.71
		sky._environment.ambient_light_color=Color("b7b5ed").lerp(Color("cbb0d8"),strength)
		bounce.light_color=Color("c2dafa").lerp(Color("ddd3c3"),strength)
		if g.mission==1:
			sky._sun.light_color=Color("ffb595")
			sky._environment.ambient_light_color=Color("cc97e5")
			bounce.light_color=Color("d1afe0")
	var u:=smoothstep(-.21,4.4,t)
	var cam:Camera3D=g.cam
	var aspect:=cam.get_viewport().get_visible_rect().size.aspect()
	var stack:=1.-smoothstep(.79,1.4,aspect)
	var opening:=1.-smoothstep(-.46,1.93,t)
	cam.fov=46.-4.*u
	cam.basis=M.attitude(.018+.214*u+.154*stack,.002+.012*u,.095-.13*u)
	if daylight:
		# A cockpit preference must not suppress the flare on this exterior lens.
		var source:Vector3=cam.basis.inverse()*g.sky.SUN.normalized()
		var axis:=Vector2(source.x/aspect,-source.y)/(-source.z*tan(deg_to_rad(cam.fov)*.5))
		g.sky._overlay.set_shader_parameter("iris",Vector3(.5+.5*axis.x,.5+.5*axis.y,clampf(7.*(1.-maxf(absf(axis.x),absf(axis.y))),0.,1.)))
	var d:=Vector2(aspect,1.)*2.*tan(deg_to_rad(cam.fov)*.5)
	var width:=minf(.92/aspect,lerpf(.514,.708,stack))
	var depth:float=LENGTH[g.host.plane]/(width*d.x)*(1.+.46*opening)
	var x:=lerpf(.719-.054*u,.59,stack)
	var y:=lerpf(.537+.041*u,.69,stack)
	var center:=Vector3(0.,5470. if g.mission==1 else 4290.,-1650.)+M.direction(HEADING,.038)*((t-2.4)*178.)
	cam.position=center+cam.basis*(Vector3(d.x*(.5-x),d.y*(y-.5),1.)*depth)
	var jet:=M.attitude(HEADING,.053+.059*u,.19+.52*sin(u*PI))
	g.hero.transform=Transform3D(jet,center)
	A.animate_unit(g.hero,dt,.2,false,.2+.13*cos(t*1.6))
	for side in [-1,1]:_trail(g.fx,g.hero.to_global(A.wingtip(g.hero,side)),jet.z,.041,.32)
	_wings(g,d,t,u,aspect,dt)
	var witch:bool=g.host.pilot==1
	var portrait:=minf(lerpf(.583,.31,stack),aspect*(.314+.21*stack if witch else .612))
	var z:=2.08/(portrait*d.y)*(1.+.88*opening)
	g.pilot.position=_place(cam,cam.basis,d,.267+.083*opening+.011*sin(t*1.38),lerpf(.538,.46,stack)+.008*cos(t*2.15)+.147*opening,z)
	g.pilot.basis=M.attitude(-2.45-.407*u-.106*stack-(.146 if witch else 0.),.054+.028*sin(t*2.),-.05)
	salute.sample(g,t,stack,dt)
	_motes(g,t+11.2,witch)
