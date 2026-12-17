extends RefCounted
## Short-lived overlaid armour, shared by flight leaders and the fortress
## mounts. Their native model materials and persistent dials remain intact.
const CAP:=96
const PLATE=preload("res://contacts/aegis.gdshader")
var batch:MultiMeshInstance3D
var plates:MultiMesh
var used:=0
# The dummy renderer cannot read back MultiMesh buffers. Retain the lead
# tile's actual submission to verify layout without a GPU synchronization.
var lead_pose:=Transform3D.IDENTITY
var lead_ink:=Color()
var age:=0.
var reduced:=false
var camera:Camera3D
var forward:=Vector3.FORWARD
var along:=Vector3.RIGHT
var up:=Vector3.UP
var origin:=Vector3.ZERO
var normal:=Vector3.BACK
var steel:=Color("25cdff").srgb_to_linear()
var ice:=Color("8bffff").srgb_to_linear()
var rose:=Color("ff489d").srgb_to_linear()
var gilt:=Color("ffdb73").srgb_to_linear()
var fragments=preload("res://contacts/aegis_debris.gd").new()
var chime=preload("res://contacts/aegis_chime.gd").new()

func setup(g):
	plates=MultiMesh.new()
	plates.transform_format=MultiMesh.TRANSFORM_3D
	plates.use_custom_data=true
	plates.instance_count=CAP
	plates.visible_instance_count=0
	var mat:=ShaderMaterial.new()
	mat.shader=PLATE
	mat.render_priority=5
	var sheet:=QuadMesh.new()
	sheet.size=Vector2(2.,2.)
	sheet.material=mat
	plates.mesh=sheet
	plates.custom_aabb=AABB(Vector3.ONE*(-65000.),Vector3.ONE*130000.)
	batch=MultiMeshInstance3D.new()
	batch.name="PostureShell"
	batch.multimesh=plates
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.hide()
	g.fx.add_child(batch)
	camera=g.cam

static func magic(u)->bool:
	return u.kind=="GATE" or (u.kind=="SEAL" and u.site>0)

func touch(g,u,covered:bool,spell:bool,own:bool,where,heavy:bool):
	var t:float=g.duo.simulation_time
	var broken:bool=covered and u.guard<=0.
	if own and covered:
		u.aegis_at=t
		if broken and u.hp>0.:chime.request(g,u,false,magic(u))
	if u.hp>0. and not u.retreat:
		fragments.hit(g,u,t,magic(u)==covered,covered,spell,own,broken,where,heavy)

func reform(g,u):
	u.aegis_restore=g.duo.simulation_time
	if u==g.target and u.kind=="CROWN" and u.site==0:
		chime.request(g,u,true,magic(u))

func clear():
	if batch and batch.visible:batch.hide()
	if used:plates.visible_instance_count=0
	used=0
	fragments.clear()
	chime.clear()

func update(g):
	if not batch:return
	if g.cut or g.down or g.phase_done or g.mission!=0 or g.bastion.regroup or g.drill.waiting or g.air.pending:
		clear()
		return
	age=g.duo.simulation_time
	reduced=not g.host.hud_shake
	forward=-camera.basis.z
	used=0
	chime.play(g)
	fragments.draw(g,age,forward,reduced)
	if g.target and g.target.armor>0.:_visit(g,g.target,true)
	for u in g.enemies:
		if u.armor>0. and u!=g.target:_visit(g,u,false)
	plates.visible_instance_count=used
	batch.visible=used>0

func _hoop(fx,r:float,n:int,phase:float,span:float,tint:Color,width:float,alpha:float):
	var c:=Color(tint,alpha)
	var p:Vector3=origin+(along*cos(phase)+up*sin(phase))*r
	for i in n:
		var t:=phase+(i+span)*TAU/n
		if span!=1.:
			var a:=phase+i*TAU/n
			p=origin+(along*cos(a)+up*sin(a))*r
		var q:=origin+(along*cos(t)+up*sin(t))*r
		fx._line(0,p,q,width,width,c,2.)
		p=q

func _visit(g,u,chosen:bool):
	if not u.alive or u.retreat or u.offline:return
	var open:bool=u.guard<=0. and u.armor_time>0.
	var hit:float=9.-u.armor_time if open else age-u.aegis_at
	var restore:float=age-u.aegis_restore
	var reforming:bool=not open and restore>=0. and restore<.64 and restore<hit
	if not reforming and (hit<0. or hit>(.93 if open else .49)):return
	var paper:=magic(u)
	var n:=10 if paper else 12
	if used+n>CAP:return
	var pos:Vector3=g.aim(u)
	var r:float=u.radius
	normal=camera.position-pos
	var depth:float=-normal.dot(forward)
	if depth<maxf(40.,1.5*r) or depth>5300.:return
	normal=normal.normalized()
	if -normal.dot(forward)<.23:return
	along=camera.basis.y.cross(normal).normalized()
	up=normal.cross(along)
	var hue:=rose if paper else steel
	var lit:=gilt if paper else ice
	var d:=clampf(depth*.034,r*1.16,r*2.72)
	var fade:=smoothstep(1.6,4.6,depth/r)*(1.-smoothstep(3250.,5300.,depth))*(1. if chosen else .69)
	var power:=smoothstep(0.,.11,restore)*(1.-smoothstep(.33,.64,restore)) if reforming else 1.-smoothstep(.16,.93,hit) if open else .83*(1.-smoothstep(.084,.49,hit))
	var gain:=power*fade*(.69 if reduced else 1.)
	if gain<.014:return
	var k:=clampf(hit/.93,0.,1.) if open else 0.
	var split:=0. if reduced else k*(2.-k)
	var radius:=d*(1.+.69*(1.-smoothstep(0.,.4,restore)) if reforming else 1.+.76*split if open else 1.+.06*(1.-smoothstep(0.,.16,hit)))
	origin=pos+normal*(.36*d)
	var phase:float=.15 if reduced else (.77 if paper else -.46)*age+u.slot*.54
	var width:=d*.031
	var sheet:=gain*(1.-smoothstep(0.,.6,split))
	var fx=g.fx
	if sheet>.008:
		_hoop(fx,radius*.92,48,phase,1.,hue,width*2.4,.49*sheet)
		_hoop(fx,radius*.92,48,phase,1.,lit,width*.62,.98*sheet)
		if paper:
			_hoop(fx,radius*.97,5,phase,2.,lit,width*.69,.76*sheet)
			_hoop(fx,radius*1.18,48,-phase,1.,hue,width*.91,.74*sheet)
		else:
			_hoop(fx,radius*1.23,24,-phase,.73,lit,width,.76*sheet)
			_hoop(fx,radius*.81,12,phase,.83,hue,width,.6*sheet)
	if open and not reduced:
		var impulse:=gain*(1.-smoothstep(.05,.42,hit))
		if impulse>.01:
			_hoop(fx,d*(.91+2.02*split),64,phase,1.,hue,width*3.1,.62*impulse)
			_hoop(fx,d*(.92+2.*split),64,phase,1.,lit,width*.8,impulse)
	for i in n:
		var seed_:float=31.71*i+u.slot*1.41
		var swing:=sin(seed_)
		var delta:=cos(seed_*2.47)
		var t:=TAU*i/n+phase+split*.31*swing
		var radial:=along*cos(t)+up*sin(t)
		var tangent:=normal.cross(radial)
		var reach:=radius*(1.03+split*(.53+.43*delta))
		var z:=d*(.22*sin(2.*t-phase)+split*swing*1.37)
		var a:=origin+radial*reach+normal*z
		a.y-=d*k*split*1.35
		var fold:=(.27 if paper else -.4)+split*(swing*4.9+2.)
		var vx:=tangent.rotated(radial,fold*.83)
		var vy:=(radial.rotated(tangent,fold)+vx*(.26 if paper else 0.)).normalized()
		vx*=d*(.108 if paper else .288)*(1.-.39*split)
		vy*=d*(.296 if paper else .156)*(1.-.23*split)
		var alpha:=gain*(.87+.11*cos(seed_))
		var pose:=Transform3D(Basis(vx,vy,normal),a)
		var ink:=Color(float(paper),alpha,0.,0.)
		if used==0:
			lead_pose=pose
			lead_ink=ink
		plates.set_instance_transform(used,pose)
		plates.set_instance_custom_data(used,ink)
		used+=1
		var q:=a+vy+vx
		fx._line(0,a+vy-vx,q,width*.82,width*.82,Color(lit,alpha),2.28)
		fx._sprite(1,a,d*(.32 if paper else .29),Color(hue,.44*alpha),0.,1.)
		if i%2==0:fx._sprite(1,q,d*.15,Color(lit,alpha),3.,1.3,1.,t,2.)
		if split>.02:
			var p:=origin+(along*cos(t+.18)+up*sin(t+.18))*d*(1.+split*(2.35+delta))+normal*z*.84
			p.y-=d*k*k
			fx._line(0,p,p-radial*d*.27*(1.-k),width*1.3,width*.13,Color(lit,alpha),2.)
			fx._sprite(1,p,d*.089,Color(hue,alpha),3.,1.3,1.,-t,2.3)
