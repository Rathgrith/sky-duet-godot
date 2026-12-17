extends MultiMeshInstance3D
## Engine damage at half health. The last observed nozzle is a moving
## reference. Only fixed 40 ms samples release smoke into the wind.
const STEP:=.04
const LIFE:=1.84
const LIMIT:=47
const SOURCE=preload("res://vfx/wing_soot.gdshader")

class Track:
	var origin:=0.
	var tick:=0
	var seed:=0.
	var tip:=Vector3.ZERO
	var heat:=0.
	var last:=-INF
	var path:=PackedVector3Array()
	var burn:=PackedFloat32Array()

	func _init(slot:int):
		path.resize(LIMIT)
		burn.resize(LIMIT)
		seed=fposmod(float(slot+1)*.618034,1.)

	func push(pos:Vector3,t:float,strength:float):
		var dt:=t-last
		if dt<0. or dt>.45 or pos.distance_to(tip)>800.*dt+10.:
			tick=1
			origin=t
			path[0]=pos
			burn[0]=strength
		elif dt>0.:
			var end:=floori((t-origin+.00000001)/STEP)
			while tick<=end:
				var w:=clampf((origin+tick*STEP-last)/dt,0.,1.)
				path[tick%LIMIT]=tip.lerp(pos,w)
				burn[tick%LIMIT]=lerpf(heat,strength,w)
				tick+=1
		last=t
		tip=pos
		heat=strength

var tracks:Dictionary={}
var ink:=ShaderMaterial.new()
var count:=0
var wind:Vector3
var storm:=false
var motion:=1.
var eye:Vector3

func setup(g):
	top_level=true
	global_transform=Transform3D.IDENTITY
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.shader=SOURCE
	ink.render_priority=5
	ink.set_shader_parameter("noise_map",g.sky._cloud.get_shader_parameter("detail"))
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	quad.material=ink
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.instance_count=LIMIT*8
	multimesh.visible_instance_count=0
	multimesh.mesh=quad
	multimesh.custom_aabb=AABB(Vector3.ONE*-65000.,Vector3.ONE*130000.)

func sample_tip(u,t:float,flame):
	var d:=eye.distance_to(u.pos)
	if d>6600.:return
	if not tracks.has(u.site):tracks[u.site]=Track.new(u.site)
	var track:Track=tracks[u.site]
	var source:Vector3=u.body.transform*Vector3(1.18 if u.site%2 else -1.18,.06,8.7)
	var burn:=.21+.79*smoothstep(.015,.89,1.-u.hp/100.)
	track.push(source,t,burn)
	var heat:=burn*smoothstep(10.,51.,d)*(1.-smoothstep(2060.,3900.,d))
	if heat<.005:return
	var flicker:=.64 if flame.quiet else .88+.12*cos(t*31.+track.seed*23.)
	flame.lamp(source,(3.1+6.4*burn)*.69,Color(1.,.117,.013,heat*flicker))
	if not flame.quiet and burn>.26:
		flame.lamp(source,(1.62+3.77*burn)*.69,Color(1.,.224,.018,heat),11.,track.seed+t)

func _parcel(p:Vector3,step:Vector3,t:float,tick:int,age:float,h:Track,fade:float,flame):
	var burn:=h.burn[tick%LIMIT]
	var phase:=t*15.7+h.seed*18.
	var loose:=age*(.42+.58*smoothstep(0.,.52,age))
	var spin:=phase+age*motion*3.17
	var curl:=loose*(2.1+burn*2.4)*motion
	var carry:=.33*age/(1.+6.*age)/STEP
	var flow:=Vector3((p.z+wind.z)*.0096,0.,-(p.x+wind.x)*.0096) if storm else Vector3(-9.,0.,-2.)
	var ember:=p+step*carry+flow*loose+Vector3(sin(spin*.68),cos(spin),sin(spin*.81))*curl
	ember.y+=loose*(4.8+age*2.1)
	var r:=(2.46+age*8.26)*.69*(.77+.46*burn)*(1.+.13*sin(spin))
	var d:=ember.distance_to(eye)
	var clear:=smoothstep(4.+r*2.6,19.+r*6.,d)*(1.-smoothstep(3200.,6200.,d))
	var opacity:=(.3+burn*1.62)*smoothstep(0.,.061,age)*(1.-smoothstep(.24,LIFE,age))*clear*fade
	if opacity<.003 or count>=multimesh.instance_count:return
	var axes:=Basis(Vector3(1.,step.x,step.y),Vector3(0.,r,step.z),Vector3.BACK)
	multimesh.set_instance_transform(count,Transform3D(axes,ember))
	multimesh.set_instance_custom_data(count,Color(age,burn,opacity,h.seed))
	count+=1
	if flame.quiet or age>.44 or d>1820. or burn<.23:return
	if (tick*17+floori(h.seed*51.))%37>4.+burn*9.:return
	var shine:=clear*burn*fade*(1.-smoothstep(.12,.44,age))*(1.-smoothstep(810.,1820.,d))
	var tumble:=phase*5.24
	var drift:=.43*age/(1.+age*2.5)/STEP
	ember+=Vector3(21.*sin(tumble),18.*cos(tumble)-age*26.,21.*cos(tumble*.83))*age+step*drift
	flame._line(ember,ember-step*.34,.125,.018,Color(1.,.3,.048,shine),2.64)
	flame.lamp(ember,.94,Color(1.,.54,.112,shine*.86))

func _lighting(g,t:float,flame):
	var cloud:ShaderMaterial=g.sky._cloud
	storm=g.sky.lane.eye
	var deck:Vector2=-g.sky._center if storm else cloud.get_shader_parameter("deck")
	wind=Vector3(deck.x,-g.sky._lift,deck.y)
	motion=.35 if flame.quiet else 1.
	var angle:float=g.sky.lane.time*.0096
	var weather:Vector4=g.sky._weather
	var tint:=Vector3(1.17,1.27,1.47)+Vector3(.51,-.34,-.31)*weather.y-Vector3(.56,.46,.24)*weather.z+Vector3(.39,.04,-.52)*weather.w
	if flame.night:tint=Vector3(.29+.21*weather.y,.46-.11*weather.y,.86)
	ink.set_shader_parameter("cloud_field",cloud.get_shader_parameter("front" if storm else "volume"))
	ink.set_shader_parameter("offset",wind)
	ink.set_shader_parameter("motion",motion)
	ink.set_shader_parameter("cyclone",storm)
	ink.set_shader_parameter("vortex",Vector2(cos(angle),sin(angle)))
	ink.set_shader_parameter("ridge",g.mission==1)
	ink.set_shader_parameter("mist_light",tint)
	ink.set_shader_parameter("moment",t)
	ink.set_shader_parameter("moonlight",float(flame.night))

func advance(g,t:float,flame):
	eye=g.cam.global_position
	count=0
	for u in g.friends:
		if u.alive and u.kind=="FALCON" and u.hp<=50. and u.hp>0.:sample_tip(u,t,flame)
	if not tracks.is_empty():_lighting(g,t,flame)
	for slot in tracks.keys():
		var h:Track=tracks[slot]
		var gap:=t-h.last
		if gap>=1.14 or gap<0.:
			tracks.erase(slot)
			continue
		var fade:=1.-smoothstep(.12,1.14,gap)
		var head:=h.tip
		var last:=h.last
		for i in range(h.tick-1,maxi(0,h.tick-LIMIT)-1,-1):
			var at:=h.origin+i*STEP
			var dt:=last-at
			if dt<=.00000001:continue
			if t-at>LIFE:break
			var p:=h.path[i%LIMIT]
			var step:=(head-p)*STEP/maxf(dt,head.distance_to(p)/630.)
			_parcel(p,step,at,i,t-at,h,fade,flame)
			head=p
			last=at
	multimesh.visible_instance_count=count
	visible=count>0

func clear():
	tracks.clear()
	count=0
	multimesh.visible_instance_count=0
	hide()
