extends Node3D

signal erupted(p:Vector3,radius:float)

const HOT = Color(1.0,.48,.09)
const SKY = Color(.24,.93,1)
const PINK = Color(1,.12,.42)
const GOLD = Color(1,.8,.23)

# The same emitter recipes, palettes and age curves as the original flight.
# World-space motion is independent of the lens, pause and photo mode.
const FIRE = [Color("ff2408"),Color("fa4a10"),Color("ff9c13"),Color("ffbc47"),Color("ffde91")]
const SOOT = [Color("3d3641"),Color("252337"),Color("6c6061"),Color("433645"),Color("373441")]
const BATCHES = [
	preload("res://vfx/trace.gdshader"),preload("res://vfx/light.gdshader"),
	preload("res://vfx/vapour.gdshader"),preload("res://vfx/wake.gdshader")
]
const CAPACITY = [3900,3300,3000,3400]
const PRIORITY = [7,9,6,5]
const STREAM_LIMIT = 2850
enum { FLASH, RING, STAR, CINDER, FIREBALL, SMOKE, FRAGMENT, VAPOUR }
class Particle:
	var p: Vector3
	var v: Vector3
	var span := Vector3.ZERO
	var age := 0.
	var life: float
	var size: float
	var tint: Color
	var kind: int
	var spin: float
	var angle: float

var streams: Array[Particle] = []
var pool: Array[MultiMesh] = []
var amount = [0,0,0,0]
var materials = {}
var counter = 0
var _clock := 0.
var _last_flash := -1.
var _last_point := Vector3.ZERO
var _lamps: Array[OmniLight3D] = []
var _lifetimes := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _plume: Particle
var _shaders: Array[ShaderMaterial] = []

func _ready():
	_rng.seed=393
	# Two short-range lights are sufficient for bounce off nearby airframes.
	# Avoid new lights, shadow maps or shader permutations during the sortie.
	for i in 2:
		var lamp:=OmniLight3D.new()
		lamp.shadow_enabled=false
		lamp.light_color=Color("ff8b42")
		lamp.visible=false
		add_child(lamp)
		_lamps.append(lamp)
	for i in BATCHES.size():
		var inst := MultiMeshInstance3D.new()
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.instance_count = CAPACITY[i]
		m.visible_instance_count = 0
		var mat := ShaderMaterial.new()
		mat.shader=BATCHES[i]
		mat.render_priority=PRIORITY[i]
		var quad := QuadMesh.new()
		quad.size=Vector2(2.,2.)
		quad.material=mat
		m.mesh=quad
		# The projected quads and clipped tips can extend beyond their
		# midpoint bounds. Avoid a CPU bounds rebuild for every upload.
		m.custom_aabb=AABB(Vector3.ONE*(-65000.),Vector3.ONE*130000.)
		inst.multimesh=m
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		pool.append(m)
		_shaders.append(mat)

func _write(i:int,p:Vector3,x:float,y:float,energy:float,c:Color,data:Color)->void:
	var n:int=amount[i]
	if n>=CAPACITY[i] or c.a<.003:return
	amount[i]=n+1
	var m:=pool[i]
	m.set_instance_transform(n,Transform3D(Basis.from_scale(Vector3(x,y,energy)),p))
	m.set_instance_color(n,c)
	m.set_instance_custom_data(n,data)

func _sprite(i:int,p:Vector3,r:float,c:Color,style:float,minimum:float,ratio:=1.,angle:=0.,energy:=1.)->void:
	if r<.0001:return
	_write(i,p,r,r*ratio,energy,c,Color(style,minimum,angle,p.x*.03+p.z*.001))

func _line(i:int,a:Vector3,b:Vector3,r:float,end:float,c:Color,gain:float)->void:
	var d:=b-a
	if d.length_squared()<.00001:return
	_write(i,(a+b)*.5,maxf(.001,r),maxf(.001,end),gain,c,Color(d.x,d.y,d.z,0.))

func put(i:int,p:Vector3,b:Basis,c:Color):
	if i==0:
		_line(0,p-b.z*.5,p+b.z*.5,b.x.length(),b.y.length(),c,1.)
	else:
		_sprite(i,p,b.x.length(),c,2. if i==2 else 0.,1.)

func orb(p,r,c,i=1):
	var style:=0.
	if i==2:style=2.
	elif r>33. and c.a<.41:style=5.
	elif c.a>.55 and r<6.:style=1.
	_sprite(i,p,r,c,style,2.35 if i==1 else 1.)

func streak(a:Vector3,b:Vector3,r:float,c:Color):
	# A guided projectile supplies its exhaust point immediately before
	# its luminous segment. Capture the segment only if it contains that
	# point. No nearest-neighbour joins across other projectiles.
	if _plume!=null:
		var d:=b-a
		if d.length_squared()>.01 and d.length_squared()<30000.:
			var offset:=_plume.p-a
			var t:=offset.dot(d)/d.length_squared()
			if t>=0. and t<=1. and (offset-d*t).length_squared()<.04:
				_plume.span=d
				_plume.p=(a+b)*.5
				_sprite(1,b,r*5.6,Color(1.,.48,.107,.59),0.,3.,1.,0.,1.5)
		_plume=null
	if c.r>.86 and c.g>.86 and c.b>.86 and c.a<.71:
		_line(3,a,b,r*1.53,r*1.53,c,1.)
	else:
		_line(0,a,b,r,r,c,2.38 if r<2. else 1.55)

func _emit(p:Vector3,v:Vector3,r:float,c:Color,life:float,kind:int,spin:=0.)->Particle:
	if streams.size()>=STREAM_LIMIT or life<=0.:return null
	var f:=Particle.new()
	f.p=p
	f.v=v
	f.life=life
	f.size=r
	f.tint=c
	f.kind=kind
	f.spin=spin
	f.angle=_rng.randf()*TAU
	streams.append(f)
	return f

func _dir()->Vector3:
	var theta:=_rng.randf()*TAU
	var y:=2.*_rng.randf()-1.
	var w:=sqrt(maxf(.0,1.-y*y))
	return Vector3(w*cos(theta),y,w*sin(theta))

func burst(p:Vector3,r:float):
	if r<=0. or streams.size()>STREAM_LIMIT-4:return
	erupted.emit(p,r)
	var echo:=_clock-_last_flash<.285 and p.distance_squared_to(_last_point)<r*r*7.
	if not echo:
		_last_point=p
		_last_flash=_clock
		if _lamps.size()==2:
			var idx:=0 if _lifetimes.x<_lifetimes.y else 1
			var lamp:=_lamps[idx]
			lamp.position=p
			lamp.omni_range=clampf(r*4.2,32.,385.)
			lamp.omni_attenuation=.62
			lamp.visible=true
			_lifetimes[idx]=.42
	var small:=r<=14. or echo
	var h:=11 if small else 23
	if streams.size()>1070 or echo:h=7
	_emit(p,Vector3.ZERO,r*6.8,Color(1.,.18,.018,.21 if echo else .76),.47,FLASH)
	if not echo:
		_emit(p,Vector3.ZERO,r*4.39,Color(1.,.48,.18,.59),.63,RING)
		_emit(p,Vector3.ZERO,r*10.41,Color(1.,.88,.62,.84),.39,STAR)
	for j in h:
		var v:=_dir()*r*_rng.randf_range(.47,2.04)
		var at:=p+v*.33
		var fire:Color=FIRE[_rng.randi()%FIRE.size()].srgb_to_linear()
		var soot:Color=SOOT[_rng.randi()%SOOT.size()].srgb_to_linear()
		_emit(at,v,r*_rng.randf_range(.66,1.25),Color(fire,.39 if echo else .67),_rng.randf_range(.47,1.28),FIREBALL,_rng.randf_range(-1.,1.))
		_emit(at,v*.49+Vector3.UP*8.,r*_rng.randf_range(.78,1.46),Color(soot,.69 if echo else .87),_rng.randf_range(1.66,4.06),SMOKE,_rng.randf_range(-.42,.42))
	for j in h*2:
		var fire:Color=FIRE[_rng.randi()%FIRE.size()].srgb_to_linear()
		_emit(p,_dir()*r*_rng.randf_range(1.95,7.91),_rng.randf_range(.46,2.46)*sqrt(r/26.),fire,_rng.randf_range(.47,1.43),CINDER)
	for j in (4 if small else 12):
		var v:=_dir()*r*_rng.randf_range(1.4,4.9)+Vector3.UP*r*.7
		_emit(p,v,r*_rng.randf_range(.045,.135),Color(.045,.03,.039) if j%3 else Color(.19,.2,.28),_rng.randf_range(1.04,2.24),FRAGMENT,_rng.randf_range(4.,16.))

func trail(p,v,r,c,duration):
	var puff:=_emit(p,v,r,c,duration,VAPOUR,_rng.randf_range(-.79,.79))
	if puff==null:return
	if c.b>.82 and duration>.72 and v.y>0.:
		_plume=puff
	elif v.length_squared()>48. and duration<.7:
		puff.span=v*.95
	elif c.r>.95 and c.g<.8 and duration<.4:
		_emit(p,v,r*1.81,c,.17,FLASH)

func begin():
	amount.fill(0)
	_plume=null
	counter+=1

func finish(dt):
	var step:float=maxf(0.,dt)
	_clock+=step
	_shaders[1].set_shader_parameter("moment",_clock)
	_shaders[2].set_shader_parameter("moment",_clock)
	for i in _lamps.size():
		if _lifetimes[i]<=.0:continue
		_lifetimes[i]=maxf(.0,_lifetimes[i]-step)
		var brightness:=_lifetimes[i]/.42
		_lamps[i].light_energy=brightness*brightness*9.
		_lamps[i].visible=brightness>.01
	var drag:=exp(-step*1.21)
	var air:=exp(-step*.71)
	var count:=0
	for f in streams:
		f.age+=step
		if f.age>=f.life:continue
		streams[count]=f
		count+=1
		var k:=f.age/f.life
		var t:=1.-k
		if f.kind==CINDER or f.kind==FIREBALL:
			f.v*=drag
			if f.kind==CINDER:f.v.y-=34.*step
		elif f.kind==FRAGMENT:
			f.v*=air
			f.v.y-=40.*step
		f.p+=f.v*step
		var r:=f.size
		var c:=f.tint
		c.a*=t
		match f.kind:
			CINDER:
				_line(0,f.p,f.p-f.v*.116,r,.082,c,4.)
				_sprite(1,f.p,r*3.72,Color(c,.68*c.a),0.,2.67)
			FRAGMENT:
				var angle:=f.angle+f.spin*f.age
				_sprite(2,f.p,r,Color(c,.98*(1.-smoothstep(.55,1.,k))),12.,.8,.15+.56*absf(cos(angle)),angle*.65)
				if k<.48:_line(0,f.p,f.p-f.v*.063,r*.31,.055,Color(1.,.22,.027,1.-k/.48),2.9)
			FIREBALL:
				var radius:=r*(.5+1.36*k)
				_sprite(1,f.p,radius*1.31,c,11.,3.,1.,f.angle+f.spin*k,1.49)
				_sprite(1,f.p,radius*.66,Color(1.,.32,.044,c.a*c.a*.66),0.,2.,1.,0.,1.35)
			SMOKE:
				c.a*=smoothstep(.0,.123,k)
				_sprite(2,f.p,r*(.63+k*1.51),c,2.,2.,1.,f.angle+f.spin*k,1.+.52*t*t*t)
			VAPOUR:
				if f.span.length_squared()>.1:
					c.a*=.78*sqrt(t)
					_line(3,f.p-f.span*.5,f.p+f.span*.5,r*(.89+1.51*k),r*(.79+1.51*k),c,1.)
					c.a*=.22
				_sprite(2,f.p,r*(.56+1.73*sqrt(k)),c,2.,1.,.84,f.angle+f.spin*k)
			RING:
				_sprite(1,f.p,r*smoothstep(.0,1.,k),c,5.,3.)
			STAR:
				_sprite(1,f.p,r*(.69+k),Color(c,t*t),3.,6.,.74,f.angle*.15)
			FLASH:
				_sprite(1,f.p,r*(.79+k),c,0.,4.)
	streams.resize(count)
	for i in BATCHES.size():pool[i].visible_instance_count=amount[i]

func piece(root,pos,size,hex,shape=0,lit=false):
	var obj = MeshInstance3D.new()
	if shape == 0:
		obj.mesh = BoxMesh.new()
	elif shape == 1:
		obj.mesh = CylinderMesh.new()
		obj.mesh.height = 1.0
		obj.mesh.radial_segments = 12
	else:
		obj.mesh = SphereMesh.new()
		obj.mesh.radial_segments = 12
		obj.mesh.rings = 6
	obj.position = pos
	obj.scale = size
	var key = hex+str(lit)
	if not materials.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = .48
		m.metallic = .32
		if lit:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(hex)
			m.emission_energy_multiplier = 2
		materials[key] = m
	obj.material_override = materials[key]
	root.add_child(obj)
	return obj

func prop(kind:String):
	const Ground = preload("res://ground/models.gd")
	if Ground.MESHES.has(kind): return Ground.make(kind)
	if kind in ["CARRIER","CRUISER"]: return preload("res://navy/fleet.gd").make(kind)
	if kind=="FORTRESS": return preload("res://scenery/fortress.gd").build()
	var n = Node3D.new()
	if kind=="GATE":
		piece(n,Vector3.ZERO,Vector3(85,85,85),"ef528b",2,true)
		for j in 5:
			var halo = MeshInstance3D.new()
			var torus = TorusMesh.new()
			torus.inner_radius = 82+j*98
			torus.outer_radius = 89+j*98
			torus.material = materials["ef528btrue"]
			halo.mesh = torus
			halo.rotation.x = PI*.5
			n.add_child(halo)
		for i in 16:
			var angle = i*PI/8
			piece(n,Vector3(sin(angle),cos(angle),0)*400,Vector3(37,98,6),"fff5b2",0,true).rotation.z = -angle
	# Side seals are already part of the native fortress mesh. The unit
	# transform here is its independent HUD and hit-test anchor.
	return n
