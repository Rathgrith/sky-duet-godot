extends MeshInstance3D
## Compose short-lived world light after the sky, outside cloud history.
## A flash can disappear in a single frame without leaving a trail in the sky.
var paint:=ShaderMaterial.new()
var count:=0
var cinema:=false
const FIELDS=[&"deck",&"wind",&"lift",&"weather",&"storm_cover",&"eye_active",&"spin",&"center",&"lane_axis",&"lane_params",&"sortie",&"area",&"ridge"]

func setup(cloud:ShaderMaterial):
	hide()
	var panel:=QuadMesh.new()
	panel.size=Vector2(2,2)
	mesh=panel
	paint.shader=preload("res://scenery/battle_scatter.gdshader")
	paint.render_priority=-119
	for key in [&"volume",&"front",&"detail"]:
		paint.set_shader_parameter(key,cloud.get_shader_parameter(key))
	material_override=paint
	ignore_occlusion_culling=true
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(-Vector3.ONE*65000.,Vector3.ONE*130000.)

func project(g,w,camera:Camera3D):
	count=0
	if not "battle_lights" in g or not g.host:
		hide()
		return
	var sources=g.battle_lights
	var replay:bool=g.host.album.mode in ["trace","prints"]
	if g.cut or replay:
		# The contact clock is frozen in the flyby. Never replay an old
		# impact on return to the cockpit or over a different recorded pose.
		if not cinema and not replay:sources.reset()
		cinema=not replay
		if g.cut=="kill" and not replay and g.host.quality>0:
			count=_cinematic(g,sources)
	else:
		cinema=false
		count=sources.sample(g,camera)
	visible=count>0
	if visible:
		paint.set_shader_parameter("source_count",count)
		paint.set_shader_parameter("spheres",sources.spheres)
		paint.set_shader_parameter("radiance",sources.radiance)
		paint.set_shader_parameter("layer",w._buffer.get_texture())
		paint.set_shader_parameter("moonlight",float(w._night))
		for key in FIELDS:
			paint.set_shader_parameter(key,w._cloud.get_shader_parameter(key))

func _cinematic(g,sources)->int:
	var point:Vector3=g.subject
	var reach:=160.
	var power:=0.
	if g.mission==1:
		# Match the pulse in ground/fall/glass.gd.
		if g.ridge_fall and g.ridge_fall.summit:point=g.ridge_fall.summit.center
		var u:float=1.-g.cut_left/g.cut_duration
		power=smoothstep(0.,.22,u)*(1.-smoothstep(.26,.48,u))
		reach=342.
	else:
		var lights:Array=g.fx._lamps
		if g.ace_fall.active and g.ace_fall.flames:lights=g.ace_fall.flames.flashes
		elif g.bastion.lost and g.bastion.hull:lights=g.bastion.hull.embers.flashes
		for lamp:OmniLight3D in lights:
			if not is_instance_valid(lamp) or not lamp.is_visible_in_tree():continue
			var glow:=lamp.light_energy/6.4
			if glow>power:
				power=glow
				point=lamp.global_position
				reach=clampf(lamp.omni_range*3.21/3.4,160.,742.)
	if power<.006:return 0
	sources.spheres[0]=Vector4(point.x,point.y,point.z,1./(reach*reach))
	sources.radiance[0]=Vector3(1.,.29,.065)*minf(2.44,power*2.67)*(1. if g.host.hud_shake else .22)
	return 1
