extends Node3D
## A fixed posture dial with a counter-rotating gilt setting and twin seals.
const Hardware:=preload("res://citadel/art/hardware.gd")
const Source:=preload("res://scenery/fortress.gd")
var frame:MeshInstance3D
var dial:MeshInstance3D
var jewel:=ShaderMaterial.new()
var outer:MeshInstance3D
var inner:MeshInstance3D
var impact:=0.
var mechanical:=true
var phase:=0.
var radius:=38.

func _seal(size:float,offset:float,disc:Texture2D) -> MeshInstance3D:
	var mat:=ShaderMaterial.new()
	mat.shader=Source.RADIANCE
	mat.set_shader_parameter("disc",disc)
	mat.set_shader_parameter("aperture",.772)
	mat.render_priority=1
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.*size
	return Hardware.part(self,quad,Vector3.BACK*offset,mat)

func build(index:int,at:Vector3,stars:Texture2D,gold:Texture2D):
	position=at
	phase=index*2.57
	radius=73. if index==2 else 38.
	scale=Vector3.ONE*radius
	mechanical=index!=1
	frame=Hardware.part(self,Hardware.frame,Vector3.ZERO,Hardware.finish)
	var gauge:=ShaderMaterial.new()
	gauge.shader=preload("res://citadel/art/dial.gdshader")
	gauge.set_shader_parameter("hue",Vector3(.021,.604,1.) if mechanical else Vector3(1.,.044,.238))
	dial=Hardware.part(self,Hardware.dial,Vector3.ZERO,gauge)
	jewel.shader=preload("res://citadel/art/opal.gdshader")
	var glass:=Hardware.part(self,Hardware.glass,Vector3(0,0,.146),jewel)
	glass.scale=Vector3(.448,.448,.442)
	outer=_seal(1.62,.031,stars)
	inner=_seal(.557,.451,gold)

func update(unit,t:float,dt:float,quiet:bool):
	impact=maxf(.0,impact-3.8*dt)
	var fraction:=clampf(float(unit.guard)/maxf(1.,unit.armor),0.,1.) if unit else 1.
	var broken:bool=unit and (unit.armor_time>.0 or (unit.armor>0. and unit.guard<=.0))
	frame.rotation.z=t*.56+phase
	dial.visible=not broken
	dial.material_override.set_shader_parameter("fraction",fraction)
	dial.material_override.set_shader_parameter("hit",impact)
	outer.visible=not broken
	outer.rotation.z=-t*.36-phase
	inner.rotation.z=t*.77
	var hue:=Vector3(.017,.61,1.) if mechanical else Vector3(1.,.04,.25)
	outer.material_override.set_shader_parameter("tint",hue*2.5*(.52 if impact>0. else .16))
	inner.material_override.set_shader_parameter("tint",(Vector3(1.,.59,.043)*.64 if broken else Vector3(1.,.58,.127)*.32)*2.6)
	jewel.set_shader_parameter("clock",t+phase)
	jewel.set_shader_parameter("impact",impact*(.41 if quiet else 1.))
	var tint:=Vector3(3.8,.043,.17) if mechanical else Vector3(.07,1.54,3.15)
	jewel.set_shader_parameter("tint",Vector3(3.62,1.74,.08) if broken else tint)
