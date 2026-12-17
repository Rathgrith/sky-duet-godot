extends Node3D
# The two halves of the sundial turn in opposite directions. The pilot's
# dial stays hollow so the player can see a moving target through it.
const Forge=preload("res://solstice/relic/astrolabe.gd")
const Enamel=preload("res://solstice/mirage/glass.gdshader")
static var plates:={}
var metal:=ShaderMaterial.new()
var outer:MeshInstance3D
var inner:MeshInstance3D
var aperture:=false

static func _shape(part:int)->Mesh:
	if plates.has(part):return plates[part]
	var f:=Forge.new()
	if part==0:
		for i in 8:
			var a:=i*TAU/8.
			f.rotor=a
			f._arc(1.,1.098,a-.341,a+.341,.032,0,9)
			f._arc(1.015,1.047,a-.338,a+.338,.035,5,9)
			f._arc(1.066,1.078,a-.335,a+.335,.038,2,9)
			f._arc(1.109,1.16,a-.245,a+.245,.018,2,9)
			f._arc(1.123,1.14,a-.24,a+.24,.024,7,9)
			var r:=1.127 if i%2 else 1.174
			var long:=.21 if i%2 else .31
			f._diamond(a,r,.079,long,.061,2)
			f._diamond(a,r,.063,long*.84,.067,7)
			f._diamond(a,r,.042,long*.61,.074,5)
			f._diamond(a,r,.021,long*.38,.082,3)
			for side in [-1.,1.]:
				f._span(a+.301*side,.99,1.15,.008,.015,.039,3)
				f._diamond(a+.356*side,1.049,.021,.046,.035,5)
	else:
		for i in 4:
			var a:=i*PI*.5
			f.rotor=a
			f._arc(.82,.852,a-.53,a+.53,.01,4,11)
			f._arc(.858,.867,a-.51,a+.51,.01,3,11)
			f._arc(.891,.937,a-.71,a+.71,.019,7,13)
			f._arc(.902,.927,a-.71,a+.71,.022,5,13)
			for k in 7:
				var radius:=.959 if k%2 else .98
				f._span(a+(k-3)*.17,.883,radius,.012,.005,.031,2)
			f._diamond(a+.73,.902,.057,.147,.031,2)
			f._diamond(a+.73,.902,.043,.114,.041,5)
			if part==2:
				f._span(a,.0,.761,.13,.008,.074,2)
				f._span(a,.0,.668,.096,.003,.085,5)
				f._diamond(a+.785,.431,.102,.201,.05,5)
				f._arc(.211,.31,a-.75,a+.75,.117,3,7)
	plates[part]=f._mesh()
	return plates[part]

func _layer(id:int)->MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.mesh=_shape(id)
	item.material_override=metal
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func build(gate:bool):
	aperture=gate
	metal.shader=Enamel
	outer=_layer(0)
	inner=_layer(1 if gate else 2)

func orient(at:Vector3,eye:Vector3,t:float,r:float,ice:bool,fire:float):
	var d:=at.direction_to(eye)
	if d.is_zero_approx():d=Vector3.BACK
	var axis:=Basis.looking_at(d,Vector3.UP if absf(d.y)<.99 else Vector3.FORWARD)
	transform=Transform3D(axis*maxf(.01,r),at)
	outer.rotation=Vector3(.045*cos(3.*t),.143*sin(3.*t),t*(.31 if aperture else .87))
	inner.rotation=Vector3(.171*sin(2.*t),.064*cos(4.*t),-t*(.53 if aperture else 1.76))
	metal.set_shader_parameter("glass",Color("31eee3" if ice else "ff6227"))
	metal.set_shader_parameter("phase",t*5.)
	metal.set_shader_parameter("intensity",.84+fire*.93)
