extends RefCounted
## All poses are in the unit's own -Z-forward, metre frame. Steering owns
## the root basis, so the original presentation scale lives on visuals only.
const Aircraft=preload("res://aircraft.gd")
const AirLight=preload("res://contacts/irradiance.gd")
const ENAMEL=preload("res://contacts/enamel.gdshader")
const ACE=preload("res://contacts/ace.gdshader")
const FORMATION=preload("res://contacts/formation.gdshader")
const LAMPS=preload("res://contacts/lamps.gdshader")
const STREAM=preload("res://contacts/stream.gdshader")
const HULLS={
	"polaris":preload("res://contacts/polaris.res"),
	"egret":preload("res://contacts/egret.res"),
	"bandit":preload("res://contacts/bandit.res"),
	"jammer":preload("res://contacts/jammer.res"),
	"raider":preload("res://contacts/raider.res"),
	"crow":preload("res://contacts/crow.res")
}
const WINGS={
	"bandit":preload("res://contacts/bandit_wing.res"),
	"jammer":preload("res://contacts/jammer_wing.res"),
	"raider":preload("res://contacts/raider_wing.res"),
	"crow":preload("res://contacts/crow_wing.res")
}
const TRAILS={
	"polaris":Color("94ffd7"),"egret":Color("bcecff"),
	"bandit":Color("ff2840"),"jammer":Color("a948ff"),
	"raider":Color("ff6816"),"crow":Color("ff1b4b")
}
const EMBERS={"bandit":Color("ff6931"),"jammer":Color("e38bff"),"raider":Color("ffad27"),"crow":Color("ff3855")}
const ACE_SCALE=1.59

class Flight extends Node3D:
	# Preserve the photo log's motion fields for non-fighter escorts.
	var index:=0
	var time:=0.0
	var turn:=0.0
	var thrust:=0.0
	var role: String
	var phase: float
	var civil: bool
	var coverage:=1.
	var lacquer:ShaderMaterial
	var light:ShaderMaterial
	var trail:MeshInstance3D
	var outlet:Vector3
	var last:Vector3
	var last_time:=-1.0
	var last_light:=-1.
	var lost:=0.
	var wake:Array[Vector3]=[]
	var clocks:Array[float]=[]

static func make(kind:String,index:int,ally:bool,site:int,phase:int) -> Node3D:
	var role:=""
	match kind:
		"RECON": role="egret" if phase==4 else "polaris"
		"TRANSPORT","CRANE": role="egret"
		"BANDIT": role="raider" if phase in [1,4] else "bandit"
		"JAMMER","RAIDER","CROW","POLARIS","EGRET": role=kind.to_lower()
		"FALCON":
			if ally: return _falcon(clampi(site,0,7))
		"GUARD","CROWN","INTERCEPTOR":
			if index in [4,5]: return _ace(index,clampi(site+1,1,3) if kind=="CROWN" else 0)
	if role.is_empty(): return null
	var u:=Flight.new()
	u.name=role.capitalize()
	u.role=role
	u.index=index
	u.civil=not WINGS.has(role)
	u.phase=(float(site)*2.19+0.23*1.18*site) if not u.civil else (0.0 if role=="polaris" else 1.8 if index==2 else 3.6 if site<0 else 5.4)
	u.lacquer=ShaderMaterial.new()
	u.lacquer.shader=ENAMEL
	if not u.civil:
		u.lacquer.set_shader_parameter("inlay",WINGS[role])
		u.lacquer.set_shader_parameter("lacquered",true)
	var hull:=_part(u,HULLS[role],u.lacquer,"Airframe")
	hull.scale=Vector3.ONE*(1.0 if u.civil else 0.84 if role=="crow" else 1.68)
	hull.extra_cull_margin=6.0
	u.outlet=Vector3(29.2,2.56,6.5) if u.civil else Vector3(7.39,0.31,7.81) if role=="crow" else Vector3(13,0.62,16.59)
	_lights(u)
	_trails(u)
	animate(u,0.,0.,false)
	return u

static func _part(root:Node3D,mesh:Mesh,material:Material,label:String) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.mesh=mesh
	part.material_override=material
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	return part

# The original eight allies share one Su-35 model. Pair chevrons, nose and
# fin numbers are projected on its two painted panels, leaving glass intact.
static func _falcon(slot:int) -> Node3D:
	var u:=Aircraft.make_jet(0,1)
	for part:MeshInstance3D in u.get_child(0).find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var skin:=part.mesh.surface_get_material(i) as StandardMaterial3D
			if not skin or skin.resource_name not in ["Paint_13","Paint_15"]: continue
			var coat:=ShaderMaterial.new()
			coat.shader=FORMATION
			coat.set_shader_parameter("slot",slot)
			coat.set_shader_parameter("falcon_sheet",preload("res://contacts/falcon.res"))
			coat.set_shader_parameter("skin",skin.albedo_texture)
			part.set_surface_override_material(i,coat)
	return u

static func _ace(index:int,number:int) -> Node3D:
	var u:=Aircraft.make_jet(index,2)
	var skin:=ShaderMaterial.new()
	skin.shader=ACE
	u.set_meta(&"deck_finish",skin)
	skin.set_shader_parameter("fin",Vector4(6.97,1.46,1.57,2.54) if index==4 else Vector4(5.54,1.52,2.04,2.84))
	skin.set_shader_parameter("crownNo",number)
	skin.set_shader_parameter("tailArt",preload("res://contacts/crest.res"))
	skin.set_shader_parameter("crownCodes",preload("res://contacts/numbers.res"))
	for part:MeshInstance3D in u.get_child(0).find_children("*","MeshInstance3D",true,false):
		if part.name==&"Silhouette":
			part.visibility_range_begin=520.0
			continue
		part.visibility_range_end=520.0
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i,skin)
	var formation:=Node3D.new()
	formation.name="Formation"
	for piece in u.get_children():
		u.remove_child(piece)
		formation.add_child(piece)
	u.add_child(formation)
	formation.scale=Vector3.ONE*ACE_SCALE
	var lamps:=ShaderMaterial.new()
	lamps.shader=ENAMEL
	var shape:Mesh=preload("res://contacts/felon_lamps.res") if index==4 else preload("res://contacts/raptor_lamps.res")
	_part(formation,shape,lamps,"Navigation").visibility_range_end=670.0
	return u

# Each station has its own fade. A wing crosses the chase camera before
# its neighbours and must not hide the rest of the formation.
static func escort_visibility(t:float,station:int,d:float)->float:
	var age:=t-(.28 if station<0 else .14 if station>0 else 0.)
	return smoothstep(0.,.75,age)*(1.-smoothstep(3200.,5700.,d))*smoothstep(26.,57.,d)

static func animate(body:Node3D,dt:float,bank:float,boost:bool,g=null,actor=null) -> void:
	if body is Aircraft.Unit:
		Aircraft.animate_unit(body,dt,bank,boost)
		return
	var u:=body as Flight
	if not u: return
	u.time+=dt
	u.thrust=lerpf(u.thrust,float(boost),1.0-exp(-6.*dt))
	u.turn=bank
	var distance:=u.position.distance_to(u.last)
	var speed:=distance/dt if dt>0. and u.last_time>=0. else 139.
	if not u.civil:
		if g and actor:
			u.time=g.duo.simulation_time
			u.phase=actor.site*2.19+actor.phase*.23
			speed=actor.vel.length()
			var burn:float=g.soot.burn(actor)
			if absf(burn-u.lost)>.0001:
				var loss:=burn*(Vector2(.92,.24) if g.soot.side(actor)<0. else Vector2(.24,.92))
				u.light.set_shader_parameter("loss",loss)
				u.trail.material_override.set_shader_parameter("loss",loss)
				u.lost=burn
			if absf(u.time-u.last_light)>.051:
				u.lacquer.set_shader_parameter("moon",float(g.sky._night))
				var light:=AirLight.sample(g,u.position)
				u.lacquer.set_shader_parameter("air_light",light)
				if light.z>0.:
					var fog:Color=g.sky._environment.fog_light_color.srgb_to_linear()
					var dir:Vector3=g.cam.position.direction_to(u.position)
					var sun:float=maxf(0.,dir.dot(g.sky.SUN.normalized()))
					var warm:float=0. if g.sky._night else (1.-.73*g.sky._weather.z)*pow(sun,9.)
					var tint:=Vector3(.72,.87,1.04).lerp(Vector3(1.54,1.17,.84),warm)
					u.lacquer.set_shader_parameter("mist",tint*Vector3(fog.r,fog.g,fog.b))
				u.last_light=u.time
		_hinges(u,speed,g!=null and not g.host.hud_shake)
	var clock:=u.time
	if u.civil and g and actor:
		clock=g.duo.simulation_time
		var fade:=escort_visibility(u.time,actor.site,u.position.distance_to(g.pos))
		if fade!=u.coverage:
			u.coverage=fade
			u.visible=fade>.001
			u.lacquer.set_shader_parameter("escort_alpha",fade)
			u.light.set_shader_parameter("escort_alpha",fade)
			u.trail.material_override.set_shader_parameter("strength",.52*fade)
	u.light.set_shader_parameter("beat",clock*6.84+u.phase)
	if dt>0.:
		_wake(u,distance)
		u.last=u.position

static func _hinges(u:Flight,speed:float,quiet:=false) -> void:
	var gain:=.35 if quiet else 1.
	var fast:=smoothstep(126.,238.,speed)
	var turn:=clampf(u.turn*0.84,-1.,1.)
	var breathe:=0. if quiet else sin(u.time*(3.4 if u.role=="crow" else 1.94)+u.phase)*0.034
	var sweep:=(0.115 if u.role=="raider" else 0.)+0.14*fast+0.047*absf(turn)
	for side in [-1,1]:
		var camber:float=0.037+breathe+gain*(0.175*turn*side+0.085*absf(turn)-0.073*fast)
		var angles:=Vector3(-0.012+gain*turn*side*0.036,-side*sweep,side*camber)
		u.lacquer.set_shader_parameter("port" if side<0 else "starboard",Basis.from_euler(angles))
	if u.role=="jammer":
		var angle:=u.time*(.126 if quiet else .54)+u.phase
		u.lacquer.set_shader_parameter("dial",Basis.from_euler(Vector3(gain*0.109*sin(angle),turn*0.196,angle)))

static func _lights(u:Flight) -> void:
	# Each light expands into a camera-facing soft glow in the vertex shader.
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var tip:=u.outlet*Vector3(-1 if i==0 else 1,1,1)
		var span:=3.3 if u.role=="crow" else 6.4
		var tint:Color=EMBERS.get(u.role,TRAILS[u.role])
		if i==2 and not u.civil:
			tip=Vector3(0,.76,11.26)*(.84 if u.role=="crow" else 1.68)
			span=3.9 if u.role=="crow" else 7.8
		if u.civil:
			tint=Color("ff3433") if i==0 else Color("25ffb0")
			span=4.6
			if i==2:
				tip=Vector3(0,12.55,25.42)
				tint=Color("6effca") if u.role=="polaris" else Color("48eeff")
				span=6.35
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			mesh.surface_set_uv(uv)
			mesh.surface_set_uv2(Vector2(span,float(i==2)))
			mesh.surface_set_color(tint)
			mesh.surface_add_vertex(tip)
	mesh.surface_end()
	u.light=ShaderMaterial.new()
	u.light.shader=LAMPS
	u.light.set_shader_parameter("transport",u.civil)
	_part(u,mesh,u.light,"Beacons").extra_cull_margin=7.0

static func _trails(u:Flight) -> void:
	var glow:=ShaderMaterial.new()
	glow.shader=STREAM
	glow.set_shader_parameter("tint",TRAILS[u.role])
	if u.civil:glow.set_shader_parameter("transport",true)
	glow.set_shader_parameter("strength",0.52 if u.civil else 0.36 if u.role=="crow" else 0.47)
	u.trail=_part(u,ImmediateMesh.new(),glow,"WingTrails")

static func _wake(u:Flight,distance:float) -> void:
	# Keep the two traces in the same frame as the simulation, including
	# during pauses. Discard discontinuities after a warp or cutscene skip.
	var mesh:=u.trail.mesh as ImmediateMesh
	if distance>105. or u.last_time<0.:
		u.clocks.clear()
		u.wake.clear()
		mesh.clear_surfaces()
		u.last_time=u.time
		return
	var lifetime:=1.84 if u.civil else 0.73
	while u.clocks and u.time-u.clocks[0]>lifetime:
		u.clocks.pop_front()
		u.wake.pop_front()
		u.wake.pop_front()
	var add:=u.time-u.last_time>=(.041 if u.civil else .044) and distance>0.001
	var root:=u.transform
	if add:
		u.last_time=u.time
		u.clocks.append(u.time)
		u.wake.append(root*(u.outlet*Vector3(-1,1,1)))
		u.wake.append(root*u.outlet)
	mesh.clear_surfaces()
	if u.clocks.size()<2: return
	var width:float=0.39 if u.civil else 0.49 if u.role=="crow" else 1.06
	var inv:=root.affine_inverse()
	for side in 2:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var prev:Vector3
		for i in u.clocks.size()+(0 if add else 1):
			var live:=i==u.clocks.size()
			var at:=u.outlet*Vector3(-1 if side==0 else 1,1,1) if live else inv*u.wake[2*i+side]
			var age:=0.0 if live else (u.time-u.clocks[i])/lifetime
			if i==0: prev=2.*at-inv*u.wake[2+side]
			if prev.distance_squared_to(at)<0.0001: continue
			mesh.surface_set_normal((at-prev).normalized())
			var span:float=(.64 if live else .74+1.89*age) if u.civil else 1.+age*.66
			mesh.surface_set_uv2(Vector2(width*span,float(side)))
			for sign_ in [-1.,1.]:
				mesh.surface_set_uv(Vector2(sign_,age))
				mesh.surface_add_vertex(at)
			prev=at
		mesh.surface_end()

## Build photo-mode traces from recorded poses instead of integrating the
## live clock. Seeking backward must not join the two sides of a camera cut.
static func restore_wake(u:Flight,speed:float,path:Array[Transform3D],ages:Array[float]) -> void:
	if not u.civil: _hinges(u,speed)
	u.clocks.clear()
	u.wake.clear()
	for i in path.size():
		var following:=path[i+1].origin if i+1<path.size() else u.position
		var step:=path[i].origin.distance_squared_to(following)
		if step>11025.:
			u.clocks.clear()
			u.wake.clear()
			continue
		if step<.0001: continue
		u.clocks.append(u.time-ages[i])
		u.wake.append(path[i]*(u.outlet*Vector3(-1,1,1)))
		u.wake.append(path[i]*u.outlet)
	u.last_time=u.time-.05
	_wake(u,1.)
