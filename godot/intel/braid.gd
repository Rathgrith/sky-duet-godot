extends Node3D
## Rotating Crown pair in the dossier. Both use their live number decals.
const Craft=preload("res://contacts/models.gd")
var leader:Node3D
var weave:=ImmediateMesh.new()
var gold:=StandardMaterial3D.new()

func mount(wing:Node3D):
	name="Resonance"
	wing.add_child(self)
	leader=Craft.make("CROWN",4,false,0,0)
	leader.name="Crown01"
	add_child(leader)
	var link:=MeshInstance3D.new()
	link.name="Braid"
	link.mesh=weave
	link.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(link)
	gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.cull_mode=BaseMaterial3D.CULL_DISABLED
	gold.vertex_color_use_as_albedo=true

func pose(wing:Node3D,dt:float,t:float):
	var offset:=Vector3(35.,4.+2.*sin(t*1.3),-12.)
	wing.position=-offset*.5
	leader.position=offset
	Craft.animate(leader,dt,-.16*sin(t),false)
	weave.clear_surfaces()
	var axis:=offset.normalized()
	var back:=axis.cross(Vector3.UP).normalized()
	var up:=back.cross(axis)
	for strand in 4:
		weave.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,gold)
		for j in 41:
			var s:=j/40.
			var angle:float=TAU*(s*1.5-t*.37)+strand*PI
			var width:float=[.61,.17,.115,.115][strand]
			var radial:=back*sin(angle)+up*cos(angle)
			var arc:=sin(PI*s)
			var center:=offset*s+(up*2.1+radial*(.92 if strand>=2 else .0))*arc
			var pulse:=pow(maxf(.0,cos(TAU*(s-t*.79))),8.)
			var color:=Color("ff9e39") if strand!=1 else Color("fff3a5")
			color=color.lerp(Color.WHITE,pulse*.86)
			color.a=(.24 if strand==0 else .98)*smoothstep(.03,.20,arc)
			var edge:Vector3=(up if strand==0 else back if strand==1 else radial)*width*(1.+pulse*.72)
			weave.surface_set_color(color)
			weave.surface_add_vertex(center-edge)
			weave.surface_set_color(color)
			weave.surface_add_vertex(center+edge)
		weave.surface_end()
