extends RefCounted
## Flight-only coating state. Rest coordinates and the linear, mipmapped
## stain come from airwear-skin (seed 131775). R soot, G exposed metal,
## B signed relief, A heat. No image generation in the flight loop.
const STAIN := preload("res://hangar/airwear_stain.res")
const Wake := preload("res://hangar/airwear_wake.gd")
const STATIONS := [
	[Vector3(0,.44,4.55),Vector3(2.85,.49,1.72),Vector3(4.91,.48,3.23)],
	[Vector3(0,.76,3.97),Vector3(2.59,.19,1.23),Vector3(4.55,.066,2.82)],
	[Vector3(0,.18,4.41),Vector3(1.91,.36,1.69),Vector3(4.63,.17,3.42)],
	[Vector3(0,.65,1.84),Vector3(2.15,-.138,2.24),Vector3(3.97,-.32,3.94)]
]
const TILT := [.14,-.18,.24,.13,-.32]
const SCALE := [1.,.88,1.,.81]

class Mark:
	var slot:int
	var loss:float
	var at:float
	var wake:Wake
	func _init(where:int,damage:float,when:float):
		slot=where
		loss=damage
		at=when

var marks:Array[Mark]=[]
var materials:Array[ShaderMaterial]=[]
var points:=PackedVector3Array()
var positions:=PackedVector4Array()
var details:=PackedVector4Array()
var _last_hp:=100.
var _radius:=1.
var _dirty:=false
var _cooling:=false

func _init(index:int):
	_radius=SCALE[index]
	positions.resize(5)
	details.resize(5)
	for slot in 5:
		var p:Vector3=STATIONS[index][(slot+1)>>1]
		if slot%2:p.x=-p.x
		if slot:p.z+=-.1 if slot%2 else .14
		points.append(p)

func bind(mat:ShaderMaterial):
	mat.set_shader_parameter("stain_map",STAIN)
	materials.append(mat)
	_dirty=not marks.is_empty()

func _mend(hp:float):
	if hp>_last_hp and _last_hp<100.:
		var ratio:=clampf((100.-hp)/(100.-_last_hp),0.,1.)
		for i in range(marks.size()-1,-1,-1):
			marks[i].loss*=ratio
			if marks[i].loss<=.08:marks.remove_at(i)
		_dirty=true
	_last_hp=hp

## Caller supplies the point on the swept contact segment closest to the
## aircraft. A field hit has no point and lands on the centreline.
func hit(g,loss:float,contact=null):
	if loss<=0.:return
	_mend(g.health+loss)
	_last_hp=g.health
	if g.human or g.duo.recall:return
	var slot:=0
	if contact is Vector3:
		var x:float=g.hero.to_local(contact).x
		if absf(x)>1.15:
			var root:=1 if x<0. else 2
			slot=root
			for m in marks:
				if m.slot==root or m.slot==root+2:
					if m.slot==root:slot+=2
					break
	for m in marks:
		if m.slot==slot:
			loss+=m.loss
			marks.erase(m)
			break
	marks.push_front(Mark.new(slot,loss,g.duo.simulation_time))
	_dirty=true

func save(hp:float)->Array:
	_mend(hp)
	var data:=[]
	for m in marks:data.append([m.slot,m.loss])
	return data

func restore(checkpoint:Dictionary,hp:float):
	marks.clear()
	var data=checkpoint.get("wear")
	_dirty=true
	_last_hp=hp
	if hp>=100. or not data is Array:return
	var used:=0
	for item in data.slice(0,5):
		if not item is Array or item.size()!=2:continue
		if typeof(item[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(item[1]) not in [TYPE_INT,TYPE_FLOAT]:continue
		if not is_finite(item[0]) or item[0]<0 or item[0]>4 or int(item[0])!=item[0]:continue
		var slot:=int(item[0])
		if used & (1<<slot) or not is_finite(item[1]) or item[1]<=0.:continue
		used|=1<<slot
		marks.append(Mark.new(slot,minf(100.,item[1]),-60.))
	_last_hp=float(checkpoint.get("hp",hp))
	_mend(hp)

func _paint(clock:float):
	_cooling=false
	for i in marks.size():
		var m:=marks[i]
		var age:=clock-m.at
		var heat:=.0
		if age>=0. and age<5.:
			heat=exp(-age*1.12)*(.62+.73*smoothstep(3.,29.,m.loss))
			_cooling=true
		var angle:float=TILT[m.slot]
		details[i]=Vector4(smoothstep(0.,7.,m.loss),heat,sin(angle),cos(angle))
		if _dirty:
			var p:=points[m.slot]
			var radius:=minf(1.59,(.43+.18*sqrt(m.loss))*_radius)
			positions[i]=Vector4(p.x,p.y,p.z,1./radius)
	for material in materials:
		if _dirty:
			material.set_shader_parameter("wound_count",marks.size())
			material.set_shader_parameter("wound_pos",positions)
		material.set_shader_parameter("wound_info",details)
	_dirty=false

func source(jet,slot:int)->Vector3:
	var p:=points[slot]
	if jet.index==2 and slot>=3:
		var side:float=signf(p.x)
		for hinge in jet.wings:
			if signf(hinge.position.x)==side:
				# The atlas was authored with the outer wing opened .39 rad.
				p=hinge.transform*((p-hinge.position).rotated(Vector3.UP,-side*.39))
				break
	return jet.global_transform*p

func advance(g):
	_mend(g.health)
	var clock:float=g.duo.simulation_time
	if _dirty or _cooling:_paint(clock)
	if not marks:return
	var render:bool=g.hero.visible and not g.cut and not g.down
	for m in marks:
		var last:bool=m==marks[0] and g.health<34.
		if not render or m.at<0. or clock-m.at>2.56 and not last:
			m.wake=null
			continue
		if not m.wake:m.wake=Wake.new()
		var origin:Vector3=source(g.hero,m.slot)+g.hero.global_basis.y*.13
		m.wake.draw(g,clock,origin,m.slot,m.loss,clock-m.at,last)
