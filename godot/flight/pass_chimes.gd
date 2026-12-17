extends MultiMeshInstance3D
## One crossing runs one sequence. Both the glints and notes follow sortie time.
var points:=PackedVector3Array()
var voices:Array[AudioStreamPlayer]=[]
var gold:=ShaderMaterial.new()
var start:=-1.
var side:=1
var played:=0
var strikes:=0
var age:=0.
var gain:=0.
var seed:=462
var mix:Node

func _rand()->float:
	seed=(seed+0x6d2b79f5)&0xffffffff
	var t:=((seed^(seed>>15))*(seed|1))&0xffffffff
	t=((t+((t^(t>>7))*(61|t)))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func setup(g):
	mix=g.sound
	position=Vector3(-3610,1310,-5550) if g.mission==2 else Vector3(-3610,1450,-1760)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	batch.mesh=quad
	batch.instance_count=7*24
	for i in 7:
		var u:=(i+1)/8.
		var point:=Vector3(-642.+1284.*u,-56.-872.*u*(1.-u)+4.6*sin(23.*TAU*u),0.)
		points.append(point)
		for j in 24:
			batch.set_instance_transform(i*24+j,Transform3D(Basis.IDENTITY,point))
			batch.set_instance_custom_data(i*24+j,Color(i/6.,_rand() if j else 0.,_rand(),_rand()))
		for channel in 2:
			var voice:=AudioStreamPlayer.new()
			voice.stream=load("res://flight/pass%d%d.res"%[i,channel])
			add_child(voice)
			voices.append(voice)
	multimesh=batch
	custom_aabb=AABB(Vector3(-700,-530,-180),Vector3(1400,590,360))
	gold.shader=preload("res://flight/bell_gold.gdshader")
	gold.render_priority=2
	material_override=gold
	hide()
	set_process(false)

func _process(_dt):
	if not is_instance_valid(mix):return
	var busy:=false
	for voice in voices:
		if voice.playing or voice.stream_paused:
			voice.stream_paused=mix.paused
			busy=true
	if not busy:set_process(false)

func advance(g):
	hide()
	if g.down or g.cut:return
	var delta:Vector3=g.pos-position
	var dy:=absf(delta.y+212.)
	var distance:=Vector3(delta.x*.76,dy,delta.z).length()
	if distance>1220. or g.time<start:start=-1.
	if start<0.:
		if distance>769. or dy>570.:return
		start=g.time
		side=-1 if delta.x>=0 else 1
		played=0
	age=g.time-start
	gain=(1.-smoothstep(310.,1090.,distance))*(1.-smoothstep(340.,600.,dy))
	visible=g.host.hud_shake and gain>.01 and age<3.
	if visible:gold.set_shader_parameter("pulse",Vector3(age,side,gain))
	while played<7 and age>=played*.252:
		var i:=played
		played+=1
		if age-i*.252>.19 or gain<.025 or mix.paused:continue
		var d:=points[i if side>0 else 6-i]-delta
		var pan:=clampf(.94*d.dot(g.cam.basis.x)/(d.length()+40.),-1.,1.)
		var level:=gain*(.53 if g.host.cockpit and not g.human else 1.)*(1. if g.mission==2 else .39)
		for j in 2:
			var voice:=voices[i*2+j]
			voice.volume_db=linear_to_db(level*sqrt(.5+pan*(j-.5)))
			voice.play()
		strikes+=1
		set_process(true)
