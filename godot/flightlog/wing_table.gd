extends SubViewport
## The formation inspector has a private world. No transform, animation or
## effect in the paused sortie is ever advanced while the player rewinds.
const Contacts=preload("res://contacts/models.gd")
const Wreck=preload("res://air/wreck.gd")
const WingPanel=preload("res://hud/wing_review.gd")
const FontFace=preload("res://assets/ui/CJK.ttf")
const SUN=Vector3(.83,.45,.35)
const BACK=preload("res://flightlog/wing_sky.gdshader")
var cam:=Camera3D.new()
var backdrop:=ShaderMaterial.new()
var jets:={}
var labels:=Control.new()
var letter:=FontVariation.new()
var tag_list:=[]
var wreck:Wreck
var fall_age:=-1.
var framed:=false
var prev:=[]

func setup(b):
	own_world_3d=true
	size=Vector2i(1089,464)
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	cam.fov=36.
	cam.near=.5
	cam.far=165000.
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c5dbff")
	env.ambient_light_energy=.61
	cam.environment=env
	add_child(cam)
	cam.current=true
	_light(SUN,Color("ffe1be"),1.77)
	_light(Vector3(-.6,.48,-.5),Color("8bbeff"),1.05)
	var sky:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.
	sky.mesh=quad
	sky.position.z=-2.
	sky.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.shader=BACK
	backdrop.set_shader_parameter("field",b.game.sky._cloud.get_shader_parameter("detail"))
	backdrop.set_shader_parameter("lens",Vector2(Vector2(size).aspect(),1.)*tan(deg_to_rad(18.)))
	backdrop.set_shader_parameter("key",SUN.normalized())
	sky.material_override=backdrop
	cam.add_child(sky)
	for id in WingPanel._slots(b):
		if id:
			jets[id]=Contacts.make("FALCON",0,true,b.squad[id].site,0)
			add_child(jets[id])
	letter.base_font=FontFace
	letter.variation_opentype={0x77676874:760}
	letter.variation_transform=Transform2D(Vector2(.91,0.),Vector2(0.,1.),Vector2.ZERO)
	labels.size=size
	labels.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(labels)
	labels.draw.connect(_marks)

func _light(dir:Vector3,tint:Color,energy:float):
	var lamp:=DirectionalLight3D.new()
	lamp.light_color=tint
	lamp.light_energy=energy
	add_child(lamp)
	lamp.look_at(-dir,Vector3.UP)

func _age(b,loss:Dictionary,index:int,t:float)->float:
	if loss.is_empty() or loss.time>b.cursor or not b.detail:return -1.
	var age:float=t-loss.at
	if age<0. or age>=2.85:return -1.
	while index>0 and b.history[index].t>loss.time:
		if b.history[index].cut_:return -1.
		index-=1
	return age

func sample(b):
	var state:=[b.cursor,b.selected,b.zoom,b.orbit,b.detail]
	if state==prev:return
	prev=state
	var index:int=b._index(b.cursor)
	var a=b.history[index]
	var n=b.history[mini(index+1,b.history.size()-1)]
	var f:=0. if n.cut_ else clampf((b.cursor-a.t)/maxf(.001,n.t-a.t),0.,1.)
	var loss:Dictionary=b.losses.get(b.selected,{})
	fall_age=_age(b,loss,index,lerpf(a.sim_clock,n.sim_clock,f))
	var positions:Array[Vector3]=[]
	for id in jets:
		var plane=jets[id]
		plane.visible=a.jets.has(id)
		if not plane.visible:continue
		var start:Array=a.jets[id]
		var end:Array=n.jets.get(id,start)
		var final_pose:Transform3D=end[0]
		if not n.jets.has(id) and b.losses.has(id) and is_equal_approx(b.losses[id].time,n.t):
			var hit:Dictionary=b.losses[id]
			final_pose=Transform3D(hit.q,hit.pos)
		plane.transform=start[0].interpolate_with(final_pose,f)
		plane.time=lerpf(start[2],end[2],f)
		plane.thrust=lerpf(start[3],end[3],f)
		plane.turn=lerpf(start[4],end[4],f)
		Contacts.animate(plane,0.,plane.turn,false)
		positions.append(plane.position)
	if loss and loss.time<=b.cursor:positions.append(loss.pos)
	var center:Vector3=a.position
	var forward:=Vector3.FORWARD
	framed=b.detail and (fall_age>=0. or (jets.has(b.selected) and jets[b.selected].visible))
	if fall_age>=0.:
		center=Wreck.focus(loss,fall_age)
		forward=-loss.q.z
	elif framed:
		center=jets[b.selected].position
		forward=-jets[b.selected].basis.z
	elif positions:
		var bounds:=AABB(positions[0],Vector3.ZERO)
		for p in positions:bounds=bounds.expand(p)
		center=bounds.get_center()
	var radius:=66.
	for p in positions:radius=maxf(radius,p.distance_to(center))
	var dist:float=(28.+95.*smoothstep(0.,2.45,fall_age) if framed else radius*1.33/sin(deg_to_rad(18.)))*b.zoom
	var az:float=b.orbit.x-atan2(forward.x,-forward.z)
	var el:float=b.orbit.y
	cam.position=center+Vector3(sin(az)*cos(el),sin(el),cos(az)*cos(el))*dist
	cam.look_at(center)
	backdrop.set_shader_parameter("wide",float(not framed))
	backdrop.set_shader_parameter("floorY",center.y-radius*.95)
	backdrop.set_shader_parameter("distance_to_view",dist)
	backdrop.set_shader_parameter("eye",cam.position)
	backdrop.set_shader_parameter("frame",cam.basis)
	if fall_age>=0.:
		if not wreck:
			wreck=Wreck.new()
			add_child(wreck)
			wreck.setup(b.game)
		wreck.sample(b.game,loss,fall_age,cam)
	elif wreck and wreck.replay_slot>=0:wreck.clear()
	tag_list.clear()
	if not framed and DisplayServer.get_name()!="headless":_trails(b,index)
	labels.queue_redraw()
	render_target_update_mode=SubViewport.UPDATE_ONCE

func _trails(b,index:int):
	for id in jets:
		var jet=jets[id]
		if not jet.visible or cam.is_position_behind(jet.position):continue
		var path:=PackedVector2Array([cam.unproject_position(jet.position)])
		for k in range(index,-1,-1):
			var s=b.history[k]
			if not s.jets.has(id) or s.t<b.cursor-6.:break
			var p:Vector3=s.jets[id][0].origin
			if cam.is_position_behind(p):break
			path.append(cam.unproject_position(p))
			if s.cut_:break
		var who=b.squad[id]
		var row:=[path,who.label,Color.WHITE if id==b.selected else WingPanel.TINT[who.site>>1],id==b.selected]
		if id==b.selected:tag_list.push_front(row)
		else:tag_list.append(row)
	var loss:Dictionary=b.losses.get(b.selected,{})
	if loss and b.cursor>=loss.time and not cam.is_position_behind(loss.pos):
		tag_list.push_front([PackedVector2Array([cam.unproject_position(loss.pos)]),loss.name_,WingPanel.LOST,true])

func _marks():
	for row in tag_list:
		if row[0].size()>1:labels.draw_polyline(row[0],Color(row[2],.46),1.7,true)
	var taken:Array[Rect2]=[]
	for row in tag_list:
		var p:Vector2=row[0][0]
		var tint:Color=row[2]
		var w:=letter.get_string_size(row[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12.
		labels.draw_circle(p,5.,Color("07192d"))
		labels.draw_polyline([p+Vector2.UP*6,p+Vector2.RIGHT*6,p+Vector2.DOWN*6,p+Vector2.LEFT*6,p+Vector2.UP*6],tint,1.7,true)
		if row[3]:labels.draw_arc(p,10,0.,TAU,28,tint,1.5,true)
		for offset in [0,-1,1,-2,2,-3,3]:
			var rect:=Rect2(clampf(p.x-w*.5,1.,size.x-w-1.),p.y-34.-22.*offset,w,19.)
			if rect.position.y<1. or rect.end.y>size.y or taken.any(func(box):return box.intersects(rect.grow(1.))):continue
			taken.append(rect)
			labels.draw_rect(rect,Color("031425cf"))
			labels.draw_string(letter,rect.position+Vector2(6,15),row[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,tint)
			break
