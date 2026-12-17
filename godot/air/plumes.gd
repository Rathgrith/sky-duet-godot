extends MeshInstance3D
## Each row is a circular history at 44 Hz. Only newly emitted samples
## change. A fixed mesh lets the GPU advect and shade all surviving rings.
const LIMIT:=32
const RATE:=44.
const STEP:=1./RATE
const LENGTH:=70
const STRIDE:=(LENGTH+2)*4
const SPECIAL:=[Vector3(1.05,1.16,.65),Vector3(1.17,1.29,.68),Vector3(1.52,1.46,.78),Vector3(.79,.81,.62)]
const HUE:=["22afff","20ff98","ff9c1f","b575ff"]
class Column:
	var row:int
	var weight:int
	var life:float
	var last:float
	var stamp:float
	var cursor:=-1
	var size:=0

var burner=preload("res://air/plumes_motor.gd").new()
var shimmer=preload("res://air/plumes_heat.gd").new()
var tracks:={}
var free:=[]
var moment:=0.
var samples:=PackedFloat32Array()
var texture:=ImageTexture.new()
var film:=ShaderMaterial.new()
var quality:=-1
var shapes:={}

func _vessel(sides:int):
	if shapes.has(sides):return shapes[sides]
	var verts:=PackedVector3Array()
	var rings:=PackedVector2Array()
	var cells:=PackedInt32Array()
	for row in LIMIT:
		for j in LENGTH:
			for side in sides:
				var angle:=TAU*float(side)/sides
				var a:=verts.size()
				verts.append(Vector3(cos(angle),sin(angle),row))
				rings.append(Vector2(j,row))
				if j==0:continue
				var b:=a+1 if side<sides-1 else a+1-sides
				cells.append_array(PackedInt32Array([a-sides,b-sides,a,a,b-sides,b]))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_TEX_UV]=rings
	data[Mesh.ARRAY_INDEX]=cells
	var body:=ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	shapes[sides]=body
	return body

func _snapshot():
	return Image.create_from_data(LENGTH+2,LIMIT,false,Image.FORMAT_RGBAF,samples.to_byte_array())

func heat_screen(ui,g):
	burner.update(g)
	shimmer.render(ui,g,burner)

func setup(g):
	burner.setup(g.hero)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(-Vector3.ONE*24000.,Vector3.ONE*48000.)
	samples.resize(LIMIT*STRIDE)
	for row in LIMIT:free.append(LIMIT-1-row)
	texture=ImageTexture.create_from_image(_snapshot())
	film.shader=preload("res://air/plumes.gdshader")
	film.render_priority=-3
	film.set_shader_parameter("history",texture)
	film.set_shader_parameter("valley",g.sky._area==6)
	for key in ["deck","volume","lift"]:
		film.set_shader_parameter(key,g.sky._cloud.get_shader_parameter(key))
	film.set_shader_parameter("noiseMap",g.sky._cloud.get_shader_parameter("detail"))
	film.set_shader_parameter("mistLight",Vector3(.53,.62,.87) if g.host.night else Vector3(.99,.96,.94))
	material_override=film
	hide()

func _retire(shot):
	var v:Column=tracks[shot]
	samples[v.row*STRIDE+1]=0.
	free.append(v.row)
	tracks.erase(shot)

func _head(v:Column,p:Vector3,t:float):
	var slot:=v.row*STRIDE
	var idx:=slot+8+4*v.cursor
	samples[idx]=p.x
	samples[idx+1]=p.y
	samples[idx+2]=p.z
	samples[idx+3]=t
	samples[slot]=v.cursor
	samples[slot+1]=v.size

func _push(v:Column,p:Vector3,t:float):
	v.cursor=(v.cursor+1)%LENGTH
	v.size=mini(LENGTH,v.size+1)
	_head(v,p,t)

func follow(g,shot,start:Vector3,point:Vector3,dt:float):
	if dt<=0. or shot.cold or shot.kind=="SPELL":return
	var v:Column=tracks.get(shot)
	if not v:
		var priority:=3 if shot.side==0 else 1 if shot.side==1 else 0 if shot.who else 2
		if free.is_empty():
			var candidate
			var rank:=priority
			for k in tracks:
				if tracks[k].weight<rank:
					rank=tracks[k].weight
					candidate=k
					if not rank: break
			if not candidate: return
			_retire(candidate)
		v=Column.new()
		v.row=free.pop_back()
		v.weight=priority
		var style:Vector3=[Vector3(1.02,.87,.48),Vector3(1.24,1.12,.79),Vector3(1.34,1.01,.74),Vector3(1.27,1.05,.76)][priority]
		var hue:Color=Color(["ff4415","86eaff","ff4415","ff8f3f"][priority])
		if shot.kind=="SP" and priority==3:
			style=SPECIAL[g.host.plane]
			hue=Color(HUE[g.host.plane])
		var col:=hue.srgb_to_linear()
		v.life=style.x
		var slot:=v.row*STRIDE
		samples[slot+2]=v.life
		samples[slot+3]=style.y
		samples[slot+4]=col.r
		samples[slot+5]=col.g
		samples[slot+6]=col.b
		samples[slot+7]=style.z
		tracks[shot]=v
		v.stamp=moment
		_push(v,start,moment)
		_push(v,start,moment)
	var now:=moment+dt
	while v.stamp+STEP<now:
		v.stamp+=STEP
		_head(v,start.lerp(point,clampf((v.stamp-moment)/dt,0.,1.)),v.stamp)
		_push(v,point,now)
	_head(v,point,now)
	v.last=now

func advance(g,dt:float):
	moment+=dt
	for s in tracks.keys():
		var v:Column=tracks[s]
		if moment-v.last>=v.life or g.down or g.mission==1 and g.ridge.complete:_retire(s)
	visible=not tracks.is_empty()
	if not visible: return
	if quality!=g.host.quality:
		quality=g.host.quality
		mesh=_vessel([4,6,8][quality])
	film.set_shader_parameter("clock",moment)
	film.set_shader_parameter("wind",g.sky._wind)
	film.set_shader_parameter("observer",g.pos)
	film.set_shader_parameter("motion",1. if g.host.hud_shake else .26)
	texture.update(_snapshot())
