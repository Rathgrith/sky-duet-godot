extends Node
## The display aircraft owns its materials. A mirrored hangar display and
## an album camera can therefore sample different skies at the same time.
const FLIGHT=preload("res://scenery/sky.gdshader")
const GALLERY=preload("res://hangar/horizon.gdshader")
const WINDOW=preload("res://hangar/glass.gdshader")
const SOLID=preload("res://hangar/glass_solid.gdshader")
const GLASS=[Color("1b2b3e"),Color("202d3b"),Color("153540"),Color("102434")]
var materials:Array[ShaderMaterial]=[]
var source:ShaderMaterial
var last:=Vector4(-1.,0.,0.,0.)
var last_sky:=Vector4.INF
var last_sun:=Vector3.INF
var field:Texture3D
var origin:=Vector4.INF

func refresh():
	materials.clear()
	source=null
	field=null
	last_sky=Vector4.INF
	last_sun=Vector3.INF
	origin=Vector4.INF
	last=Vector4(-1.,0.,0.,0.)

func canopy(index:int)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=SOLID if index==3 else WINDOW
	mat.set_shader_parameter("laminate",GLASS[index])
	materials.append(mat)
	return mat

func _set_all(key:StringName,value):
	for mat in materials: mat.set_shader_parameter(key,value)

func _process(_dt):
	var plane=get_parent() as Node3D
	if not plane.is_visible_in_tree() or materials.is_empty(): return
	var camera=get_viewport().get_camera_3d()
	if not camera: return
	var env:Environment=camera.environment
	if not env: env=plane.get_world_3d().environment
	if not env: return
	var sky:ShaderMaterial=env.sky.sky_material as ShaderMaterial if env.sky else null
	var flight=sky and sky.shader==FLIGHT
	var gallery=sky and sky.shader==GALLERY
	var lighting=Vector4.ZERO
	if flight:
		var weather=sky.get_shader_parameter("weather")
		if weather==null: return
		if weather!=last_sky:
			last_sky=weather
			for mat in materials:
				if mat.shader!=SOLID and mat.shader!=WINDOW:
					mat.set_shader_parameter("coat_sky",weather)
		var front=sky.get_shader_parameter("storm_cover")
		if front==null or front<0.: front=smoothstep(.19,.91,weather.z)
		lighting=Vector4(clampf(weather.y+.78*weather.w,0.,1.),sky.get_shader_parameter("night"),front,1.)
	elif gallery:
		lighting=Vector4(sky.get_shader_parameter("dusk"),sky.get_shader_parameter("night"),0.,0.)
	else:
		lighting.y=1.-smoothstep(.40,.64,env.ambient_light_energy)
	if source!=sky:
		source=sky
		_set_all("high_cloud",sky.get_shader_parameter("wisps") if flight else null)
	if flight:
		var direction=sky.get_shader_parameter("sun")
		if direction!=null and direction!=last_sun:
			last_sun=direction
			_set_all("sky_sun",last_sun)
	if last.distance_squared_to(lighting)>.000001:
		last=lighting
		_set_all("air_light",lighting)
	# Reuse the existing 3D density and illumination textures. No capture
	# camera, rendering loop, readback or reflection of the aircraft itself.
	if not flight: return
	var scene=plane.get_parent()
	if not scene or not "sky" in scene or not scene.sky or not "_cloud" in scene.sky: return
	var cloud:ShaderMaterial=scene.sky._cloud
	var wall:bool=cloud.get_shader_parameter("eye_active")==true
	var density:Texture3D=cloud.get_shader_parameter("front" if wall else "volume")
	if not density:return
	if field!=density:
		field=density
		_set_all("sky_field",density)
	var p:Vector3=plane.global_position
	var wind=cloud.get_shader_parameter("wind")
	if wind==null: return
	var deck:Vector2=-cloud.get_shader_parameter("center") if wall else cloud.get_shader_parameter("deck")+Vector2(9.,2.)*wind
	var angle=cloud.get_shader_parameter("spin") if wall else 0.
	if angle==null: angle=0.
	var next=Vector4(p.x+deck.x,p.y-cloud.get_shader_parameter("lift"),p.z+deck.y,angle)
	if origin==next: return
	origin=next
	_set_all("air_origin",origin)
