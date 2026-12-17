extends Node
## The four original arcade interiors and their pendants are native ArrayMesh
## resources. A short near/far range keeps the trim stable over distant scenery.
const SHELLS := [
	preload("res://cockpit/flanker.res"), preload("res://cockpit/hornet.res"),
	preload("res://cockpit/tomcat.res"), preload("res://cockpit/rafale.res")
]
const CHARMS := [preload("res://cockpit/amulet.res"), preload("res://cockpit/star.res")]
const COLORS := [Color("91e5df"), Color("93efaa"), Color("f7ce8e"), Color("97d6ff")]
const LIME := Color("87ffd0")
const AMBER := Color("ffd581")
const PALE := Color("e6f4ec")
const BLACK := Color("050f17")
const BRASS := Color("ad9761")
const UI_ORIGIN := Vector2(800,450)
const SKIN := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
void fragment(){
	vec3 ink = pow(COLOR.rgb,vec3(2.18));
	float grain=fract(sin(dot(floor(VERTEX.xy*3100.),vec2(12.9898,78.233)))*43758.545);
	ALBEDO=ink*(.92+.11*grain);
	SPECULAR=.15;
	ROUGHNESS=clamp(UV.x+.07*grain,.31,.94);
	METALLIC=clamp(UV.y,0.,.64);
	EMISSION=ink*.075;
}
"""

var lighting:=preload("res://cockpit/lighting.gd").new()
var sheen
var outboard
var weather=preload("res://cockpit/glass_weather.gd").new()
var instruments=preload("res://cockpit/instruments.gd").new()
var crew := preload("res://cockpit/crew.gd").new()
var stage: SubViewport
var view: Camera3D
var mirrors
var sun: DirectionalLight3D
var charm: MeshInstance3D
var model: MeshInstance3D
var plane := -1
var last_charm := 0.
var tint := LIME
var dim := 1.
var dt := 0.
var last_time := -1.
var speed := 0.
var altitude := 0.
var heading := 0.
var thrust := 0.
var pitch := 0.
var bank := 0.
var history := PackedVector2Array()
var ui
var g
var opacity:=1.


static func draw_seat(overlay, game):
	if not game.has_meta("sky_seat"):
		var cabin = new()
		game.set_meta("sky_seat",cabin)
		game.add_child(cabin)
	var seat = game.get_meta("sky_seat")
	if seat.is_node_ready():
		seat._paint(overlay,game)


func _ready():
	stage = SubViewport.new()
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	stage.gui_disable_input = true
	add_child(stage)
	view = Camera3D.new()
	view.near = .032
	view.far = 16.
	view.fov = 53.1301
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a8c4e8")
	env.ambient_light_energy = .97
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	view.environment = env
	stage.add_child(view)
	sun = DirectionalLight3D.new()
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("9bd6ff")
	fill.light_energy = .26
	fill.rotation = Vector3(-.35,-.48,0.)
	stage.add_child(fill)
	var shader := Shader.new()
	shader.code = SKIN
	var metal := ShaderMaterial.new()
	metal.shader = shader
	model = MeshInstance3D.new()
	model.material_override = metal
	stage.add_child(model)
	stage.add_child(crew)
	charm = MeshInstance3D.new()
	charm.material_override = metal
	stage.add_child(charm)
	lighting.setup(self,fill)


func _paint(overlay, game):
	ui = overlay
	g = game
	var style := clampi(g.host.plane,0,SHELLS.size()-1)
	if plane != style or charm.mesh != CHARMS[g.host.pilot]:
		plane = style
		model.mesh = SHELLS[plane]
		charm.position = Vector3(-[1.22,1.335,1.154,1.438][plane]*.972,.605,-1.944)
		charm.mesh = CHARMS[g.host.pilot]
	var quality: int = g.host.quality
	var size := Vector2i(1152,648) if quality==0 else Vector2i(1600,900)
	if stage.size != size:
		stage.size = size
		stage.msaa_3d = Viewport.MSAA_DISABLED if quality == 0 else Viewport.MSAA_2X
	var basis: Basis = g.hero.basis.orthonormalized()
	var pose: Basis = (basis.inverse()*g.cam.basis).orthonormalized()
	dt = clampf(g.time-last_time,.001,.1)
	last_time = g.time
	bank = g.bank
	speed = g.velocity.length()*3.6
	altitude = g.pos.y
	heading = fposmod(rad_to_deg(atan2(g.front.x,-g.front.z)),360.)
	thrust = clampf(.3+speed/1900.+.28*float(g.boost),.04,1.)
	pitch = asin(clampf(g.front.y,-1.,1.))
	if history.is_empty() or history[history.size()-1].x < g.time-.095:
		history.append(Vector2(g.time,g.heading_rate))
		while history[0].x < g.time-12.:
			history.remove_at(0)
	var shade: float = g.sky._dusk
	var local_sun: Vector3 = basis.inverse() * g.sky.SUN.normalized()
	var daylight := clampf(local_sun.y*.48+.47-shade*.26,.09,1.)
	tint = COLORS[plane]
	crew.pose(g,plane,dt,daylight,tint)
	thrust = clampf(thrust+crew.power*.24,.03,1.)
	dim = (.84+.16*daylight)*crew.level
	var vibration := 1. if g.host.hud_shake else .23
	last_charm = lerpf(last_charm,(.10*sin(bank)-.057*g.roll_rate+.022*sin(g.time*1.7))*vibration,1.-exp(-dt*7.))
	charm.rotation = Vector3((.1*g.gforce-.14*float(g.boost))*vibration,.05,last_charm+.072)
	# Use the damped eye in the aircraft frame, even while the exterior
	# camera is in flight between the chase arm and the cockpit.
	var head=g.get("seat")
	opacity=head.glass if head else 1.
	view.basis=head.head if head else pose
	view.position=head.offset if head else Vector3.ZERO
	if not mirrors:
		mirrors=preload("res://cockpit/mirrors.gd").new()
		mirrors.setup(self)
	if g.hero is Node3D:
		if not outboard:
			outboard=preload("res://cockpit/outboard.gd").new()
			outboard.setup(self)
		outboard.project(self)
	lighting.update(self,local_sun)
	mirrors.project(self,local_sun,daylight)
	if not sheen and quality>0:
		sheen=preload("res://cockpit/sheen.gd").new()
		sheen.setup(self)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	var shadow: bool = ui.shadowed
	ui.shadowed = false
	_glass(local_sun)
	ui.draw_texture_rect(stage.get_texture(),Rect2(0,0,1600,900),false,Color(.80,.81,.89,opacity) if g.host.night else Color(.79,.89,.96,opacity))
	if opacity>.46:instruments.show(self)
	ui.draw_set_transform_matrix(Transform2D.IDENTITY)
	ui.shadowed = shadow
	if crew.flash>0.:
		ui.center(75,"PANEL  [   %s   ]" % ["DIM","AUTO","BRIGHT"][crew.brightness],16,AMBER,true)


# Project a point on the original artwork plane, 2 m ahead at a 2 m height.
func _p(x: float,y: float,depth := 2.) -> Vector2:
	var v := view.transform.affine_inverse()*Vector3(x*.5*depth,y*.5*depth,-depth)
	return UI_ORIGIN+Vector2(v.x,-v.y)*900./maxf(.06,-v.z)


func _surface(x: float,y: float,depth := 2.) -> bool:
	var origin := _p(x,y,depth)
	if not Rect2(-230,-150,2060,1200).has_point(origin):
		return false
	var dx := (_p(x+.08,y,depth)-_p(x-.08,y,depth))/72.
	var dy := (_p(x,y-.08,depth)-_p(x,y+.08,depth))/72.
	if dx.length()>2.5 or dy.length()>2.5:
		return false
	ui.draw_set_transform_matrix(Transform2D(dx,dy,origin))
	return true


const FORMS:=[Vector4(.064,.329,.111,.031),Vector4(.024,.381,.008,.018),Vector4(.042,.352,.35,.255),Vector4(.144,.395,.083,.165)]
const EDGES:=[Vector4(.38,.96,.95,.078),Vector4(.58,1,.68,.116),Vector4(.93,.86,.49,0),Vector4(.46,.81,1,.038)]

func _glass(local_sun:Vector3):
	if not ui.seat_glass:
		var rect=ColorRect.new()
		rect.size=Vector2(1600,900)
		rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rect.z_index=-3
		rect.material=ShaderMaterial.new()
		rect.material.shader=preload("res://cockpit/laminate.gdshader")
		ui.seat_glass=rect
		ui.add_child(rect)
	ui.seat_glass.visible=true
	var mat:ShaderMaterial=ui.seat_glass.material
	var slope:float=[.38,.245,.47,.31][plane]
	var thick:float=[.034,.029,.043,.027][plane]
	var n:=sqrt(1.+slope*slope)
	var p:=view.position
	mat.set_shader_parameter("interior",stage.get_texture())
	mat.set_shader_parameter("headFrame",view.basis)
	mat.set_shader_parameter("cabin",Vector4(opacity,p.x,p.y,p.z))
	mat.set_shader_parameter("opticProfile",FORMS[plane])
	mat.set_shader_parameter("opticEdge",EDGES[plane])
	mat.set_shader_parameter("laminate",Vector4(slope,2.+.414*slope,thick*n,thick/n))
	weather.project(g,mat)
	mat.set_shader_parameter("cabinLight",lighting.illumination)
	if sheen:sheen.project(self,mat)
	else:mat.set_shader_parameter("sheenGain",0.)
	mat.set_shader_parameter("moonlight",float(g.host.night))
	mat.set_shader_parameter("pane",Vector4(local_sun.x,local_sun.y,local_sun.z,0. if g.host.night else lighting.direct))
