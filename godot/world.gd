extends Node3D
## Sky Duet's 45 km theatres. All coordinates, including the baked
## elevation grid, are in metres. The runway faces the local -Z axis.

const GROVES := preload("res://scenery/groves.gd")
const AIRFIELDS := preload("res://scenery/airfields.gd")
const FIELD := preload("res://scenery/cumulus.res")
const EROSION := preload("res://scenery/billows.res")
const FRONT := preload("res://scenery/eyewall.res")
const COAST := preload("res://scenery/coast.res")
const SUMMITS := preload("res://scenery/summits.res")
const GORGE := preload("res://scenery/gorge.res")
const MIST := preload("res://scenery/mist.res")
const ISLES := preload("res://scenery/isles.res")
const Polar=preload("res://scenery/ferry/strait.gd")
var polar:Polar
const Caldera=preload("res://scenery/caldera/basin.gd")
var caldera:Caldera
const Port=preload("res://scenery/harbor.gd")
# The opening city and the cloud layer are independent. Cache both
# coastlines if this sortie can start in the bay and leave it later.
var harbor:Port
var _port:Port
var _inland:Node3D
var _port_sea:ShaderMaterial
var _port_land:ShaderMaterial
var _old_sea:ShaderMaterial
var _old_land:ShaderMaterial
const MOON := preload("res://scenery/moon.res")
const SCENERY := preload("res://scenery/landmarks.gd")
const WATER := preload("res://scenery/water.res")
const SEA := preload("res://scenery/sea.gdshader")
const TERRAIN := preload("res://scenery/terrain.gdshader")
const SKYLIGHT := preload("res://scenery/sky.gdshader")
const VOLUME := preload("res://scenery/clouds.gdshader")
const AIR_PROBE := preload("res://cockpit/glass_weather.gd")
const COMPOSITE := preload("res://scenery/cloud_composite.gdshader")
const SUN := Vector3(.381, .247, -.892)
const GRID := 704
const CELL := 64.0

var bases: Array[Vector3] = [
	Vector3(-2250, 82, 740), Vector3(3200, 52, -1190),
	Vector3(-5160, 158, -3470), Vector3(740, 76, -6320), Vector3(6890, 132, -5890)
]
var runway := Vector3(0, 26, 6000)

var _altitude := PackedByteArray()
var water_level := 0.
var flight_start := Vector3.ZERO
var skim_start := Vector3.ZERO
var bell_start := Vector3(-3470,938,-5550) - preload("res://air/motion.gd").direction(-.96)*2170.
var lane=preload("res://air/lane.gd").new()
var _mission: int
var _area := 0
var _night := false
var _landmarks := SCENERY.new()
var _environment := Environment.new()
var _sun := DirectionalLight3D.new()
var _sea := ShaderMaterial.new()
var _land := ShaderMaterial.new()
var _sky := ShaderMaterial.new()
var _cloud := ShaderMaterial.new()
var _overlay := ShaderMaterial.new()
var _margin := TextureRect.new()
var _cast_light := ColorRect.new()
var _buffer: SubViewport
var scatter:=preload("res://scenery/battle_scatter.gd").new()
var cloud_history:=preload("res://scenery/cloud_history.gd").new()
const BAY_GLASS:=preload("res://scenery/bay_glass.gd")
var _bay_glass:BAY_GLASS
var _airfields: AIRFIELDS
var _wind := 0.0
var _dusk := 0.0
# Same four linear-light channels as the original flight director.
# Dawn, scarlet, cyclone, gold. Cues follow the native mission checkpoints.
const CUES := [
	Vector4(1.,0.,0.,0.), Vector4(.96,.04,0.,0.), Vector4(.68,.32,0.,0.),
	Vector4(.07,.93,0.,0.), Vector4(.07,.65,.28,0.), Vector4(.04,.42,.54,0.),
	Vector4(.04,0.,.96,0.), Vector4(0.,0.,0.,1.)
]
var _last_ambient := Vector4.ZERO
var _last_cover := -1.
var _weather := Vector4.ZERO
var _middle := Vector4.ZERO
var _phase := -1
var _center := Vector2.ZERO
var _lift := 0.0

# Keep the sortie lighting, weather clock, photo camera and cloud history.
# Only this map replaces the archipelago terrain, landmarks and skyline.
func setup_polar()->void:
	polar=Polar.new()
	setup(2,1,true)

func setup_caldera()->void:
	caldera=Caldera.new()
	setup(2,1,false)
	eclipse(0.)

# The director owns the phase. Seeking a checkpoint or a photo must select
# exactly the same solar position, lighting and shadow intensity in one call.
func eclipse(amount:float)->void:
	if not caldera:return
	var value:=clampf(amount,0.,1.)
	caldera.phase=value
	_sky.set_shader_parameter("eclipse",value)
	_land.set_shader_parameter("eclipse",value)
	_overlay.set_shader_parameter("eclipse",value)
	caldera.illuminate(self)

func setup(mission: int, airspace: int = 0, night: bool = false, start_phase:int=0) -> void:
	_mission = mission
	_area = clampi(airspace,0,7) if mission == 2 else (6 if mission == 1 else 0)
	_night = night
	_dusk = [0.,0.,1.,.31,.67,.15,.92,.0][_area]
	_lift = [0.,0.,0.,0.,-1660.,2120.,880.,2120.][_area]
	flight_start = [
		Vector3(0,4530,0), Vector3(-4000,2800,-1610), Vector3(0,5420,0),
		Vector3(0,4790,0), Vector3(0,4450,0), Vector3(0,1960,0),
		Vector3(0,1820,0), Vector3(410,1680,1690)][_area]
	skim_start = [
		flight_start, flight_start, Vector3(-1980,6,2380), Vector3(-3500,6,2200),
		Vector3(2580,6,250), Vector3(0,806,60), Vector3(1240,741,-4040),
		Vector3(1464,6,-2860)][_area]
	var chart: Image = COAST if mission == 0 else ISLES
	if caldera:
		_lift=4020.
		water_level=0.
		flight_start=Vector3(0,2400,9000)
		skim_start=Vector3(0,740,9000)
	elif polar:
		_lift=6500.
		water_level=0.
		flight_start=Vector3(0,1480,8800)
		skim_start=Vector3(0,6,8800)
	elif mission == 1:
		chart = SUMMITS
		_lift=0.
		water_level = 875.
		runway.y = 970.
		bases = [Vector3(-500,1450,1050),Vector3(4050,1450,-540),
			Vector3(-3610,1450,-3100),Vector3(530,1450,-6990)]
	elif _area == 6:
		chart = GORGE
		water_level = 735.
	elif _area == 5:
		chart = MIST
		water_level = 800.
	elif mission==2 and _area in [0,1,7]:
		chart=Port.CHART
		_port=Port.new()
		harbor=_port
		add_child(_port)
	elif mission==0 and start_phase<3:
		_port=Port.new()
		_inland=Node3D.new()
		add_child(_port)
		add_child(_inland)
	_altitude = chart.get_data()
	var heights := ImageTexture.create_from_image(chart)
	var swell: Image = WATER.duplicate()
	swell.generate_mipmaps()
	var ocean := ImageTexture.create_from_image(swell)
	var volume := _volume(FIELD)
	_lighting()
	if caldera:caldera.setup(self)
	elif polar:polar.setup(self,ocean)
	else:_terrain(heights, ocean, volume)
	if mission < 2:
		_airfields = AIRFIELDS.new()
		(_inland if _inland else self).add_child(_airfields)
		_airfields.setup(runway, bases if mission == 0 else [], ocean)
	add_child(_landmarks)
	if not polar and not caldera:_landmarks.setup(7 if _port else _area, mission == 1, night, ocean)
	if _area==7 and DisplayServer.get_name()!="headless":
		_bay_glass=BAY_GLASS.new()
		add_child(_bay_glass)
		_bay_glass.setup(_landmarks,_sea)
	if mission==2 and _area==6:
		spurs=preload("res://scenery/pass_stone.gd").new()
		add_child(spurs)
		spurs.setup(self)
	if mission < 2 or _area == 6:
		var trees := GROVES.new()
		(_inland if _inland else self).add_child(trees)
		trees.setup(height_at, bases, int(_area == 6), water_level,night)
	_clouds(volume,heights)
	if _area==5 and DisplayServer.get_name()!="headless":
		var lake=preload("res://scenery/lake_basin.gd").new()
		add_child(lake)
		lake.setup(self)
	var deck: Vector2 = [Vector2.ZERO,Vector2.ZERO,Vector2(-6400,10600),
		Vector2.ZERO,Vector2(9600,-10400),Vector2(-6500,6800),Vector2(-6400,10600),Vector2(-4000,400)][_area]
	# The reference sortie starts at z=0. The native harbour extends
	# behind the player, so world coordinates include 4510 m of runway.
	if mission==1: deck.y-=4510.
	var ground:=[_sea,_land]
	if _inland:ground.append_array([_port_sea,_port_land])
	for surface in ground+[_cloud]:
		surface.set_shader_parameter("deck",deck)
		surface.set_shader_parameter("lift",_lift)
	_cloud.set_shader_parameter("sortie",float(mission == 0))
	# Area 6 is also a free-flight course with a different cloud layer.
	for surface in [_sky, _overlay, _cloud]:
		surface.set_shader_parameter("ridge",mission == 1 and not night)
	_sky.set_shader_parameter("deck",deck)
	for surface in ground+[_sky,_cloud,_overlay]:
		surface.set_shader_parameter("night",float(night))
		surface.set_shader_parameter("area",_area)
	_sea.set_shader_parameter("water_level",water_level)
	_sea.set_shader_parameter("grain",preload("res://scenery/fall_grain.res"))
	_sea.set_shader_parameter("valley",Vector2(0.,1050. if mission==1 else -2740.))
	_land.set_shader_parameter("water_level",water_level)
	_sky.set_shader_parameter("moon_map",ImageTexture.create_from_image(MOON))
	lane.setup(_cloud,_mission,_area)
	# Keep the stars unobstructed along the route. Cross-track cloudbanks
	# sit above the glaciers and use the same volume for canopy and flight.
	if polar:lane._request(Vector4(0.,0.,1.,0.),28400.,.42,2,true)
	tick(0., runway, start_phase)
	RenderingServer.frame_pre_draw.connect(_project_clouds)

func _elevation(i: int) -> float:
	return (_altitude[i] * 256 + _altitude[i+1] - 16384) * .125

var deck:Node3D
var spurs

func deck_height(x:float,z:float)->float:
	if not deck: return -INF
	var offset:=Vector3(x,deck.position.y,z)-deck.position
	if offset.length_squared()>365.*365.: return -INF
	var local:=deck.basis.inverse()*offset
	var u:=local.x
	var v:=local.z
	var y:=deck.position.y
	if absf(u)<40. and absf(v)<168.:
		if u>21 and u<39 and v>-21 and v<31: return y+(66 if absf(u-30)<4 and absf(v-4)<8 else 52)
		return y+26
	var a:=absf(u+(219 if u<0 else -236))
	var d:=v+(-98 if u<0 else 117)
	if a<16 and absf(d)<77.5:
		if a<7 and absf(d-5)<7: return y+44
		return y+(30 if a<10 and d>-29 and d<35 else 12)
	return -INF

func height_at(x: float, z: float) -> float:
	var h:=maxf(deck_height(x,z),terrain_height(x,z))
	if spurs:h=maxf(h,spurs.height_at(x,z))
	return h

func terrain_height(x:float,z:float)->float:
	if caldera:return caldera.height_at(x,z)
	if polar:return polar.height_at(x,z)
	if harbor:return harbor.height_at(x,z)
	var xx := x / CELL + GRID * .5
	var zz := z / CELL + GRID * .5
	if xx < 0. or zz < 0. or xx >= GRID or zz >= GRID or _altitude.is_empty():
		return water_level
	var ix := int(xx)
	var iz := int(zz)
	var i := 4 * (ix + iz * (GRID + 1))
	xx -= ix
	zz -= iz
	# Match PlaneMesh's diagonal so a low pass uses the rendered surface.
	var a := _elevation(i + 4)
	var b := _elevation(i + 4 * (GRID + 1))
	if xx + zz < 1.:
		return maxf(water_level, _elevation(i) * (1. - xx - zz) + a * xx + b * zz)
	return maxf(water_level, _elevation(i + 4 * (GRID + 2)) * (xx + zz - 1.) + a * (1. - zz) + b * (1. - xx))

func _volume(source: Image) -> ImageTexture3D:
	var slices: Array[Image] = []
	var w := source.get_width()
	for top in range(0, source.get_height(), w):
		slices.append(source.get_region(Rect2i(0, top, w, w)))
	var result := ImageTexture3D.new()
	var err := result.create(source.get_format(), w, w, slices.size(), false, slices)
	if err != OK:
		push_error("Cloud volume creation failed: " + error_string(err))
	return result

func _lighting() -> void:
	_sky.shader = Caldera.SKY if caldera else (Polar.SKY if polar else SKYLIGHT)
	_sky.set_shader_parameter("sun", (Caldera.SUN if caldera else SUN).normalized())
	_sky.set_shader_parameter("sector_height",_lift)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.ambient_light_energy = .87
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.tonemap_exposure = 1.02
	_environment.tonemap_white = 6.
	# Four radii from the flight renderer. In linear space the brightest
	# pixels feed the halo, leaving labels and cockpit text untouched.
	_environment.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	_environment.glow_normalized=false
	_environment.glow_hdr_threshold=1.12
	_environment.glow_hdr_scale=1.
	_environment.glow_hdr_luminance_cap=1.9
	_environment.glow_bloom=0.
	_environment.glow_intensity=.022
	for i in 7:_environment.set_glow_level(i,[.22,.24,.30,.50,0.,0.,0.][i])
	_environment.fog_enabled = true
	_environment.fog_density = .000060
	_environment.fog_sky_affect = .0
	_environment.fog_sun_scatter = .044
	_environment.fog_aerial_perspective = .03
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_sun.light_energy = 1.72
	_sun.shadow_enabled = false
	add_child(_sun)
	_sun.look_at(-Caldera.SUN if caldera else -SUN, Vector3.UP)

func _surface(shape: Mesh, material: Material, parent:Node3D=null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(instance)
	return instance

func _terrain(chart: Texture2D, ocean: Texture2D, volume: Texture3D) -> void:
	# Godot replaces environment fog across the whole shader when FOG is
	# written, even on branches that never execute. Opt in per trial.
	var custom_air:=(_area==4 and not _night) or _area==5
	_sea.shader = preload("res://scenery/trial_sea.gdshader") if custom_air else SEA
	_land.shader = preload("res://scenery/trial_terrain.gdshader") if custom_air else TERRAIN
	if harbor:
		_land.shader=preload("res://scenery/harbor_coast.gdshader")
		_sea.shader=preload("res://scenery/harbor_water.gdshader")
	if _area==6:_land.shader=preload("res://scenery/valley_ground.gdshader")
	if _area==6:
		_land.set_shader_parameter("rock",preload("res://scenery/fall_grain.res"))
		_land.set_shader_parameter("basalt",preload("res://scenery/ridge_stone.res"))
		_land.set_shader_parameter("canopy",preload("res://scenery/woodland.res"))
	for surface in [_sea, _land]:
		surface.set_shader_parameter("chart", chart)
		surface.set_shader_parameter("ocean", ocean)
		surface.set_shader_parameter("volume", volume)
		surface.set_shader_parameter("sun", SUN.normalized())
	_land.set_shader_parameter("alpine", float(_area == 6))
	var water := PlaneMesh.new()
	water.size = Vector2(140000, 140000)
	_surface(water, _sea, _inland).position.y = water_level
	if _inland:
		_old_sea=_sea
		_old_land=_land
		_port_sea=ShaderMaterial.new()
		_port_sea.shader=preload("res://scenery/harbor_water.gdshader")
		_port_land=ShaderMaterial.new()
		_port_land.shader=preload("res://scenery/harbor_coast.gdshader")
		for surface in [_port_sea,_port_land]:
			surface.set_shader_parameter("ocean",ocean)
			surface.set_shader_parameter("volume",volume)
			surface.set_shader_parameter("sun",SUN.normalized())
		_surface(water,_port_sea,_port)
	if harbor:return
	# Each sector is independently frustum culled. No mesh generation during flight.
	const TILES := 8
	const WIDTH := GRID / TILES
	const SPAN := WIDTH * CELL
	var grid := PlaneMesh.new()
	grid.size = Vector2(SPAN, SPAN)
	grid.subdivide_width = WIDTH - 1
	grid.subdivide_depth = WIDTH - 1
	for j in TILES:
		for i in TILES:
			var sector := _surface(grid, _land, _inland)
			sector.position = Vector3(i - 3.5, 0, j - 3.5) * SPAN
			sector.custom_aabb = AABB(Vector3(-SPAN*.5,-500,-SPAN*.5), Vector3(SPAN,6900,SPAN))

func _clouds(volume: Texture3D, heights: Texture2D) -> void:
	_cloud.shader = Caldera.CLOUDS if caldera else VOLUME
	# The eye can open between the campaign update and the first climate
	# tick. CPU samples must see the same default rotation as the shader.
	_cloud.set_shader_parameter("spin",0.)
	_cloud.set_shader_parameter("eye_active",false)
	_cloud.set_shader_parameter("volume", volume)
	_cloud.set_shader_parameter("front",_volume(FRONT) if _mission == 0 or _area == 3 else volume)
	var detail:=_volume(EROSION)
	if _port:
		var shore:=ImageTexture.create_from_image(Port.CHART) if _inland else heights
		_port.setup(self,shore,detail,_port_land if _inland else _land,_port_sea if _inland else _sea)
		if _inland:
			_port.hide()
			_landmarks.hide()
			_landmarks.set_collidable(false)
	_cloud.set_shader_parameter("detail", detail)
	_sky.set_shader_parameter("detail",detail)
	if polar:_sea.set_shader_parameter("detail",detail)
	_cloud.set_shader_parameter("sun", (Caldera.SUN if caldera else SUN).normalized())
	_buffer = cloud_history.configure(self,_cloud)
	add_child(scatter)
	scatter.setup(_cloud)
	_overlay.shader = Caldera.AIR if caldera else COMPOSITE
	_overlay.render_priority = -120
	_overlay.set_shader_parameter("layer", _buffer.get_texture())
	_overlay.set_shader_parameter("lake_noise",detail)
	_overlay.set_shader_parameter("sun", (Caldera.SUN if caldera else SUN).normalized())
	var panel := QuadMesh.new()
	panel.size = Vector2(2, 2)
	var screen := _surface(panel, _overlay)
	screen.ignore_occlusion_culling = true
	screen.custom_aabb = AABB(Vector3.ONE * -65000, Vector3.ONE * 130000)
	# The flight HUD uses a six-stop contrast wash. Compose it in display
	# space under the separate instrument layer, after ACES and the lens.
	# A brief wash of warm light sits between the 3D pass and the
	# interface. The pilot portrait and flight instruments stay readable.
	_cast_light.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_cast_light.visible=false
	add_child(_cast_light)
	_cast_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.,.17,.30,.68,.88,1.])
	var colors := PackedColorArray()
	for opacity in [.41,.03,.0,.0,.11,.59]:
		colors.append(Color(Color("020f25"),opacity))
	ramp.colors = colors
	var wash := GradientTexture2D.new()
	wash.width = 1
	wash.height = 512
	wash.fill_to = Vector2.DOWN
	wash.gradient = ramp
	_margin.texture = wash
	_margin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.visible = false
	add_child(_margin)
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _camera_light(camera: Camera3D, view: Transform3D, projection: Projection) -> void:
	var game := get_parent()
	var seat := false
	var show_margin := false
	var flyby:bool = "pass_cam" in game and game.pass_cam.active
	_overlay.set_shader_parameter("pan_blur",game.pass_cam.pan_blur() if flyby else Vector2.ZERO)
	if "host" in game and game.host and "hide_hud" in game and game.cam == camera:
		seat = not flyby and "seat" in game and game.seat.active
		# Keep the flight contrast wash behind the expanded ridge chart.
		var map_hides_margin:bool = game.map_open and (_mission != 1 or _night)
		show_margin = game.host.page=="play" and not (flyby or seat or game.cut or map_hides_margin or game.hide_hud)
	_margin.visible = show_margin
	var glare:float=game.chant_glare if "chant_glare" in game and not game.cut and not flyby and game.human and game.host.page=="play" and game.host.hud_shake else 0.
	_cast_light.visible=glare>0.
	if glare>0.:_cast_light.color=Color(1.,.98,.92,glare)
	# Project the directional source, not a fixed point on the horizon.
	# Z contains how much of the iris is exposed as the sun leaves frame.
	var aperture := Vector3.ZERO
	var source := view.basis.inverse()*SUN.normalized()
	if not _night and source.z<-.001:
		var x := source.x*projection.x.x/-source.z
		var y := source.y*projection.y.y/-source.z
		aperture = Vector3(x*.5+.5,.5-y*.5,clampf((1.-maxf(absf(x),absf(y)))*7.,.0,1.))
		# The pane uses the same weather and occlusion samples as chase view.
		# The shell is composited afterwards so instruments never bloom.
		if seat:aperture.z*=1.32
	_overlay.set_shader_parameter("aperture",aperture)
	_overlay.set_shader_parameter("falloff",.12 if seat else .58)
	_overlay.set_shader_parameter("horizon",Vector2(water_level,camera.far))

func _near_cloud(camera:Camera3D,eye:Vector3):
	var game:=get_parent()
	var subject:=eye
	var focus:=0.
	if "pass_cam" in game and "hero" in game and game.host:
		var album=game.host.album
		if album and album.mode=="photo" and album.camera==camera and album.subjects:
			var unit=album.subjects[album.focus][0]
			if is_instance_valid(unit):
				subject=unit.global_position
		elif game.cam==camera:
			subject=game.pos
			if game.host.page=="pause":
				focus=eye.distance_to(subject)
			elif game.cut and game.cut in ["takeoff","kill","final"] and eye.distance_squared_to(subject)<40000.:
				focus=-1.
	var field:=AIR_PROBE.field_at(self,subject)
	var deck:Vector2=-_center if lane.eye else _cloud.get_shader_parameter("deck")
	var clock:float=lane.time if lane.eye else _wind
	var offset:=Vector4(deck.x,-_cloud.get_shader_parameter("lift"),deck.y,clock)
	_overlay.set_shader_parameter("near_air",Vector3(field.g,field.b,field.r))
	_overlay.set_shader_parameter("near_origin",offset)
	_overlay.set_shader_parameter("near_turn",Vector2.from_angle(clock*.0096))
	_overlay.set_shader_parameter("near_focus",focus)
	_overlay.set_shader_parameter("near_field",_cloud.get_shader_parameter("front" if lane.eye else "volume"))
	_overlay.set_shader_parameter("lane_axis",lane.axis)
	_overlay.set_shader_parameter("lane_params",lane.params)

# Camera changes after the simulation step also apply to the cloud pass.
func _project_clouds() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		_margin.visible = false
		_cast_light.visible = false
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		_margin.visible = false
		_cast_light.visible = false
		return
	var viewport := get_viewport()
	var quality := viewport.scaling_3d_scale
	var glow:=quality>.74 and RenderingServer.get_current_rendering_method()!="gl_compatibility"
	if _environment.glow_enabled!=glow:_environment.glow_enabled=glow
	var rect := viewport.get_visible_rect().size
	var width := 800 if quality > .93 else (640 if quality > .74 else 464)
	width = mini(width, int(rect.x))
	var size := Vector2i(width, maxi(1, roundi(width * rect.y / maxf(1., rect.x))))
	var view := camera.get_camera_transform()
	var projection := camera.get_camera_projection()
	_camera_light(camera,view,projection)
	_near_cloud(camera,view.origin)
	if harbor:harbor.project(view.origin)
	if _night or caldera:_sky.set_shader_parameter("pixel_angle",2./maxf(1.,rect.y*quality*projection.y.y))
	if _bay_glass:_bay_glass.project(camera,view,rect,quality)
	_cloud.set_shader_parameter("eye", view.origin)
	_cloud.set_shader_parameter("ray_forward", -view.basis.z)
	_cloud.set_shader_parameter("ray_right", view.basis.x / projection.x.x)
	_cloud.set_shader_parameter("ray_up", view.basis.y / projection.y.y)
	cloud_history.draw(self,size,camera,view,projection)
	scatter.project(get_parent(),self,camera)

func _climate(dt:float, player:Vector3, phase:int) -> void:
	var goal:Vector4 = CUES[clampi(phase,0,7)] if _mission == 0 else CUES[0]
	match _area:
		2: goal = CUES[3]
		3: goal = Vector4(0.,0.,1.,0.)
		4: goal = CUES[7]
		5: goal = Vector4(.77,0.,0.,.23)
		6: goal = Vector4(.10,.57,0.,.33)
		7: goal = Vector4(.68,.06,0.,.26)
	if caldera:goal=Vector4(.04,.21,.0,.75).lerp(Vector4(.0,.78,.14,.08),caldera.phase)
	if _mission==0: goal=lane.weather(goal)
	# Analytic two-pole response. Seeking straight into a checkpoint skips
	# the incoming front. Pausing and changes in frame rate preserve the cue.
	if _phase < 0 or _wind < .25 or absi(phase-_phase)>1:
		_weather = goal
		_middle = goal
	else:
		var time := dt*(2.42 if _mission==0 else .72)
		var a := exp(-time)
		_weather = _weather*a + _middle*(time*a) + goal*(1.-a-time*a)
		_middle = _middle.lerp(goal,1.-a)
	if _mission == 0 or _area==3:
		var pos := Vector2(player.x,player.z)
		if lane.eye:
			_center=Vector2(lane.origin.x,lane.origin.z)
			_cloud.set_shader_parameter("spin",lane.time*.0096)
		elif phase<6: _center=pos
	_phase = phase
	_dusk = _weather.y + _weather.w*.72 + _weather.z*.31
	_cloud.set_shader_parameter("center", _center)
	for surface in [_sea, _land, _cloud, _overlay]:
		surface.set_shader_parameter("weather",_weather)
	if _last_ambient.distance_to(_weather) > .007 or ((_mission==0 or _area==3) and absf(lane.cover-_last_cover)>.007):
		_last_ambient = _weather
		if _mission==0 or _area==3:
			_last_cover = lane.cover
			_sky.set_shader_parameter("storm_cover",_last_cover)
			_sky.set_shader_parameter("squall",lane.eye)
			if lane.eye: _sky.set_shader_parameter("origin",lane.origin)
		_sky.set_shader_parameter("weather",_weather)
		_sky.set_shader_parameter("dusk",_dusk)

func open_port(active:bool):
	if not _inland or active==(harbor!=null):return
	harbor=_port if active else null
	_sea=_port_sea if active else _old_sea
	_land=_port_land if active else _old_land
	_inland.visible=not active
	_port.visible=active
	_landmarks.visible=active
	_landmarks.set_collidable(active)

func tick(dt: float, player: Vector3, phase: int) -> void:
	var clock:=_wind+dt
	if _inland:
		var g=get_parent()
		var use_bay:=phase<3
		if g and "duo" in g:
			clock=g.duo.simulation_time
			if g.cut=="takeoff":
				use_bay=g.cut_duration-g.cut_left>=(2.35 if g.host.cockpit else 5.48)
				clock=-g.cut_left
		open_port(use_bay)
	lane.advance(dt)
	_wind += dt
	if _mission==0 or _area==3: lane.storm(dt,player,self,get_parent())
	_climate(dt,player,phase)
	var surge := 0.
	var front:float = lane.cover if _mission==0 else smoothstep(.19,.91,_weather.z)
	_overlay.set_shader_parameter("storm_cover",front)
	if _mission==0 or _area==3:
		surge=lane.flash
		_cloud.set_shader_parameter("arc",Vector4(lane.strike.x,lane.strike.y,lane.strike.z,surge))
		_overlay.set_shader_parameter("arc",lane.strike)
		_overlay.set_shader_parameter("eye_active",lane.eye)
		_showers()
	_illuminate(front,surge)
	if _airfields:
		_airfields.walls.set_shader_parameter("dusk", _dusk)
	if not polar and not caldera and (not _inland or harbor):_landmarks.tick(clock,_dusk)
	_sky.set_shader_parameter("moment",_wind)
	if harbor:
		harbor.tick(clock)
		_landmarks.walls.set_shader_parameter("quay_time",clock)
	_overlay.set_shader_parameter("flash",surge)
	_overlay.set_shader_parameter("seconds",_wind)
	_sea.set_shader_parameter("flash",surge)
	_land.set_shader_parameter("flash",surge)
	_overlay.set_shader_parameter("dusk", _dusk)
	_cloud.set_shader_parameter("wind", lane.time if lane.eye else _wind)
	for surface in [_sea, _land]:
		surface.set_shader_parameter("wind", _wind)
		surface.set_shader_parameter("dusk", _dusk)

var _last_bolt:=-1000
var _last_sea:=false
var _bolt:MultiMeshInstance3D
var _shower:MultiMeshInstance3D
var _wet:=ShaderMaterial.new()
var _ion:=ShaderMaterial.new()

func _batch(shader:Shader,ink:ShaderMaterial,n:int,order:int)->MultiMeshInstance3D:
	var shape:=QuadMesh.new()
	shape.size=Vector2(2.,2.)
	var data:=MultiMesh.new()
	data.mesh=shape
	data.transform_format=MultiMesh.TRANSFORM_3D
	data.use_custom_data=true
	data.instance_count=n
	ink.shader=shader
	ink.render_priority=order
	var mesh:=MultiMeshInstance3D.new()
	mesh.multimesh=data
	mesh.material_override=ink
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.custom_aabb=AABB(Vector3.ONE*-65000.,Vector3.ONE*130000.)
	add_child(mesh)
	return mesh

func _showers():
	# The drops have no CPU simulation. A frozen frame can be inspected
	# in photo mode, with each drop staying in its old world position.
	var rain:bool=lane.rainfall>.001
	if rain:
		if not _shower:
			_shower=_batch(preload("res://scenery/rain.gdshader"),_wet,9800,21)
			_shower.multimesh.buffer=lane.drops(9800)
		var game:=get_parent()
		var speed:Vector3=game.velocity if game and "velocity" in game else Vector3.ZERO
		if game and game.get("cut"):speed*=.15
		var scale:=get_viewport().scaling_3d_scale
		_shower.multimesh.visible_instance_count=9800 if scale>.93 else 7400 if scale>.74 else 4900
		_wet.set_shader_parameter("elapsed",lane.time)
		_wet.set_shader_parameter("velocity",speed)
		_wet.set_shader_parameter("intensity",sqrt(lane.rainfall))
		_wet.set_shader_parameter("flash",lane.flash)
	if _shower:_shower.visible=rain
	var discharge:bool=lane.eye and lane.flash>.001 and lane.age<.57
	if discharge:
		if not _bolt:
			_bolt=_batch(preload("res://scenery/fulgur.gdshader"),_ion,lane.SEGMENTS,-116)
			_ion.set_shader_parameter("clouds",_buffer.get_texture())
		if _last_bolt!=lane.bolt or _last_sea!=lane.offshore:
			_last_bolt=lane.bolt
			_last_sea=lane.offshore
			_bolt.multimesh.buffer=lane.discharge()
		_bolt.position=lane.strike
		_ion.set_shader_parameter("progress",Vector2(lane.flash*(1.-smoothstep(.25,.57,lane.age)),smoothstep(0.,.099,lane.age)))
	if _bolt:_bolt.visible=discharge

func _illuminate(front:float,surge:float) -> void:
	if caldera:
		caldera.illuminate(self)
		return
	_sun.light_color = Color("accdff") if _night else Color("fff2de").lerp(Color("ffbc8b"),_dusk).lerp(Color("93c4ff"),front)
	_sun.light_energy = (.28 if _night else 1.72-.81*front)+surge*.45
	_environment.ambient_light_energy = .67 if _night else .87
	if _mission == 1 and _night:
		_environment.ambient_light_color=Color.BLACK
		_environment.ambient_light_sky_contribution=1.
	if _mission == 1 and not _night:
		# Directional and hemisphere colours are authored in linear light.
		var veil := _weather.y
		var gold := _weather.w
		_sun.light_color = Color(1.,.78-.31*veil-.13*gold,.57-.18*veil-.28*gold).linear_to_srgb()
		_environment.ambient_light_color = Color(.77+.1*veil+.15*gold,.87-.16*veil-.08*gold,1.-.21*gold).linear_to_srgb()
		_environment.ambient_light_sky_contribution = .89
	var fog := Color("6098ce").lerp(Color("d89191"),_dusk).lerp(Color("416081"),front)
	if _area == 6:
		fog = Color("947897")
	if harbor:
		fog = Color("8196b2")
	_environment.fog_density = .000049 if _area==6 else .000029 if harbor else .000057+front*.000012
	_environment.fog_light_color = Color("183267") if _night else fog
	var haze := _environment.fog_light_color.srgb_to_linear()
	_overlay.set_shader_parameter("far_tint",Vector3(haze.r,haze.g,haze.b))
	_environment.fog_sun_scatter = .003 if _night else .036-.024*front
	if _area == 6:
		_environment.fog_sun_scatter = .006

# Photo mode freezes the weather clock. Only relight the current field,
# including the local city and satellite views. Never tick the simulation.
func photo_light(night:bool, camera:Camera3D) -> void:
	if _night==night:return
	_night=night
	cloud_history.reset()
	for surface in [_cloud,_overlay,_sky,_sea,_land,_port_land,_port_sea,_old_land,_old_sea,
			_landmarks.walls,_landmarks._lights,_landmarks._petals]:
		if surface:surface.set_shader_parameter("night",float(night))
	for surface in [_sky,_cloud,_overlay]:
		surface.set_shader_parameter("ridge",_mission==1 and not night)
	if _port:_port._cliffs.set_shader_parameter("moonlight",float(night))
	var front:float=lane.cover if _mission==0 else smoothstep(.19,.91,_weather.z)
	_illuminate(front,lane.flash)
	# The camera owns a private environment for exposure, grading and DoF.
	if camera and camera.environment:
		for prop in ["ambient_light_energy","ambient_light_color","ambient_light_sky_contribution","fog_light_color","fog_sun_scatter"]:
			camera.environment.set(prop,_environment.get(prop))
