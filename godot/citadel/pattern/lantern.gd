extends Node3D
## The four stations share two sets of baked meshes. Glass retains its
## original per-facet brightness, with an independent pulse per jewel.
const BASE=[preload("res://citadel/pattern/azure_base.res"),preload("res://citadel/pattern/amethyst_base.res")]
const CROWN=[preload("res://citadel/pattern/azure_head.res"),preload("res://citadel/pattern/amethyst_head.res")]
const REMAINS=[preload("res://citadel/pattern/azure_ruin.res"),preload("res://citadel/pattern/amethyst_ruin.res")]
const FACETS=preload("res://citadel/pattern/lantern.gdshader")
const AURA=preload("res://citadel/pattern/aura.gdshader")
var frame:=ShaderMaterial.new()
var plane:=QuadMesh.new()
var lamps:Array[Dictionary]=[]

func _body(parent:Node3D,mesh:Mesh)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_surface_override_material(0,frame)
	parent.add_child(node)
	return node

func setup(g):
	name="LanternGalleries"
	frame.shader=FACETS
	plane.size=Vector2.ONE
	for i in 4:
		var type:=int(i>=2)
		var mount:=Node3D.new()
		mount.name=("AzureLantern" if i<2 else "AmethystCrest")+("R" if i%2 else "L")
		add_child(mount)
		_body(mount,BASE[type])
		var crown:=_body(mount,CROWN[type])
		var wreck:=_body(mount,REMAINS[type])
		var glass:=ShaderMaterial.new()
		glass.shader=FACETS
		crown.set_surface_override_material(1,glass)
		var aura:=ShaderMaterial.new()
		aura.shader=AURA
		aura.render_priority=5
		aura.set_shader_parameter("tint",Color("37dfff") if i<2 else Color("e532ff"))
		var glow:=MeshInstance3D.new()
		glow.mesh=plane
		glow.material_override=aura
		glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.extra_cull_margin=67.
		glow.position.z=17.
		crown.add_child(glow)
		lamps.append({"mount":mount,"crown":crown,"wreck":wreck,"glass":glass,"glow":glow,"aura":aura,"dark_at":-1.})
	advance(g,0.)

func advance(g,_dt:float):
	var roster:Array=g.bastion.watch
	visible=not g.bastion.lost and not roster.is_empty()
	if not visible: return
	var inverse:Basis=g.boss.body.basis.transposed()
	var still:bool=not g.host.hud_shake
	for i in lamps.size():
		var lamp:=lamps[i]
		var u=roster[i] if i<roster.size() else null
		lamp.mount.visible=u!=null
		if not u: continue
		lamp.mount.position=u.station
		lamp.wreck.visible=not u.alive
		lamp.crown.visible=u.alive
		if not u.alive: continue
		var focus:Vector3=u.stream.get("aim",g.pos)
		var point:Vector3=inverse*(focus-u.pos)
		var tilt:=.33 if i<2 else .84
		var pitch:=atan2(-point.y,Vector2(point.x,point.z).length())
		var yaw:=atan2(point.x,point.z)
		if u.offline:
			if lamp.dark_at<0.: lamp.dark_at=g.time
		else: lamp.dark_at=-1.
		var t:float=lamp.dark_at if u.offline else g.time
		var spin:=0. if i<2 or still else t*(.39 if i==2 else -.39)
		lamp.crown.basis=Basis.from_euler(Vector3(clampf(pitch,-tilt,tilt),yaw,spin),EULER_ORDER_YXZ)
		lamp.glow.visible=not u.offline
		if u.offline:
			lamp.glass.set_shader_parameter("radiance",.022)
			continue
		var flash:=clampf(u.flash,0.,1.)*(.46 if still else 1.)
		var strength:=flash+(.19 if u.stream else 0.)
		lamp.glass.set_shader_parameter("radiance",.96+strength*.51)
		lamp.aura.set_shader_parameter("strength",strength)
