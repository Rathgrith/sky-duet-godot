extends RefCounted
## Project the finite stream before the HUD draws. The two right-handed
## image axes here have +Y up to preserve the original noise advection.
const SURFACE=preload("res://air/plumes_heat.gdshader")
var paths:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO])
var spans:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO])
var heat:=0.
var film:ShaderMaterial

func project(i:int,view:Transform3D,lens:Projection,near:float,reach:float)->bool:
	spans[i]=Vector4.ZERO
	var scale:=view.basis.z.length()
	var origin:=view*Vector3(0.,0.,.006)
	if scale<.001 or -origin.z<near+.5*scale:return false
	var tip:=view*Vector3(0.,0.,.006+reach*1.31)
	var clip:float=-maxf(-origin.z*.32,near+.16)
	if tip.z>clip:tip=tip.lerp(origin,(tip.z-clip)/(tip.z-origin.z))
	var reveal:=smoothstep(-.46,-.01,view.basis.z.z/scale)
	var start:float=-1./origin.z
	var end:float=-1./tip.z
	var factor:=scale*lens.y.y*.5
	var radius:=factor*start
	if reveal<.005 or radius<.0006:return false
	var spread:=smoothstep(.0006,.004,radius)*reveal
	var a:=Vector2(origin.x*lens.x.x,origin.y*lens.y.y)*(.5*start)+Vector2(.5,.5)
	var b:=Vector2(tip.x*lens.x.x,tip.y*lens.y.y)*(.5*end)+Vector2(.5,.5)
	var r:=factor*end*1.19*spread
	if a.distance_squared_to(b)<.00000001 or not Rect2(-r,-r,1.+2.*r,1.+2.*r).intersects(Rect2(a,b-a).abs().grow(.0005)):return false
	spans[i]=Vector4(radius*.51*spread,r,start,end)
	paths[i]=Vector4(a.x,a.y,b.x-a.x,b.y-a.y)
	return true

func resolve(g,burner):
	heat=0.
	if not g.host.quality or g.host.hud_shake==false or g.cut or g.human or burner.power<=.04 or not g.hero.is_visible_in_tree():return
	if "seat" in g:
		if g.seat.blend>.4:return
	elif g.host.cockpit and not g.lock_cam and not g.duo.recall:return
	var view:Transform3D=g.cam.global_transform.affine_inverse()
	var lens:Projection=g.cam.get_camera_projection()
	for i in 2:
		var pod=g.hero.flames[i]
		spans[i]=Vector4.ZERO
		if pod.is_visible_in_tree() and pod.get_child(1).visible and project(i,view*pod.global_transform,lens,g.cam.near,burner.reach[i]):
			heat=smoothstep(.04,1.,burner.power)

func render(ui,g,burner):
	resolve(g,burner)
	# Resolve wave, edge blur and exhaust together from one canvas grab.
	var shock:=Vector4.ZERO
	var motion:=Vector3.ZERO
	if g.host.hud_shake and g.host.quality>0 and not (g.human or g.cut or g.pass_cam.active or g.down):
		motion=Vector3(g.control.throttle,g.control.high,g.roll_rate)
		if g.airload.pulse>.01 and g.seat.blend<=.4:
			var center:Vector3=g.cam.global_transform.affine_inverse()*g.hero.global_position
			if center.z< -8. and center.z> -90.:
				var lens:Projection=g.cam.get_camera_projection()
				shock=Vector4(.5-.5*center.x*lens.x.x/center.z,.5-.5*center.y*lens.y.y/center.z,.105+g.airload.age*1.17,.0047*g.airload.pulse)
	if heat<=0. and shock.w<=0. and maxf(motion.x,motion.y)<.004:return
	if not ui.jet_heat:
		var rect:=ColorRect.new()
		rect.size=Vector2(1600,900)
		rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rect.z_index=-7
		ui.jet_heat=rect
		ui.add_child(rect)
	if not film:
		film=ShaderMaterial.new()
		film.shader=SURFACE
		film.set_shader_parameter("wind",g.sky._cloud.get_shader_parameter("detail"))
		ui.jet_heat.material=film
	ui.jet_heat.visible=true
	film.set_shader_parameter("motion",motion)
	film.set_shader_parameter("shock",shock)
	film.set_shader_parameter("heat",heat)
	film.set_shader_parameter("clock",g.time)
	film.set_shader_parameter("aspect",float(g.cam.get_viewport().get_visible_rect().size.aspect()))
	film.set_shader_parameter("plumes",paths)
	film.set_shader_parameter("jetSpan",spans)
