extends Node3D
## Navigable coastline and its camera-relative distant skyline.
const SPAN:=34000.
const EDGE:=1024
const STEP:=SPAN/EDGE
const BLOCK:=64
const LENGTH:=STEP*BLOCK
const CHART=preload("res://scenery/harbor.res")
var _samples:PackedByteArray
var _cliffs:=ShaderMaterial.new()
var _last:=Vector2i(-900,-900)
var _tiles:Array[MeshInstance3D]=[]

func height_at(x:float,z:float)->float:
	var u:=x/STEP+511.5
	var v:=z/STEP+511.5
	var i:=floori(u)
	var j:=floori(v)
	var a:=i&1023
	var b:=(a+1)&1023
	var n:=(j&1023)*1024
	var s:=((j+1)&1023)*1024
	var top:=lerpf(_samples[n+a],_samples[n+b],u-i)
	var bottom:=lerpf(_samples[s+a],_samples[s+b],u-i)
	return maxf(0.,(lerpf(top,bottom,v-j)-35.)*5.6)

func setup(w,chart:Texture2D,noise:Texture3D,land:ShaderMaterial,sea:ShaderMaterial):
	# Keep the same red channel used by the shoreline vertex shader.
	var red:Image=CHART.duplicate()
	red.convert(Image.FORMAT_R8)
	_samples=red.get_data()
	w._landmarks.walls.set_shader_parameter("clouds",land.get_shader_parameter("volume"))
	sea.set_shader_parameter("harbor_chart",chart)
	_water=sea
	_water.set_shader_parameter("detail",noise)
	_trails.resize(24)
	_routes.resize(2)
	_bounds.resize(2)
	land.set_shader_parameter("coast",chart)
	land.set_shader_parameter("detail",noise)
	var cone:=MeshInstance3D.new()
	cone.mesh=preload("res://scenery/harbor_summit.res")
	_cliffs.shader=preload("res://scenery/harbor_summit.gdshader")
	_cliffs.set_shader_parameter("noiseMap",noise)
	_cliffs.set_shader_parameter("moonlight",float(w._night))
	_cliffs.set_shader_parameter("sun",w.SUN.normalized())
	cone.material_override=_cliffs
	cone.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.extra_cull_margin=35000.
	add_child(cone)
	# Reuse one grid across the frustum. Each tile band wraps outside
	# the low-altitude visual range, on the same pitch as the collision map.
	var grid:=PlaneMesh.new()
	grid.size=Vector2.ONE*LENGTH
	grid.subdivide_width=BLOCK-1
	grid.subdivide_depth=BLOCK-1
	for j in 16:
		for i in 16:
			var tile:=MeshInstance3D.new()
			tile.mesh=grid
			tile.material_override=land
			tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.custom_aabb=AABB(Vector3(-.5*LENGTH,-200.,-.5*LENGTH),Vector3(LENGTH,1400.,LENGTH))
			add_child(tile)
			_tiles.append(tile)
	project(Vector3.ZERO)

func project(pos:Vector3):
	var cell:=Vector2i(floori(pos.x/LENGTH),floori(pos.z/LENGTH))
	if _last==cell:return
	_last=cell
	for j in 16:
		for i in 16:
			var x:=cell.x+((i-cell.x+8)&15)-8
			var z:=cell.y+((j-cell.y+8)&15)-8
			var tile:=_tiles[j*16+i]
			tile.position=Vector3((x+.5)*LENGTH-STEP*.5,0.,(z+.5)*LENGTH-STEP*.5)


const Boats=preload("res://scenery/landmarks.gd")
var _trails:=PackedVector4Array()
var _routes:=PackedVector4Array()
var _bounds:=PackedVector4Array()
var _water:ShaderMaterial
var _stamp:=-INF

func tick(seconds:float):
	if seconds==_stamp:return
	_stamp=seconds
	_cliffs.set_shader_parameter("clock",seconds)
	for i in 2:
		var q:=Boats.vessel_pose(i,seconds)
		_routes[i]=Vector4(q.x,q.y,cos(q.z),-sin(q.z))
		var length_:float=Boats.SPAN[i]
		var lower:=Vector2(q.x,q.y)-Vector2.ONE*length_*.7
		var upper:=lower+Vector2.ONE*(1.4*length_)
		var step:float=length_*2.35/12./Boats.SPEED[i]
		var prev:=Vector2.ZERO
		for j in 13:
			var pose:=Boats.vessel_pose(i,seconds-step*j)
			var xy:=Vector2(pose.x,pose.y)-Vector2.from_angle(-pose.z)*(.478*length_)
			if j:
				_trails[12*i+j-1]=Vector4(prev.x,prev.y,xy.x-prev.x,xy.y-prev.y)
			prev=xy
			var edge:=Vector2.ONE*length_*(.57+.52*j/12.)
			lower=lower.min(xy-edge)
			upper=upper.max(xy+edge)
		_bounds[i]=Vector4(lower.x,lower.y,upper.x,upper.y)
	_water.set_shader_parameter("routes",_routes)
	_water.set_shader_parameter("trails",_trails)
	_water.set_shader_parameter("extents",_bounds)
