extends Node3D
## Enemy fairy. The caller owns the contact's -Z flight frame. The internal
## metre-scale rig sits on a separate pivot so deployment never moves aim.
const FILES:=["res://assets/units/wing_red.glb","res://assets/units/wing_gold.glb"]
const INK=preload("res://shade/avatar_ink.gdshader")
const SEAL=preload("res://shade/avatar_seal.gdshader")
const WING=preload("res://shade/avatar_wing.gdshader")
const TRAIL=preload("res://shade/avatar_ribbon.gdshader")
const SPAN:=32./1.8
const LIFE:=.83
static var panels:={}
var index:=0
var stage:=Node3D.new()
var body:=Node3D.new()
var rig:Skeleton3D
var frame:=Transform3D.IDENTITY
var bones:={}
var defaults:={}
var neutral:={}
var morphs:=[]
var skirts:=[]
var wisps:=[]
var wings:Array[MeshInstance3D]=[]
var dye:Array[ShaderMaterial]=[]
var crest:MeshInstance3D
var palm:MeshInstance3D
var trail:=MeshInstance3D.new()
var clock:=.0
var lean:=.0
var focus:=.0
var _open:=.0
var _path:Array[Transform3D]=[]
var _times:Array[float]=[]

func _shader(source:Shader)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=source
	mat.set_shader_parameter("amber",index==1)
	if source!=TRAIL:dye.append(mat)
	return mat

func _piece(label:String,shape:Mesh,material:Material)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.mesh=shape
	part.material_override=material
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(part)
	return part

func build(id:int):
	if stage.get_parent():return
	index=clampi(id,0,1)
	stage.name="Unfold"
	body.name="Fairy"
	add_child(stage)
	stage.add_child(body)
	_import()
	var membrane:=_shader(WING)
	for side in [-1.,1.]:
		for row in 2+index:
			var part:=_piece("Wing"+str(wings.size()),_wing(index,row,side),membrane)
			part.position=Vector3(side*.071,.34-row*.094,.105)
			wings.append(part)
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*2.
	var mark:=_shader(SEAL)
	crest=_piece("Crest",quad,mark)
	crest.position=Vector3(.0,.10,.68)
	var cast:=_shader(SEAL)
	cast.set_shader_parameter("layer",1)
	palm=_piece("Cast",quad,cast)
	trail.name="Wake"
	trail.mesh=ImmediateMesh.new()
	trail.material_override=_shader(TRAIL)
	trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	pose(.0,.0,.0,1.)

func _import():
	var source:=load(FILES[index]) as PackedScene
	if not source:return
	var model:=source.instantiate()
	body.add_child(model)
	rig=model.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
	var n:Node3D=rig
	while n!=body:
		frame=n.transform*frame
		n=n.get_parent() as Node3D
	for i in rig.get_bone_count():
		var key:=rig.get_bone_name(i)
		var rest:=rig.get_bone_rest(i)
		var world:=frame*rig.get_bone_global_rest(i)
		bones[key]=i
		defaults[key]=rest.basis.orthonormalized()
		neutral[key]=world.basis.orthonormalized()
		if key.to_lower().contains("skirt"):skirts.append([key,world.origin])
		elif key.to_lower().contains("hair") or key.to_lower().contains("ribbon"):wisps.append([key,world.origin])
	var paints:={}
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.custom_aabb=AABB(Vector3(-1.6,-1.5,-1.6),Vector3(3.2,3.,3.2))
		for surface in part.mesh.get_surface_count():
			var base:=part.mesh.surface_get_material(surface) as StandardMaterial3D
			if not base:continue
			if not paints.has(base):
				var mat:=_shader(INK)
				var key:=base.resource_name.to_lower()
				if base.albedo_texture:mat.set_shader_parameter("atlas",base.albedo_texture)
				mat.set_shader_parameter("tint",base.albedo_color.srgb_to_linear())
				mat.set_shader_parameter("dress",key.contains("cloth"))
				mat.set_shader_parameter("hair",key.contains("hair"))
				mat.set_shader_parameter("skin",key.contains("face") or key.contains("skin"))
				mat.set_shader_parameter("lining",key.contains("mouth"))
				paints[base]=mat
			part.set_surface_override_material(surface,paints[base])
		for i in part.get_blend_shape_count():
			var key:=String(part.mesh.get_blend_shape_name(i)).to_lower()
			if key in ["blink","voice","focus"]:morphs.append([part,i,key])

# Open at the roots, striated glass towards the tips. The red morph has
# scalloped broad petals, the amber morph has three long tapered facets.
static func _wing(id:int,row:int,s:float)->ArrayMesh:
	var key:=id*10+row*2+int(s>0.)
	if panels.has(key):return panels[key]
	var k:=SurfaceTool.new()
	k.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS:=32
	const STRIPS:=6
	for i in STEPS+1:
		var x:=float(i)/STEPS
		var bow:=sin(x*PI)
		var radius:=pow(maxf(.0,bow),.68 if id else .56)
		for j in STRIPS+1:
			var y:=float(j)/STRIPS
			var v:=2.*y-1.
			var p:=Vector3.ZERO
			if id==0:
				var rim:=1.+.08*sin(x*9.*PI)*x
				var half:=radius*rim*(.287 if row==0 else .21)
				p.x=x*(1.02 if row==0 else .78)-(.13 if row==0 else -.068)*bow*v
				p.y=x*(.70 if row==0 else -.59)+half*v
			else:
				p.x=x*[1.12,1.15,.82][row]-[.103,.0,-.055][row]*bow*v
				p.y=x*[.70,.027,-.53][row]+v*radius*[.162,.144,.10][row]+.089*bow
			p.x*=s
			p.z=.21*x+.16*bow*(1.-v*v)
			k.set_uv(Vector2(x,y))
			k.add_vertex(p)
			if i and j:
				var a:=i*(STRIPS+1)+j
				for vert in [a-STRIPS-2,a-1,a,a-STRIPS-2,a,a-STRIPS-1]:k.add_index(vert)
	panels[key]=k.commit()
	return panels[key]

func _twist(key:String,x:float,y:float,z:float):
	if not bones.has(key):return
	var rest:Basis=neutral[key]
	var delta:=Basis.from_euler(Vector3(x,y,z))
	var turn:Basis=defaults[key]*rest.transposed()*delta*rest
	rig.set_bone_pose_rotation(bones[key],turn.get_rotation_quaternion())

# Solve the chain in the parent frame to support different bind rotations.
func _aim(key:String,child:String,direction:Vector3):
	if not bones.has(key) or not bones.has(child):return
	var i:int=bones[key]
	var parent:Basis=frame.basis*rig.get_bone_global_pose(rig.get_bone_parent(i)).basis
	var local:=parent.orthonormalized().transposed()*direction.normalized()
	var rest:Basis=defaults[key]
	var axis:Vector3=rest*rig.get_bone_rest(bones[child]).origin.normalized()
	var target:=Quaternion(axis.normalized(),local.normalized())*rest.get_rotation_quaternion()
	rig.set_bone_pose_rotation(i,target.normalized())

func _articulate(t:float,beat:float):
	if not rig:return
	var shift:=sin(t*2.1+index)
	var fire:=smoothstep(.13,.91,focus)
	_twist("spine",-.08+.095*fire,.12*shift-.25*fire,-.10*lean)
	_twist("chest",.046*beat,-.11*fire+.03*shift,.054*lean)
	_twist("head",.12-.055*shift,.32*fire-.14*shift-.16*lean,.04*beat+.23*lean)
	for side in ["left","right"]:
		var limb:String=side+"UpperArm"
		var p:=frame*rig.get_bone_global_rest(bones[limb])
		var s:=signf(p.origin.x)
		var lead:bool=side==("right" if index==0 else "left")
		var release:=fire if lead else .0
		var arc:=sin(t*2.68+.75*s)
		var upper:=Vector3(s*(.65+.18*arc),-.67+.17*beat,.24+.24*arc)
		var fore:=Vector3(s*.66,-.42+.27*arc,-.55-.12*beat)
		upper=upper.lerp(Vector3(.56*s,.05+.21*beat,-.91),release)
		fore=fore.lerp(Vector3(.095*s,.13+.11*arc,-1.),release)
		if not lead:
			upper.y+=.54*fire
			fore.y+=.37*fire
		_aim(limb,side+"LowerArm",upper)
		_aim(side+"LowerArm",side+"Hand",fore)
		_twist(side+"Hand",-.24*release,.15*s,.18*s*(1.-fire))
		var pull:=.5+.5*sin(t*2.45+s*.94)
		var kick:=.24*pull+.34*fire
		var raised:=s>0. if index else s<0.
		_aim(side+"UpperLeg",side+"LowerLeg",Vector3(-.065*s+.16*lean,-1.,-.11-kick if raised else .13+.11*arc))
		_aim(side+"LowerLeg",side+"Foot",Vector3(-s*.16+.23*lean,-.92,.18+.11*pull if raised else .64+kick))
		_twist(side+"Foot",.46+.13*beat,.11*s,.05*s)
	for i in skirts.size():
		var panel=skirts[i]
		var at:Vector3=panel[1]
		var lift:=sin(t*6.-at.x*6.-at.z*5.)
		_twist(panel[0],-.048-.031*beat-.06*focus,.019*lift,.053*lift+.04*lean)
	for w in wisps:
		var at:Vector3=w[1]
		_twist(w[0],-.041+.034*sin(6.1*t+3.*at.y),.0,.045*lean+.022*sin(5.*t+6.*at.x))
	var blink:=1.-smoothstep(.018,.121,absf(fposmod(t+.67*index,3.92)-2.54))
	var face:={"blink":blink,"focus":.55*fire*(1.-blink),"voice":fire*(.21+.08*beat)}
	for m in morphs:m[0].set_blend_shape_value(m[1],face[m[2]])

func hand()->Vector3:
	return stage.transform*palm.position

func pose(dt:float,bank:float,attack:float,open:float):
	var fresh:=_open<=.001
	_open=clampf(open,.0,1.)
	stage.visible=_open>.001
	if not stage.visible:
		_clear()
		return
	var h:=maxf(.0,dt)
	clock+=h
	lean=lerpf(lean,clampf(bank,-1.,1.),1. if fresh else 1.-exp(-11.*h))
	focus=lerpf(focus,clampf(attack,.0,1.),1. if fresh else 1.-exp(-16.*h))
	var t:=clock+.53*index
	var beat:=sin(3.2*t+.17*sin(2.2*t))
	var flare:=smoothstep(.1,.88,focus)
	stage.scale=Vector3.ONE*(SPAN*_open)
	stage.rotation=Vector3(.0,.0,.22*lean)
	stage.position=Vector3(.0,(.055*beat-.041*flare)*SPAN*_open,.0)
	body.rotation=Vector3(-.135+.086*flare+.042*beat,.077*sin(1.67*t),.075*lean)
	_articulate(t,beat)
	for i in wings.size():
		var side:=-1. if i<wings.size()/2 else 1.
		var row:=i%(2+index)
		var phase:=t*(8.7 if index else 6.9)+.24*row+.31*beat+.27*lean*side
		wings[i].rotation=Vector3(.09*sin(phase),-side*(.31+(.47-.19*flare)*sin(phase)),side*(.085*beat+.11*flare-.018*row))
	crest.scale=Vector3.ONE*(.78+.16*flare+.036*beat)
	crest.rotation.z=t*(.27 if index else -.32)
	var emitter:="rightHand" if index==0 else "leftHand"
	if rig and bones.has(emitter):
		palm.position=body.transform*frame*rig.get_bone_global_pose(bones[emitter]).origin+Vector3.FORWARD*.15
	palm.visible=focus>.03
	palm.scale=Vector3.ONE*(.096+.19*flare)
	palm.rotation.z=-t*1.36
	for m in dye:m.set_shader_parameter("cue",Vector2(t,focus))
	_trace()

func _clear():
	_path.clear()
	_times.clear()
	trail.mesh.clear_surfaces()

func _trace():
	var now:=global_transform if is_inside_tree() else transform
	if _path and now.origin.distance_squared_to(_path[-1].origin)>180.*180.:_clear()
	while _times and clock-_times.front()>LIFE:
		_times.pop_front()
		_path.pop_front()
	if not _path or clock-_times[-1]>.036:
		_path.append(now*stage.transform)
		_times.append(clock)
	var mesh:=trail.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if _path.size()<2:return
	var local:=now.affine_inverse()
	# Keep the newest edge on the moving wings between samples.
	var interpolate:=_times[-1]<clock
	var distance:=now.origin.distance_to(_path[0].origin)
	if distance<2.:return
	trail.material_override.set_shader_parameter("intensity",_open*minf(1.,distance/29.))
	for side in [-1.,1.]:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _path.size()+int(interpolate):
			var q:=stage.transform if i==_path.size() else local*_path[i]
			var sample_time:=clock if i==_path.size() else _times[i]
			var age:float=(clock-sample_time)/LIFE
			var start:=q*Vector3(side*.67,.24+.14*sin(sample_time*5.7),.34)
			for s in [-1.,1.]:
				mesh.surface_set_uv(Vector2(s,age))
				mesh.surface_add_vertex(start+q.basis.y*(.18*s))
		mesh.surface_end()
