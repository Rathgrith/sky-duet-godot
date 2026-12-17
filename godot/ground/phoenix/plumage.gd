extends RefCounted
const Ink=preload("res://ground/phoenix/flame.gdshader")
const EYE:=220.
const INNER:=348.
const OUTER:=1490.
const BEND:=.00093
const HEIGHT:=315.
const WIDTH:=52.
const TURQUOISE=Color("8ffff1")
const ORANGE=Color("ffc481")
var root:Node3D
var wheel:MeshInstance3D
var guide:MeshInstance3D
var material:ShaderMaterial
var _positions:=PackedVector3Array()
var _uv:=PackedVector2Array()
var _kind:=PackedVector2Array()
var _faces:=PackedInt32Array()

func _pair(a:Vector3,b:Vector3,t:float,kind:int,first:bool):
	var at:=_positions.size()
	_positions.append(a)
	_positions.append(b)
	_uv.append(Vector2(t,-1.))
	_uv.append(Vector2(t,1.))
	_kind.append(Vector2(kind,0.))
	_kind.append(Vector2(kind,0.))
	if first:return
	_faces.append_array(PackedInt32Array([at-2,at-1,at,at,at-1,at+1]))

func _ring(radius:float,width:float,kind:int,height:=.0):
	for i in 129:
		var s:=float(i)/128.
		var dir:=Vector3(cos(TAU*s),0.,-sin(TAU*s))
		var top:=Vector3.UP*height
		_pair(dir*(radius-width)+top,dir*(radius+width)+top,s,kind,i==0)

func _make()->MeshInstance3D:
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=_positions
	arr[Mesh.ARRAY_TEX_UV]=_uv
	arr[Mesh.ARRAY_TEX_UV2]=_kind
	arr[Mesh.ARRAY_INDEX]=_faces
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var node:=MeshInstance3D.new()
	node.mesh=m
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	_positions=PackedVector3Array()
	_uv=PackedVector2Array()
	_kind=PackedVector2Array()
	_faces=PackedInt32Array()
	return node

func open(g,at:Vector3):
	clear()
	root=Node3D.new()
	root.name="SuzakuWheel"
	g.add_child(root)
	root.position=at
	material=ShaderMaterial.new()
	material.shader=Ink
	for blade in 3:
		for kind in 5:
			for i in 65:
				var s:=float(i)/64.
				var r:=lerpf(INNER,OUTER,s)
				var a:=TAU*blade/3.-BEND*(r-INNER)
				var base:=Vector3(cos(a),0.,-sin(a))*r
				var side:=Vector3(-sin(a),0.,-cos(a))*WIDTH
				if kind==0:
					_pair(base-Vector3.UP*HEIGHT,base+Vector3.UP*HEIGHT,s,0,i==0)
				elif kind==1:
					_pair(base-side,base+side,s,1,i==0)
				else:
					var seam:=base+Vector3.UP*HEIGHT*(kind-3)
					_pair(seam-side*.22,seam+side*.22,s,2,i==0)
	_ring(OUTER,5.5,2)
	_ring(INNER,8.,2)
	_ring(EYE,14.,3)
	_ring(EYE*.75,10.,3)
	wheel=_make()
	_ring(EYE,18.,4)
	_ring(EYE*.82,7.,3)
	guide=_make()

func clear():
	if is_instance_valid(root):
		root.visible=false
		root.queue_free()
	root=null
	wheel=null
	guide=null
	material=null

func draw(g,s):
	if not is_instance_valid(root):return
	var hot:bool=s.phase==s.Phase.WHEEL
	material.set_shader_parameter("pulse_time",g.time)
	material.set_shader_parameter("charge",1. if hot else minf(1.,s.age/s.WARNING))
	material.set_shader_parameter("live",float(hot))
	wheel.rotation.y=s.turn
	guide.basis=g.cam.basis*Basis(Vector3.RIGHT,PI*.5)*Basis(Vector3.UP,g.time*.61)
	var bright:=Color(.16,1.6,1.52,.82)
	var start:Vector3=g.aim(s.site)
	g.fx._line(0,start,s.hub,3.2,6.2,bright,1.17)
	g.fx._sprite(2,s.hub,38.,bright,0.,3.)
	var bird:Vector3=s.actor.pos
	for j in [-1.,1.]:
		var base:Vector3=bird+s.actor.body.basis*Vector3(7.*j,0.,2.)
		var tip:Vector3=bird+s.actor.body.basis*Vector3(j*34.,3.,19.)
		g.fx._line(0,base,tip,3.7,.5,Color(1.9,.29,.04,.8),2.)
		g.fx._line(0,tip,tip+s.actor.body.basis*Vector3(j*2.,2.,25.),1.8,.1,Color(1.5,.64,.10,.55),1.6)


# Reversing a wheel sends all three streams up toward the banking aircraft.
# The hot geometry is already gone. Only the normal effects pool lives here.
func reflect(g,s):
	var t:float=clampf(s.age/1.18,.0,1.)
	if t>=1.:return
	var goal:Vector3=s.actor.pos
	var strength:=1.-smoothstep(.61,1.,t)
	var ice:=Color(.13,1.57,1.85,.81*strength)
	var gold:=Color(1.8,1.3,.48,.96*strength)
	for blade in 3:
		var phase:float=s.turn+blade*TAU/3.-2.35*t
		for j in 10:
			var u:=float(j)/9.
			var radius:=lerpf(INNER,OUTER,u)
			var kick:=smoothstep(u*.18,.8+.2*u,t)
			var a:=phase-BEND*(radius-INNER)
			var pos:Vector3=s.hub+radius*Vector3(cos(a),0.,-sin(a))
			pos=pos.lerp(goal,kick)+Vector3.UP*(315.+155.*u)*sin(PI*kick)
			var side:=Vector3(sin(a),.42,cos(a))
			var width:=52.*(1.-kick)+8.
			g.fx._line(0,pos-side*width,pos+side*width,1.,8.*strength,ice,1.9)
			g.fx._sprite(2,pos,12.*strength+2.,gold if j%3==0 else ice,.0,1.2)
	if t>.48:
		var glow:float=sin(PI*inverse_lerp(.48,1.,t))
		g.fx._sprite(1,goal,glow*69.,ice,.0,4.)

func warning(h,g,s):
	var drill=g.host.intel.flight
	if drill.active and drill.key=="SUZAKU":return
	var approach:bool=s.phase==s.Phase.INBOUND
	var lit:bool=s.phase==s.Phase.WHEEL
	var key:String="十字键左" if g.host.pad else "B"
	var text:String="SUZAKU    /    "+s.site.name_+"    "+key+"  锁定朱雀"
	var ink:=ORANGE
	var progress:=0.
	if not approach:
		var d:float=s.hub.y-g.pos.y
		var way:="蓝环同高" if absf(d)<145. else ("蓝环 ↑ " if d>.0 else "蓝环 ↓ ")+"%d m"%abs(roundi(d))
		if not lit:
			text="火翼  %.1f s    /    拉高或穿蓝环"%(s.WARNING-s.age)
			progress=s.age/s.WARNING
		else:
			text="火翼    /    "+way+"     %.1f s"%(s.SWEEP-s.age)
			progress=1.-s.age/s.SWEEP
			ink=TURQUOISE if absf(d)>HEIGHT+35. else ORANGE
	elif g.target==s.actor:text="SUZAKU    /    "+key+"  选中 "+s.site.name_
	elif g.target==s.site or g.target and (g.target.depot or g.target.owner_):return
	var w:float=h.heavy.get_string_size(text,0,-1,17).x+36.
	h.box(800.-w*.5,224.,w,31.,Color("071724d9"))
	h.center(246,text,17,ink,true)
	if not approach:h.box(800.-w*.5,254.,progress*w,2.,ink)
