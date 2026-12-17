extends RefCounted
## Sky Duet's native ridge models. Positions are in metres, feet at y=0.
## One shared mesh per silhouette, one shared animated material for the map.

const LACQUER := preload("res://ground/lacquer.gdshader")
const MESHES := {
	"CORE": preload("res://ground/core.res"),
	"RELAY": preload("res://ground/relay.res"),
	"HANGAR": preload("res://ground/hangar.res"),
	"AA": preload("res://ground/aa.res"),
	"SAM": preload("res://ground/sam.res"),
	"CIWS": preload("res://ground/ciws.res"),
	"TANK": preload("res://ground/tank.res"),
	"ARTILLERY": preload("res://ground/artillery.res"),
	"FLAK": preload("res://ground/flak.res"),
}
static var shared: ShaderMaterial


static func make(kind: String) -> Node3D:
	if not MESHES.has(kind):
		return null
	if not shared:
		shared = ShaderMaterial.new()
		shared.shader = LACQUER
	var model := MeshInstance3D.new()
	model.name = kind
	model.mesh = MESHES[kind]
	model.material_override = shared
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.extra_cull_margin = 2.2
	return model
