extends RefCounted
## Machined gate sectors, irises and luminous recovery beacons.
const Forge=preload("res://solstice/relic/astrolabe.gd")
const Glass=preload("res://solstice/mirage/glass.gdshader")
const Iris=preload("res://solstice/mirage/iris.gdshader")
static var shapes:Dictionary={}

static func mesh(id:String)->Mesh:
	if id in shapes:return shapes[id]
	var f:=Forge.new()
	if id=="lens":
		for i in 12:
			var a:=i*TAU/12.
			f.rotor=a
			f._arc(406.,478.,a-.221,a+.221,27.,0,6)
			f._arc(411.,419.,a-.218,a+.218,28.,6,6)
			f._arc(459.,475.,a-.207,a+.207,31.,2,6)
			f._arc(426.,443.,a-.191,a+.191,30.,7,6)
			f._diamond(a,502.,57.,123. if i%3==0 else 64.,33.,2)
			f._diamond(a,497.,47.,108. if i%3==0 else 55.,36.,7)
			f._diamond(a,492.,35.,83. if i%3==0 else 43.,39.,4)
			f._diamond(a,492.,12.,41.,42.,6)
			for sign_ in [-1.,1.]:
				f._span(a+sign_*.213,385.,475.,5.,11.,32.,3)
				f._span(a+sign_*.196,347.,421.,.3,5.,34.,6)
	elif id=="fan":
		for i in 8:
			var a:=i*TAU/8.
			f.rotor=a
			f._arc(520.,537.,a-.31,a+.31,8.,4,9)
			f._arc(544.,550.,a-.297,a+.297,11.,6,9)
			for k in 6:
				f._span(a-.24+k*.092,551.,601. if k==0 else 571.,3.,3.,9.,2)
	elif id=="gem":
		for i in 4:
			var a:=i*TAU/4.
			f._diamond(a,47.,13.,35.,6.,6)
			f._arc(58.,65.,a-.57,a+.57,8.,4,8)
		f._diamond(.0,0.,15.,15.,7.,3)
	shapes[id]=f._mesh()
	return shapes[id]

static func make(rig:Node3D,shape:Mesh,art:ShaderMaterial)->MeshInstance3D:
	var inst:=MeshInstance3D.new()
	inst.mesh=shape
	inst.material_override=art
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(inst)
	return inst

static func lens()->Node3D:
	var rig:=Node3D.new()
	rig.name="Heliograph"
	var enamel:=ShaderMaterial.new()
	enamel.shader=Glass
	enamel.set_shader_parameter("glass",Color("ff5419"))
	make(rig,mesh("lens"),enamel)
	make(rig,mesh("fan"),enamel)
	var quad:=QuadMesh.new()
	quad.size=Vector2(1200.,1200.)
	var surface:=ShaderMaterial.new()
	surface.shader=Iris
	make(rig,quad,surface)
	return rig

static func spin(site:Dictionary,dt:float):
	var rig:Node3D=site.core
	site.turn+=dt
	rig.get_child(0).rotation.z=site.turn*.078
	rig.get_child(1).rotation.z=-site.turn*.219
	var surface:ShaderMaterial=rig.get_child(2).material_override
	surface.set_shader_parameter("phase",site.turn)
	surface.set_shader_parameter("opened",site.hue)
	var metal:ShaderMaterial=rig.get_child(0).material_override
	metal.set_shader_parameter("glass",Color("ff5419").lerp(Color("54ecff"),site.hue))
	metal.set_shader_parameter("phase",site.turn*2.)

static func cache()->Node3D:
	var body:=Node3D.new()
	var tint:=ShaderMaterial.new()
	tint.shader=Glass
	make(body,mesh("gem"),tint)
	make(body,mesh("gem"),tint).rotation.y=PI*.5
	return body
