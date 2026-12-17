extends RefCounted
## Parallel tracking dolly. Only the render camera moves. The chase spring and
## flight controls run uninterrupted behind it, even for a cockpit departure.
const CROSS:=1.96
const DURATION:=4.42
const LENGTH:=[21.4,18.1,19.1,15.45]
const FILTER=preload("res://flyby/shutter.gdshader")
var active:=false
var age:=0.
var side:=-1
var water:Variant=null
var low:=false
var distance:=0.
var velocity:=Vector3.ZERO
var radial:=0.
var pan:=0.
var run:=0.
var offset:=0.
var rise:=0.
var eye:=Vector3.ZERO
var _last:=Vector3.ZERO
var _origin:=Vector3.ZERO
var _lag:=Vector3.ZERO
var _forward:=Vector3.FORWARD
var _right:=Vector3.RIGHT
var _lift:=Vector3.UP
var _panel:MeshInstance3D
var _shutter:ShaderMaterial
var _sweep:=Vector2.ZERO

func cancel():
	active=false
	if is_instance_valid(_panel):_panel.hide()

func suspend(value:bool):
	if is_instance_valid(_panel):_panel.visible=active and not value and _shutter.get_shader_parameter("shutter")!=Vector2.ZERO

func pan_blur()->Vector2:
	return _sweep if active and is_instance_valid(_panel) and _panel.visible else Vector2.ZERO

func photo(g,camera:Camera3D,exposed:bool):
	if not active:return
	if not exposed:
		suspend(true)
		return
	var size:=camera.get_viewport().get_visible_rect().size
	_expose(g,size.aspect(),camera,true)

func available(g)->bool:
	if g.clearance.alert or g.human or g.detach>0. or g.return_t>0. or g.cut or g.down or g.phase_done or g.air.pending or g.bastion.regroup:return false
	if g.tracking or g.track_held>.26 or g.tracker.look>.015 or g.map_open or g.sigil.active or g.storm_pattern.pattern:return false
	if g.warning_eta<2.35 or g.inbound and (g.inbound.eta<2.35 or g.inbound.distance<430.):return false
	for point in g.incoming:
		if g.pos.distance_squared_to(point)<430.*430.:return false
	# A low, level water pass is valid. The predicted contact point matters
	# when flying into a slope. Do not take over the view on an unsafe path.
	if g.pos.y<2600.:
		for i in range(1,6):
			var p:Vector3=g.pos+g.velocity*(.12*i)
			if p.y<=g.sky.height_at(p.x,p.z)+1.65:return false
	return true

func clear(g,point:Vector3,from:Vector3)->bool:
	var delta:=point-from
	var distance_:=delta.length()
	if distance_<24.:return false
	if g.mission==0 and g.phase==6 and g.boss and not g.bastion.lost and g.bastion.center.distance_to(from)<700.+distance_:
		var inverse:Basis=g.bastion.q.transposed()
		var a:Vector3=inverse*(from-g.bastion.center)
		var v:=inverse*delta
		var steps:=ceili(distance_/10.)
		for i in range(1,steps+1):
			var q:=a+v*(float(i)/steps)
			var x:=absf(q.x)
			if x<607. and q.z> -288.+.59*x and q.z<(185. if x<179. else 149.-.125*(x-180.)) and absf(q.y)<(115. if x<124. else 67. if x<370. else 44.):return false
	if minf(from.y,point.y)>2460.:return true
	if g.hits_scenery(from,point):return false
	var n:=ceili(distance_/1.82)
	for i in range(n,0,-1):
		var p:=from+delta*(float(i)/n)
		if p.y<g.sky.height_at(p.x,p.z)+(1.22 if i==n else .64):return false
	return true

func _level(g):
	water=g.sky.water_level if g.sky.terrain_height(g.pos.x,g.pos.z)<=g.sky.water_level+.04 else null

func start(g,direction:=0)->bool:
	if not available(g):return false
	_origin=g.pos
	_forward=g.velocity.normalized() if g.velocity.length_squared()>=25. else -g.hero.basis.z
	_right=_forward.cross(Vector3.UP)
	if _right.length_squared()<.035:_right=g.hero.basis.x
	_lift=_right.cross(_forward).normalized()
	_right=_forward.cross(_lift).normalized()
	_lag=Vector3.ZERO
	age=0.
	_level(g)
	low=water!=null and g.pos.y-water<38.
	var rate:=clampf(.71*g.speed,72.,118. if low or g.pos.y<2460. else 173.)
	offset=clampf(.34*rate,37.,55.)
	var request:=direction if direction else -side
	var height:=clampf(-.66*(g.pos.y-water),-6.,1.) if low else 22. if request>0 else -12.
	for v in [[request,height,1.],[-request,height,1.],[request,27.,.72],[-request,39.,.62],[request,63.,.41]]:
		side=v[0]
		rise=v[1]
		run=rate*v[2]
		_place(g,0.)
		if not clear(g,eye,g.pos):continue
		_last=eye
		active=true
		return true
	return false

func toggle(g):
	if active:
		cancel()
		return
	if not start(g) and not g.cut and not g.down and not g.sigil.active and not g.storm_pattern.pattern:
		g.announced("切回战机可用掠影机位" if g.human else "当前航线不宜跟拍",1.16)

func _place(g,dt:float):
	var drift:Vector3=(g.pos-_origin).slide(_forward)
	_lag=_lag.lerp(drift,1.-exp(-dt*6.7))
	var delta:=age-CROSS
	eye=g.pos+(_lag-drift).limit_length(6.)-_forward*run*delta+_right*side*offset+_lift*(rise+(.65 if low else 2.9)*delta)
	if low:eye.y=maxf(eye.y,g.sky.water_level+1.65)

func advance(g,dt:float,aspect:float):
	if not active:return
	age+=dt
	_level(g)
	_place(g,dt)
	if age>=DURATION or not available(g) or not clear(g,eye,g.pos):
		cancel()
		return
	var look:Vector3=g.pos-eye
	distance=look.length()
	look/=distance
	velocity=g.velocity-((eye-_last)/dt if dt>.00001 else Vector3.ZERO)
	_last=eye
	radial=velocity.dot(look)
	pan=side*clampf(radial/run,-.91,.91)
	var closest:=1.-smoothstep(0.,run*1.42,absf((age-CROSS)*run))
	var length_:float=LENGTH[g.host.plane]
	var width:=length_*(1.85+1.87*(1.-closest)+.35*smoothstep(0.,1.6,age-CROSS))
	var aperture:=maxf(width/clampf(aspect,.7,2.12),length_*1.14)
	var axis:=look.cross(_lift).normalized()
	var above:=axis.cross(look)
	var lead:=(.09-.034*closest)*clampf(velocity.dot(axis)/run,-1.,1.)
	var drift:=.0011*closest if g.host.hud_shake else 0.
	var target:Vector3=g.pos+axis*width*(lead+drift*sin(28.*age))+above*aperture*(.044+.026*cos(1.1*age)+drift*cos(33.*age))
	g.cam.position=eye
	g.cam.look_at(target,above)
	g.cam.fov=rad_to_deg(2.*atan(aperture/(2.*distance)))
	g.hero.show()
	g.pilot.show()
	_expose(g,aspect,g.cam)

func _expose(g,aspect:float,c:Camera3D,still:=false):
	if ((not g.host.hud_shake or g.host.quality==0) and not still) or DisplayServer.get_name()=="headless":
		if is_instance_valid(_panel):_panel.hide()
		return
	if not _panel:
		_shutter=ShaderMaterial.new()
		_shutter.shader=FILTER
		_shutter.render_priority=-121
		_panel=MeshInstance3D.new()
		_panel.name="PanningExposure"
		_panel.mesh=QuadMesh.new()
		_panel.mesh.size=Vector2(2.,2.)
		_panel.material_override=_shutter
		_panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_panel.ignore_occlusion_culling=true
		_panel.custom_aabb=AABB(Vector3.ONE*(-65000.),Vector3.ONE*130000.)
		g.add_child(_panel)
	var depth:float=maxf(.05,(c.position-g.pos).dot(c.basis.z))
	var height:=2.*depth*tan(deg_to_rad(c.fov*.5))
	var v:=c.basis.transposed()*velocity
	var shutter:=(Vector2(-v.x,v.y)*(.008/height)).limit_length(.049)
	shutter.x/=aspect
	var center:=c.unproject_position(g.pilot.global_position)/c.get_viewport().get_visible_rect().size
	_sweep=shutter
	_shutter.set_shader_parameter("shutter",shutter)
	_shutter.set_shader_parameter("depth_jet",depth)
	_shutter.set_shader_parameter("pod",Vector3(center.x,center.y,2.46/height))
	_panel.visible=shutter.length_squared()>0.0000001
