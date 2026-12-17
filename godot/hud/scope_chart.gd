extends ColorRect
## The actual contours of the mountain mesh at local y = -624/-382/-125 m,
## the port streets, and the swept outline of the fortress. These are baked
## as local metre-space quads and projected on the GPU in one draw per map.
const RIDGE=preload("res://hud/scope_ridge.res")
const BAY=preload("res://hud/scope_bay.res")
const HULL=preload("res://hud/scope_citadel.res")
var chart:=MeshInstance2D.new()

func _init():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	z_index=-1
	material=ShaderMaterial.new()
	material.shader=preload("res://scope.gdshader")
	chart.material=ShaderMaterial.new()
	chart.material.shader=preload("res://hud/scope_chart.gdshader")
	add_child(chart)

func update_scope(g,p:Vector2,r:float,limit:float,front:Vector3,animate:bool):
	visible=true
	var zoom:=clampf((r-102.)/38.,0.,1.)
	chart.position=Vector2.ONE*(r+26.)
	position=p-chart.position
	size=2.*chart.position+Vector2(147.*zoom,-1.)
	material.set_shader_parameter("origin",chart.position)
	material.set_shader_parameter("panel",size)
	material.set_shader_parameter("radius",r)
	material.set_shader_parameter("extended",smoothstep(.06,.71,zoom))
	material.set_shader_parameter("seconds",g.time)
	material.set_shader_parameter("animate",animate)
	var origin:=Vector3.ZERO
	var heading:=0.
	chart.visible=true
	if g.mission==1:
		chart.mesh=RIDGE
		origin=g.sky.bases[0]+Vector3(500,0,0)
	elif g.mission==0 and g.phase<3:
		chart.mesh=BAY
		origin.z=-4600.
	elif g.mission==0 and g.phase==6 and g.boss and g.boss.alive:
		chart.mesh=HULL
		origin=g.boss.pos
		heading=atan2(g.boss.vel.x,-g.boss.vel.z)
	else:
		chart.visible=false
		return
	var angle:=atan2(front.x,-front.z)
	var d:Vector3=origin-g.pos
	chart.material.set_shader_parameter("center_m",Vector2(d.x,d.z).rotated(-angle))
	chart.material.set_shader_parameter("axis",Vector2.from_angle(angle-heading))
	chart.material.set_shader_parameter("reach",r-9.)
	chart.material.set_shader_parameter("scale_m",limit)
	chart.material.set_shader_parameter("zoom",zoom)
