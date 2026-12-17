extends Node3D
## Each station owns an independent crystal, foundation, and release clock.
## The upper assembly and fallen claws share the same authored lacquer.
const Paint:=preload("res://ground/fall/lacquer.gdshader")
const Prism:=preload("res://ground/fall/prism.gdshader")
const Seal:=preload("res://scenery/fortress.gd")
var core:=false
var summit:=false
var slot:=0
var center:=Vector3.ZERO
var radius:=.0
var age:=-1.
var hit:=.0
var loss:=.0
var power:=1.
var foot:MeshInstance3D
var live:MeshInstance3D
var debris:MeshInstance3D
var arms:Array[MeshInstance3D]=[]
var spindle:Node3D
var setting:MeshInstance3D
var glass:MeshInstance3D
var east:MeshInstance3D
var west:MeshInstance3D
var circle:MeshInstance3D
var source
var prefix:String

func _part(parent:Node3D,id:String)->MeshInstance3D:
	var p:=MeshInstance3D.new()
	p.mesh=load(prefix+id+".res")
	var m:=ShaderMaterial.new()
	m.shader=Prism if id=="glass" else Paint
	p.material_override=m
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p

func build(g,u,index:int,disc:Texture2D):
	source=u
	center=g.aim(u)
	core=u.kind=="CORE"
	slot=u.site if core else index*4
	summit=core and slot==3
	radius=u.radius*1.18 if core else 31.
	position=center-Vector3.UP*110. if core else center
	if u.body is GeometryInstance3D:u.body.hide()
	prefix="res://ground/fall/"+("sun_" if summit else "rose_" if core else "camp_")
	if not core:
		foot=_part(self,"dais")
		live=_part(self,"relay")
		return
	if summit:
		var delta:Vector3=g.sky.bases[2]-position
		rotation.y=atan2(delta.x,delta.z)
	foot=_part(self,"base")
	foot.material_override.set_shader_parameter("plaza",264. if summit else 157.)
	live=_part(self,"live")
	debris=_part(self,"ruins")
	for i in 4:arms.append(_part(self,"claw"))
	spindle=Node3D.new()
	add_child(spindle)
	setting=_part(spindle,"bezel")
	glass=_part(setting,"glass")
	glass.material_override.set_shader_parameter("amber",float(summit))
	east=_part(spindle,"east")
	west=_part(spindle,"west")
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*(366. if summit else 228.)
	circle=MeshInstance3D.new()
	circle.mesh=quad
	add_child(circle)
	circle.position.y=47.
	circle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring:=ShaderMaterial.new()
	ring.shader=Seal.RADIANCE
	ring.set_shader_parameter("disc",disc)
	ring.set_shader_parameter("tint",Vector3(2.1,.86,.051) if summit else Vector3(2.1,.014,.068))
	circle.material_override=ring

func _tint(m:MeshInstance3D,walls:Vector3,lights:Vector3):
	m.material_override.set_shader_parameter("gain",walls)
	m.material_override.set_shader_parameter("light_mix",lights)

func _claws():
	var cut:=smoothstep(.03,.16,age)-.28*smoothstep(.16,.21,age)*(1.-smoothstep(.21,.31,age))
	var scorch:=smoothstep(.06,1.02,age)
	_tint(foot,Vector3.ONE-Vector3(.52,.58,.53)*scorch,Vector3.ONE*(1.-.994*cut))
	foot.material_override.set_shader_parameter("burn",1.18*smoothstep(.03,.63,age))
	_tint(debris,Vector3.ONE*(1.-.63*scorch),Vector3.ONE-Vector3(.77,.94,.95)*smoothstep(1.,18.,age))
	for i in 4:
		var a:=PI*(.25+.5*i)
		var n:=i*7.327+slot*9.18
		var t:=maxf(.0,age-.025-.083*((i+slot)%4))
		var v:=t/(.81+.105*sin(n))
		var u:=minf(1.,v)
		var bounce:=maxf(.0,v-1.)
		var drop:=.33*u+.67*u*u-.092*exp(-5.6*bounce)*absf(sin(bounce*15.))
		var dist:=(85. if summit else 56.)*.68+8.*drop
		var arm:=arms[i]
		arm.position=Vector3(sin(a)*dist,31.-10.*drop,cos(a)*dist)
		arm.rotation=Vector3((1.49+.06*cos(n))*drop,a+.24*drop*sin(n*4.),.26*drop*cos(3.*n))
		_tint(arm,Vector3.ONE*(1.-.71*smoothstep(.0,.79,t)),Vector3.ONE*(1.-.988*smoothstep(.0,.26,t)))

func _relay(t:float):
	visible=age<1.33
	if not visible:return
	var k:=maxf(age,.0)
	var phase:=slot*2.4
	var glow:=power*(1.-smoothstep(.0,.38,k))
	var flash:=hit if age<.0 else 1.-smoothstep(.0,.16,k)
	var pulse:=glow*(.93+.14*sin(4.4*(t+phase)))+flash*1.6
	var fall:=smoothstep(.61,1.33,k)
	var y:=-9.+glow*2.6*sin(2.1*(t+phase))
	var size:=1.22*(1.-fall)
	foot.position=Vector3.UP*(y-73.*k*k)
	foot.rotation=Vector3(.49*k,phase-.43*t,k*2.16)
	foot.scale=Vector3.ONE*size
	var paint:=Vector3.ONE*((.64+.36*glow)*(1.-.65*fall)+flash*3.)
	_tint(foot,paint,Vector3(.429,.082,1.)*(.017+pulse))
	live.position=Vector3(k*33.*sin(phase),y+k*(43.-65.*k),k*33.*cos(phase))
	live.rotation=Vector3(k*4.2,phase+.72*t,-k*3.)
	live.scale=Vector3.ONE*size*(1.+.06*flash)
	_tint(live,paint,Vector3.ONE*(.018+pulse))

func pose(t:float,reel:float,charge:float):
	if is_instance_valid(source):
		power=.0 if source.offline else 1.
		loss=clampf(1.-source.hp/maxf(.01,source.health),.0,1.)
	if not core:
		_relay(t)
		return
	var dead:=age>=.0
	live.visible=not dead
	spindle.visible=not dead
	debris.visible=dead
	circle.visible=not dead and power>.0
	for arm in arms:arm.visible=dead
	if dead:
		_claws()
		return
	circle.basis=Basis(Vector3.RIGHT,-PI*.5)*Basis(Vector3.BACK,t*(.27 if summit else -.37))
	var clock:=t+slot*.89
	spindle.position.y=110.+(3.*sin(1.76*t+slot)+charge*4.)*power
	spindle.rotation.y=reel*reel*11.
	setting.rotation.y=.61*clock+.9*charge
	east.rotation=Vector3(PI*.5+.57+.084*sin(clock*1.04),clock*.47,clock*.89+charge*1.87)
	west.rotation=Vector3(PI*.5-.52+.11*cos(clock*.83),clock*.55+.25,-clock*.72-charge*2.36)
	for m in [live,setting,east,west]:
		m.material_override.set_shader_parameter("light_mix",Vector3.ONE*(.018+.982*power*(1.+.57*charge)))
		m.material_override.set_shader_parameter("impact",hit)
	var mat:ShaderMaterial=glass.material_override
	mat.set_shader_parameter("clock",clock)
	mat.set_shader_parameter("damage",loss)
	mat.set_shader_parameter("power",power)
	mat.set_shader_parameter("charge",maxf(charge,reel*3.8))
	mat.set_shader_parameter("hit",hit)
