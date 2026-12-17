extends Node3D
## Beam length comes from the resolved, scenery-clipped combat hit. It
## never acquires a new target or modifies the attack's collision volume.
const FLUX:=preload("res://magic/chant_flux.gdshader")
const SPECTRUM:=["ff315e","ff982f","ffe855","51ffa4","4ef6ff","417dff","c552ff"]
var spectrum:Array[Color]=[]
var ivory:=Color("fff3da").srgb_to_linear()
var ice:=Color("90faff").srgb_to_linear()
var skin:=ShaderMaterial.new()
var seal:MeshInstance3D
var eye:Vector3
var aim:Vector3
var span:=.0
var gain:=.0
var focus:=.0
var alpha:=.0

func _init():
	name="StellarFlux"
	hide()
	for hue in SPECTRUM:spectrum.append(Color(hue).srgb_to_linear())

func _build(g):
	var hull:=CylinderMesh.new()
	hull.radial_segments=32
	hull.rings=23
	hull.top_radius=1.
	hull.bottom_radius=1.
	hull.height=1.
	var column:=MeshInstance3D.new()
	column.mesh=hull
	column.custom_aabb=AABB(Vector3(-108.,-108.,-1600.),Vector3(216.,216.,1602.))
	column.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.shader=FLUX
	skin.render_priority=5
	column.material_override=skin
	add_child(column)
	seal=MeshInstance3D.new()
	seal.mesh=g.magic.stamp.mesh
	seal.material_override=g.magic.stamp.material_override.duplicate()
	seal.material_override.render_priority=6
	seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seal)

func _radius(z:float)->float:return (.36+62.*(1.-exp(-.00125*z)))*gain
func _at(z:float,r:float,phi:float)->Vector3:
	return global_transform*Vector3(r*cos(phi),r*sin(phi),-z)

func _room(p:Vector3,r:float)->float:
	var dir:=p-eye
	var d:=dir.length()
	var near:=smoothstep(maxf(.9,r*.7),maxf(4.,r*3.2),d)
	if dir.dot(aim)<0.:return near
	return near*(.1+.9*smoothstep(.025,.123,dir.cross(aim).length()/maxf(d,.01)))

func _polish(fx,t:float,quiet:bool,low:bool):
	var length:=log(1.+span*.63)
	var bands:=3 if low else 5
	var n:=28 if low else 48
	var prev:=Vector3.ZERO
	for i in bands:
		var u:=fposmod((i+.29)/bands+t*.39,1.)
		var z:=(exp(length*u)-1.)/.63
		var r:=_radius(z)
		var dir:=(global_position-global_basis.z*z-eye).normalized()
		var room:=1. if dir.dot(aim)<0. else smoothstep(.014,.101,dir.cross(aim).length())
		var wave:=alpha*smoothstep(.0,.12,u)*(1.-smoothstep(.78,1.,u))*(.08+.92*room)
		if wave<.01:continue
		var angle:=t*.82+i*.98
		var shade:=ivory if i%2 else ice
		var last:=.0
		for k in n+1:
			var phi:=TAU*k/n+angle
			var p:=_at(z,r*(1.26+.5*u),phi)
			var intensity:=wave*_room(p,r)
			var a:=minf(last,intensity)
			if k and a>.005:
				fx._line(0,prev,p,r*.034,r*.034,Color(shade,a*.56),2.25)
				if not low:fx._line(0,prev,p,r*.113,r*.113,Color(spectrum[(i+2)%7],a*.19),1.98)
			if k<n and k*4%n==0:fx._sprite(1,p,r*.27,Color(ivory,intensity*.61),3.,.0,1.,phi)
			prev=p
			last=intensity
	var steps:=22 if low else 42
	for j in 7:
		var shade:=spectrum[j]
		var base:=j*TAU/7.+t*1.73
		var last:=.0
		for i in steps+1:
			var u:=float(i)/steps
			var z:=(exp(length*u)-1.)/.63
			var r:=_radius(z)
			var phi:=base-u*8.1+.17*sin(12.*u+t*3.)
			var p:=_at(z,r*(1.19+.18*sin(19.*u+base)),phi)
			var intensity:=_room(p,r)*alpha*(1.-smoothstep(.81,1.,u))
			var a:=minf(last,intensity)
			if i and a>.005:fx._line(0,prev,p,r*.047,r*.047,Color(shade,a*.72),2.56)
			prev=p
			last=intensity
		for i in (2 if low else 5):
			var u:=fposmod(.754*i+.237*j+t*.53,1.)
			var z:=(exp(length*u)-1.)/.63
			var r:=_radius(z)
			var phi:=base-8.1*u+i*.53
			var p:=_at(z,r*(1.5+.32*i),phi)
			var a:=alpha*smoothstep(.0,.13,u)*(1.-smoothstep(.43,.88,u))*_room(p,r)
			if a<.01:continue
			fx._sprite(2,p,r*(.094 if i%2 else .161),Color(shade if i%2 else ivory,a),20.,.0,1.,phi+2.*t)
			if not quiet:fx._sprite(1,p,r*.43,Color(shade,.52*a),3.,.0,1.,phi)

func draw(g):
	hide()
	if g.flash<=0. or not g.human or not g.beam_focus:return
	var axis:Vector3=g.beam_tip-g.pos
	span=axis.length()-1.51
	if span<.01:return
	if not seal:_build(g)
	axis=axis.normalized()
	global_transform=Transform3D(Basis(Quaternion(Vector3.FORWARD,axis)),g.pos+axis*1.51)
	show()
	var quiet:bool=not g.host.hud_shake
	var t:float=.0 if quiet else g.duo.simulation_time
	eye=g.cam.global_position
	alpha=smoothstep(.0,.27,g.flash)
	gain=.1+.9*alpha
	focus=span
	if g.beam_focus.alive:
		focus=clampf((g.aim(g.beam_focus)-global_position).dot(axis),.01,span)
	aim=(global_position+axis*focus-eye).normalized()
	skin.set_shader_parameter("span",span)
	skin.set_shader_parameter("gain",gain)
	skin.set_shader_parameter("age",t)
	skin.set_shader_parameter("opacity",alpha*(.86 if quiet else 1.))
	skin.set_shader_parameter("aim",focus)
	g.magic.stamp.hide()
	seal.rotation.z=-1.65*t
	seal.scale=Vector3.ONE*2.68*gain
	seal.material_override.set_shader_parameter("intensity",.54*alpha)
	var energy:=alpha*smoothstep(1.1,3.8,eye.distance_to(global_position))
	g.fx._sprite(1,global_position,.98,Color(1.,.456,.044,.4*energy),.0,.0)
	g.fx._sprite(1,global_position,1.24,Color(ivory,.43*energy),3.,.0,1.,t*1.4)
	_polish(g.fx,t,quiet,quiet or g.host.quality<2)
