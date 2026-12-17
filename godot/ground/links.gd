extends RefCounted
const GOLD:=Color("ffb133")
const IVORY:=Color("fff5cb")
const SILK:=Color("95fffa")
const JADE:=Color("14bde9")

static func make_wave(g):
	var mesh:=CylinderMesh.new()
	mesh.height=224.
	mesh.top_radius=1660.
	mesh.bottom_radius=1660.
	mesh.radial_segments=128
	mesh.rings=1
	var material:=ShaderMaterial.new()
	material.shader=preload("res://ground/wave.gdshader")
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.name="ScarletRipple"
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(node)
	node.hide()
	return node

static func _bead(a:Vector3,b:Vector3,lift:Vector3,t:float)->Vector3:
	return a.lerp(b,t)+lift*(4.*t*(1.-t))

static func _cord(g,a:Vector3,b:Vector3,travel:float):
	var da:Vector3=a-g.cam.position
	var db:Vector3=b-g.cam.position
	var distance:=minf(da.length(),db.length())
	if distance>=5100. or a.distance_squared_to(b)<1.: return
	var chain:=travel>=0.
	var spread:=da.cross(db).length()/maxf(1.,da.length()*db.length())
	var room:=smoothstep(.068,.175,spread)
	var gain:float=(1.-smoothstep(3150.,5100.,distance))*(1. if chain else .35+.65*smoothstep(.016,.09,spread))
	var lift:=Vector3((b.z-a.z)*.052,minf(100.,a.distance_to(b)*.145),(a.x-b.x)*.052)
	var steps:=9 if distance>2600. else 15
	var glint:float=fposmod(g.time*.59,1.) if g.host.hud_shake else -1.
	var prev:=a
	for i in range(1,steps+1):
		var t:=float(i)/steps
		var p:=_bead(a,b,lift,t)
		var depth:float=g.cam.position.distance_to(p)
		var alpha:=gain*smoothstep(64.,180.,depth)
		var w:=clampf(depth*.00084,.26,3.1)
		if chain:
			var trail:=smoothstep(travel-.37,travel,t)*(1.-smoothstep(travel,travel+.045,t))
			var energy:=trail if g.host.hud_shake else .29 if travel>0. else 0.
			var ahead:=smoothstep(travel-.16,travel,t)
			g.fx._line(0,prev,p,w*(3.9+energy*4.),w*3.9,Color(GOLD,alpha*(.12*ahead+.56*energy)),2.1)
			g.fx._line(0,prev,p,w*(1.13+energy*1.9),w,Color(IVORY,alpha*(.48*ahead+.5*energy)),1.8+energy*2.)
		else:
			var spark:float=(1.-smoothstep(0.,.175,absf(t-glint)))*room
			g.fx._line(0,prev,p,w*4.8,w*4.8,Color(JADE,alpha*(.21+spark*.17)),1.65)
			g.fx._line(0,prev,p,w*1.19,w*1.19,Color(SILK,alpha*(.64+spark*.31)),1.68+spark)
		prev=p
	if chain and travel>0. and g.host.hud_shake:
		var orb:=_bead(a,b,lift,travel)
		var size:=clampf(g.cam.position.distance_to(orb)*.001,.17,3.6)
		var alpha:=gain*smoothstep(0.,.12,travel)
		g.fx._sprite(1,orb,size*49.,Color(GOLD,alpha*.73),0.,1.)
		g.fx._sprite(1,orb,size*35.,Color(IVORY,alpha),3.,0.,1.,.31)
	elif not chain and room>.01:
		var seal:=_bead(a,b,lift,.5)
		var size:=clampf(g.cam.position.distance_to(seal)*.006,2.,23.)
		g.fx._sprite(1,seal,size,Color(IVORY,gain*room*.72),3.,1.,1.75,-.14)
		if glint>=0.:
			var p:=_bead(a,b,lift,glint)
			g.fx._sprite(1,p,size*2.,Color(SILK,.52*gain*room),3.,0.,1.,.5)

static func display(g,r):
	r.wave.visible=not r.pulse.is_empty() and not g.cut and not r.complete
	if r.wave.visible:
		var p=r.pulse
		r.wave.position=Vector3(p.site.pos.x,p.y,p.site.pos.z)
		r.wave.material_override.set_shader_parameter("phase",clampf(1.-p.time/p.duration,0.,1.))
		r.wave.material_override.set_shader_parameter("inside_band",clampf((118.-absf(g.pos.y-p.y))/12.,0.,1.))
	if g.cut: return
	for line in r.fuses:
		_cord(g,line.origin,g.aim(line.unit),clampf(1.-line.unit.fuse_left/line.span,0.,1.))
	var u=g.target
	if not u or not u.alive or u.offline or r.complete: return
	if u.kind in ["CORE","RELAY"]:
		for post in r.children_of(g,u): _cord(g,g.aim(u),g.aim(post),-1.)
	elif u.owner_ and u.owner_.alive: _cord(g,g.aim(u.owner_),g.aim(u),-1.)
