extends Node3D
## The shadow wall, sliced rings and moving map marker all sample the
## same cone as the contact test. The moon itself is a distant billboard.
var shadow:MeshInstance3D
var moon:MeshInstance3D
var veil:=ShaderMaterial.new()
var orb:=ShaderMaterial.new()

func _piece(model:Mesh,shader:ShaderMaterial)->MeshInstance3D:
	var q:=MeshInstance3D.new()
	q.mesh=model
	q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.material_override=shader
	add_child(q)
	return q

func _init():
	name="MoonShadow"
	veil.shader=preload("res://vault/owl/umbra.gdshader")
	orb.shader=preload("res://vault/owl/moon.gdshader")
	orb.render_priority=-3
	veil.render_priority=-2
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	moon=_piece(quad,orb)
	var tube:=CylinderMesh.new()
	tube.height=1.
	tube.top_radius=1.
	tube.bottom_radius=1.
	tube.radial_segments=96
	tube.rings=1
	tube.cap_top=false
	tube.cap_bottom=false
	shadow=_piece(tube,veil)
	shadow.extra_cull_margin=1120.
	hide()

func draw(g,spell,gate):
	show()
	var d:float=spell.LIMIT
	var radius:float=spell.APERTURE
	var axis:Vector3=spell.axis
	var tangent:=axis.cross(Vector3.UP).normalized()
	if tangent.length_squared()<.01:tangent=axis.cross(Vector3.RIGHT).normalized()
	var normal:=tangent.cross(axis)
	shadow.transform=Transform3D(Basis(tangent*radius,axis*d,normal*radius),gate.pos+axis*d*.5)
	veil.set_shader_parameter("spread",d/spell.distance)
	veil.set_shader_parameter("start",spell.SHADE_START/d)
	var t:float=1.-spell.time_left/spell.PERIOD
	var alpha:=smoothstep(.0,.068,t)
	veil.set_shader_parameter("beat",t)
	# Start softening at the boundary, just before the safe signal.
	var ratio:float=spell.offset/spell.radius_at(maxf(.0,spell.depth))
	var inside:=1.-smoothstep(.96,1.45,ratio) if spell.depth>=spell.SHADE_START and spell.depth<=d else .0
	veil.set_shader_parameter("shelter",inside)
	var height:=657.*alpha
	var center:Vector3=spell.moon+Vector3.DOWN*(1.-alpha)*1230.
	moon.transform=Transform3D(g.cam.basis.scaled(Vector3.ONE*maxf(1.,height*1.48)),center)
	orb.set_shader_parameter("beat",t)
	orb.set_shader_parameter("in_shadow",spell.inside)
