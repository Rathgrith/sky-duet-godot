extends RefCounted
## The player already has a pair of physical combustion volumes. Each
## shares its pulse and colour with the halo, hot-air field and paint.
const PAINT=preload("res://hangar/livery.gdshader")
const STREAM=preload("res://air/plumes_stream.gdshader")
const GLOW=preload("res://air/plumes_halo.gdshader")
const CRUISE=[190.,177.,204.,181.]
var idle:=0.
var power:=0.
var reach:=Vector2.ZERO
var feed:=PackedVector4Array()
var halo:Array[ShaderMaterial]=[]
var steps:=14

func setup(u):
	feed.resize(6)
	for i in 2:
		var light:=ShaderMaterial.new()
		light.shader=GLOW
		light.render_priority=1
		halo.append(light)
		u.flare[i].material_override=light
		var unit:Node3D=u.flames[i]
		u.flare[i].position.z+=.13*unit.scale.z-.24
		unit.get_child(1).material_override.shader=STREAM

func sync(u,clock:float,speed:float,level:float):
	idle=smoothstep(.50,.99,speed/CRUISE[u.index])
	power=clampf(level,0.,1.)
	var blend:=smoothstep(.02,.88,power)
	var hue:=Vector3(1.-blend*.83,.16+blend*.30,.022+blend*1.30)
	for i in 2:
		var mount:Node3D=u.flames[i]
		var face:MeshInstance3D=mount.get_child(0)
		var fire:MeshInstance3D=mount.get_child(1)
		var t:=clock+i*.473
		var pulse:=1.+.032*sin(t*29.)+.017*cos(t*41.)
		reach[i]=(.54+1.65*idle+6.24*power)*pulse
		for part in [face,fire]:
			var mat:ShaderMaterial=part.material_override
			mat.set_shader_parameter("t",t)
			mat.set_shader_parameter("power",power)
			mat.set_shader_parameter("idle",idle)
		fire.material_override.set_shader_parameter("reach",reach[i])
		fire.material_override.set_shader_parameter("steps",steps)
		var flux:=hue*((.026+.056*idle+.097*power)*pulse)
		halo[i].set_shader_parameter("radiance",flux)
		u.flare[i].scale=Vector3.ONE*mount.scale.z*(2.37+.57*idle+1.02*power)
		if not mount.visible or not fire.visible or not u.flare[i].visible:flux=Vector3.ZERO
		var center:=mount.to_global(Vector3.BACK*(fire.position.z+.18+reach[i]*.124))
		var radius:=.65+mount.scale.z*(.53+reach[i]*.077)
		feed[i]=Vector4(center.x,center.y,center.z,1./(radius*radius))
		flux*=6.65
		feed[i+2]=Vector4(flux.x,flux.y,flux.z,mount.position.z)

func update(g):
	var u=g.hero
	if not u.is_visible_in_tree() or halo.size()!=2:return
	# The pilot can be flying separately. The two modes have different
	# velocities, and a returning aircraft opens both burners on approach.
	steps=[6,10,14][g.host.quality]
	var level:float=u.thrust
	if g.duo.recall:
		var r=g.duo.recall
		level=.35+.65*sin(PI*clampf(r.age/r.duration,0.,1.))
	elif g.human:level=.34+.14*cos(g.time)
	sync(u,u.time,CRUISE[u.index] if g.human or g.duo.recall else g.speed,level)
	feed[4]=Vector4.ZERO
	var collar=g.magic.collar
	if collar and collar.is_visible_in_tree():
		var link=collar.material_override.get_shader_parameter("link_data")
		if link is Vector4:
			var phase:float=collar.material_override.get_shader_parameter("phase")
			var p:Vector3=collar.global_position
			var energy:float=(.92+.37*link.z if link.y>.5 else .53*link.x)*(1.+.087*cos(phase*5.))
			feed[4]=Vector4(p.x,p.y,p.z,energy)
			feed[5]=Vector4(.023,.54,.96,0.) if link.y<.5 else Vector4(1.,.46,.087,0.) if link.w>.5 else Vector4(1.,.164,.075,0.)
	if u.reflection:
		for surface in u.reflection.materials:
			if surface.shader==PAINT:surface.set_shader_parameter("jet_feed",feed)
