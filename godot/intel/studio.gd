extends SubViewport
## The dossier renders the actual articulated flight components. Each
## inspection uses a private world and leaves gameplay aim and time alone.
const Craft=preload("res://contacts/models.gd")
const Pilot=preload("res://encounter.gd").Unit
const Wing=preload("res://air/heraldry/flight.gd")
const Ice=preload("res://ferry/tundra.gd")
const Sun=preload("res://solstice/wings/frame.gd")
const Lark=preload("res://ground/lark.gd")
const Index=preload("res://intel/index.gd")
const FRAME=Rect2(480,132,1060,497)
var cam:=Camera3D.new()
var jet
var decoration
var key:=""
var angle:=-.94
var lift:=.51
var distance:=1.
var time:=0.
var still:=false
var drag:=false
var touch:=0.
var aurora:ShaderMaterial
var light:=DirectionalLight3D.new()

func _init():
	size=Vector2i(1272,596)
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_4X
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(cam)
	cam.fov=26.
	cam.near=.2
	cam.far=800.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("101829")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bcdcff")
	env.ambient_light_energy=.88
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	cam.environment=env
	add_child(light)
	light.light_energy=1.42
	light.rotation_degrees=Vector3(-41,32,0)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-26,162,0)
	rim.light_color=Color("ffe4bc")
	rim.light_energy=1.36
	add_child(rim)

func exhibit(a,id:String):
	if jet:
		jet.body.hide()
		jet.body.queue_free()
	aurora=null
	key=id
	jet=Pilot.new()
	jet.name_=Index.FILES[key][0]
	jet.air=true
	jet.site=0
	var index:=5
	var tag:="GUARD"
	match id:
		"CROWN","BREAKWING":
			index=4
			tag="CROWN"
		"RAIJU","GUARD","SHRIKE","OWL":index=4
		"LARK":tag="INTERCEPTOR"
		"RAIDER":
			index=0
			tag="RAIDER"
		"SHUTTER":
			index=2
			tag="BANDIT"
		"SKUA","KITE","OSPREY","RIME","TIDE","SNOW","SUNBIRD","MANTIS","GLASS","SUNDOG","PRISM":
			index=4 if id in Index.RIME or id in ["OSPREY","SUNBIRD"] else 0 if id in ["SKUA","KITE"] else 2
			tag="CROW" if id=="KITE" else "BANDIT"
		"ECHO":
			index=3
			tag="JAMMER"
	jet.kind=tag
	decoration=null
	var skin:=Index.SPECIAL.find(key)
	if key in Index.FAIRIES:
		jet.body=preload("res://shade/avatar.gd").new()
		jet.body.build(Index.FAIRIES.find(key))
	elif skin>=0:
		jet.body=Craft.Aircraft.make_jet(skin,2)
		Craft.Aircraft.set_livery(jet.body,6+skin)
		if skin<2:
			decoration=preload("res://rival/sky/plumage.gd").new()
			decoration.mount(null,jet,skin==1)
		else:
			decoration=preload("res://rival/polar/mantle.gd").new()
			jet.body.add_child(decoration)
			decoration.build(skin==3)
	else:jet.body=Craft.make(tag,index,false,1 if id=="BREAKWING" else 6 if id=="SUZAKU" else 0,0)
	add_child(jet.body)
	jet.body.visible=true
	if id=="BREAKWING":
		decoration=preload("res://intel/braid.gd").new()
		decoration.mount(jet.body)
	if id=="SHUTTER":decoration=preload("res://solstice/mirage/shutter_art.gd").new()
	if id=="IBIS":decoration=preload("res://vault/ibis/flight.gd").decorate(jet.body)
	if id=="OWL":decoration=preload("res://vault/owl/flight.gd").decorate(jet.body)
	if id=="SHRIKE":preload("res://express/shrike/flight.gd").decorate(jet.body)
	if id=="MAGPIE":
		decoration=preload("res://express/magpie/flight.gd").decorate(jet.body)
		decoration.set_process(false)
	if id=="SUZAKU":
		jet.body.get_meta("deck_finish").set_shader_parameter("phoenix",true)
		decoration=preload("res://ground/phoenix/plumage.gd").new()
		decoration.open(jet.body,Vector3.DOWN*2.8)
		decoration.root.scale=Vector3.ONE*.0115
		decoration.guide.hide()
		decoration.material.set_shader_parameter("live",1.)
		decoration.material.set_shader_parameter("charge",1.)
	if id=="RAIJU":
		var coat:ShaderMaterial=jet.body.get_meta("deck_finish")
		coat.set_shader_parameter("tempest",true)
		coat.set_shader_parameter("tailArt",a.waves.portrait("raiju"))
	if id=="AURORA":
		var shell:=ShaderMaterial.new()
		shell.shader=preload("res://ferry/aurora/ice.gdshader")
		aurora=shell
		shell.set_shader_parameter("strength",1.37)
		shell.set_shader_parameter("original",1.)
		shell.set_shader_parameter("tint",Vector3(1.87,.72,.23))
		for obj in jet.body.find_children("*","MeshInstance3D",true,false):
			if obj.name==&"Body":obj.material_override=shell
	time=1.48
	reset_view()
	tick(a,0.)

func reset_view():
	angle=-.93
	lift=.50
	if key in Index.FAIRIES:
		angle=-.34 if key=="WISP" else .34
		lift=.16
	elif key=="BREAKWING":
		angle=-.44
		lift=.66
	elif key=="SHUTTER":
		angle=-.4
		lift=.24
	distance=1.
	still=false
	drag=false
	touch=0.

func input(e):
	if e is InputEventMouseButton:
		if not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:drag=false
		elif FRAME.has_point(e.position):
			if e.button_index==MOUSE_BUTTON_LEFT:drag=e.pressed
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				distance=clampf(distance+(-.105 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .105),.51,1.48)
				touch=5.
			return true
	elif e is InputEventMouseMotion and drag:
		angle-=e.relative.x*.007
		lift=clampf(lift+e.relative.y*.006,.0 if key in Index.FAIRIES else -1.4,1.4)
		touch=5.
		return true
	return false

func tick(a,dt:float):
	var v:=Input.get_vector("glance_left","glance_right","glance_up","glance_far")
	if a.pad and a.device>=0:
		var stick:=Vector2(Input.get_joy_axis(a.device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(a.device,JOY_AXIS_RIGHT_Y))
		if stick.length()>.17:v=stick
	if v.length()>.05:
		angle+=v.x*dt*2.28
		lift=clampf(lift-v.y*dt*1.65,.0 if key in Index.FAIRIES else -1.4,1.4)
		touch=5.
	var zoom:=Input.get_action_strength("brake")-Input.get_action_strength("speed_up")
	if absf(zoom)>.1:distance=clampf(distance+zoom*dt*.86,.51,1.48)
	touch=maxf(.0,touch-dt)
	if not still:
		time+=dt
		if touch<=0. and not drag:angle+=dt*.18
	if key not in Index.FAIRIES:Craft.animate(jet.body,0. if still else dt,.13*sin(time),false)
	if key in Index.FAIRIES:
		var charge:=smoothstep(.03,.94,-cos((time-1.48)*1.38))
		jet.body.pose(.0 if still else dt,.28*sin(time*1.16),charge,1.)
	elif key=="SUZAKU":
		decoration.wheel.rotation.y=time*.325
		decoration.material.set_shader_parameter("pulse_time",time)
	elif key=="BREAKWING":decoration.pose(jet.body,.0 if still else dt,time)
	elif key in Index.SPECIAL:
		var phase:=.45+.4*sin(time*2.)
		if jet.body.index<2:decoration.animate(null,jet,time,phase)
		else:decoration.pose(jet.body,time,phase,false)
	elif key=="IBIS":preload("res://vault/ibis/attire.gd").flex(decoration,time,.38,false)
	elif key=="OWL":decoration.pose(time,.53+.38*sin(time*2.),false)
	elif key=="MAGPIE":decoration.pose(time,.45+.4*sin(time*2.),false)
	elif key=="SHRIKE":jet.body.get_meta("deck_finish").set_shader_parameter("chant",.45+.4*sin(time*2.))
	elif key in Wing.FAMILIES:Wing.display(jet,key,time)
	elif key in Index.RIME:
		Ice.display(jet,"RIME",time)
		preload("res://ferry/chorus/plumes.gd").equip(jet,Index.RIME.find(key))
	elif key=="OSPREY":preload("res://ferry/chorus/fisher.gd").display(jet,time,.5+.5*sin(time*1.35))
	elif key in ["SKUA","KITE","ECHO"]:Ice.display(jet,key,time)
	elif key=="SHUTTER":
		Sun.showcase(jet,"GLASS",time)
		Sun.animate(jet,time,.97,true)
		# A scale model of the projected wing. Fold it away as the viewer
		# orbits behind the aircraft, keeping the rotors visible.
		var lock:=.69-.31*cos(time*1.47)
		var fade:=1.-smoothstep(.04,.53,cos(angle))
		decoration.draw(jet.body,Vector3(.0,1.,22.),Vector3.BACK,Vector3.ZERO,time,lock,.0,fade,false)
		if decoration.root:decoration.root.scale=Vector3.ONE*.104
	elif key in Index.ROSTER[3]:Sun.showcase(jet,key,time)
	elif key=="LARK":Lark.display(jet,time)
	if aurora:aurora.set_shader_parameter("travel",time)
	var radius:float=Index.FILES[key][6]*distance*(1.64 if key in Index.RIME or key in ["SKUA","SUNDOG","KITE"] else 1.46)
	var pivot:=Vector3.UP*1.5 if key in Index.FAIRIES else Vector3.ZERO
	cam.position=pivot+Vector3(sin(angle)*cos(lift),sin(lift),-cos(angle)*cos(lift))*radius
	cam.look_at(pivot)
	light.rotation.y=angle+.46
