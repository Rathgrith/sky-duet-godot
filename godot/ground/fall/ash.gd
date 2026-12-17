extends "res://citadel/art/embers.gd"
## Shared fire and ash batches. Columns are sheared along the valley wind.
const TONES:=[Color(1.,.074,.009),Color(1.,.445,.032),Color(1.,.753,.287)]
const WIND:=Vector3(-.956,0.,-.294)
var columns:=MultiMesh.new()
var column:=ShaderMaterial.new()
var entries:=[]
var eye:=Vector3.ZERO

func setup(g):
	build(g)
	column.shader=preload("res://ground/fall/column.gdshader")
	column.set_shader_parameter("noiseMap",g.sky._cloud.get_shader_parameter("detail"))
	column.set_shader_parameter("sun",Vector3(.381,.247,-.892).normalized())
	column.set_shader_parameter("windDir",WIND.normalized())
	column.render_priority=6
	var shape:=BoxMesh.new()
	shape.size=Vector3.ONE*2.
	shape.material=column
	columns.transform_format=MultiMesh.TRANSFORM_3D
	columns.use_colors=true
	columns.use_custom_data=true
	columns.mesh=shape
	columns.instance_count=24
	columns.visible_instance_count=0
	columns.custom_aabb=AABB(Vector3.ONE*-40000.,Vector3.ONE*80000.)
	var view:=MultiMeshInstance3D.new()
	view.multimesh=columns
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)

func flush():
	entries.sort_custom(func(a,b):return a[0]>b[0])
	for i in entries.size():
		var row:Array=entries[i]
		columns.set_instance_transform(i,row[1])
		columns.set_instance_custom_data(i,row[2])
		columns.set_instance_color(i,row[3])
	columns.visible_instance_count=entries.size()
	entries.clear()
	column.set_shader_parameter("moonlight",float(night))
	finish()

func _cloud(s,age:float,d:float):
	var core:bool=s.core
	var reach:=12700. if core else 3850.
	var opacity:=smoothstep(.12,.94,age)*(1.-smoothstep(reach*.56,reach,d))
	opacity*=1.-.5*smoothstep(16.,85.,age) if core else 1.-smoothstep(3.96,9.,age)
	if opacity<.005:return
	var height:float=(850. if s.summit else 710.) if core else 207.
	var slope:float=(560. if s.summit else 470.)/height if core else .52
	var travel:=age/(12. if core else 5.)
	var heat:=1.-.75*smoothstep(2.,32.,age) if core else 1.-smoothstep(1.,5.58,age)
	var steps:float=17. if d>height*8. else [12.,22.,34.,42.][level]
	var p:Vector3=s.center-Vector3.UP*(52. if core else 29.)
	entries.append([d,Transform3D(Basis.from_scale(Vector3.ONE*height),p),
		Color(travel,s.slot*.381+(.13 if core else .7),opacity,steps),
		Color(minf(1.,travel),slope,heat,.0 if core else smoothstep(.65,9.,age))])

func _spray(s,age:float,fade:float,fine:bool):
	var p:Vector3=s.center
	var r:float=s.radius
	var u:=age/(1.87 if s.core else 1.18)
	if u>=1.:return
	var v:=(1.-smoothstep(.19,.97,u))*fade
	var n:=(46 if fine else 26) if s.core else (20 if fine else 11)
	for i in n:
		var a:float=i*2.4+s.slot*3.4
		var ease:=sin(i*27.83+2.)
		var outward:=(1.-exp(-u*3.))*(2.73+1.72*ease)
		var up:=u*(6.34+3.45*cos(i*2.73)-9.3*u)
		if up< -1.41:continue
		var side:=r*outward*Vector3(cos(a),0.,sin(a))
		var tip:=p+side+Vector3.UP*r*up
		var w:=r*(.029+.012*ease)
		var spin:=a+u*(8+i%9)
		if i%3==0:_write(2,tip,w*3.69,w*3.69*(.64+.3*sin(spin)),1.,Color(.05,.023,.03,v),Color(12.,0.,spin,a))
		var tail:=p+.85*side+Vector3.UP*r*(up-minf(u,.09)*(5.-10.*u))
		_line(tip,tail,w*1.34,w*.09,Color(TONES[i%3],v),2.8)
		lamp(tip,w*4.,Color(1.,.337,.053,.55*v))
	if not s.core or age>.83:return
	var rad:=r*(.7+4.3*sqrt(age))
	var alpha:=fade*(1.-smoothstep(.05,.83,age))
	for i in 28:
		var a:=TAU*i/28.
		var tip:=p+Vector3(rad*cos(a),-59.+age*24.,rad*sin(a))
		var tail:=p+Vector3(rad*cos(a+.17),-59.+age*24.,rad*sin(a+.17))
		_line(tip,tail,2.1,1.,Color(1.,.48,.056,alpha),2.2)
		_smoke(tip,16.+28.*age,Color(.38,.246,.181,.54*alpha),i+age,.58)

func jewel_glow(s,t:float,d:float):
	if not s.core or s.power<=.0:return
	var gold:bool=s.summit
	var tint:=Color(1.,.404,.029) if gold else Color(1.,.007,.032)
	lamp(s.center,234. if gold else 157.,Color(tint,(.43+.09*sin(t*3.24+s.slot)+.23*s.hit)*.48))
	if s.loss<.16 or d>3300.:return
	var r:=40. if gold else 28.
	var h:=57. if gold else 45.
	for i in 8:
		var crack:=smoothstep(.16+.067*i,.34+.072*i,s.loss)
		if crack<=.0:continue
		var previous:=Vector3.ZERO
		for j in 8:
			var v:=crack*j/7.
			var w:=.48+.15*sin(i*71.+j*4.61)
			var l:=r*(1.-v)+.87
			var p:Vector3=s.setting.global_transform*Vector3(l*w*(1. if i%2 else -1.),h*v*(1. if i<4 else -1.),l*(1.-w)*(1. if i%4<2 else -1.))
			if j:_line(previous,p,1.25,1.25,Color(1.,.86,.47,.83*crack),3.3)
			previous=p
		lamp(previous,10.+6.*sin(t*7.+i),Color(1.,.604,.125,.41*crack),3.)

func wreck(s,cinematic:bool):
	var d:float=s.center.distance_to(eye)
	var age:float=s.age
	var r:float=s.radius
	var core:bool=s.core
	var p:Vector3=s.center
	if not core and age>=9.:return
	if level:_cloud(s,age,d)
	var fade:=smoothstep(r*1.48,r*4.34,d)*(1.-smoothstep(6900. if core else r*111.,12700. if core else r*197.,d))
	if fade<.01:return
	var fine:=level>1 and d<2400.
	if not level:_billows(s,age,fade)
	elif not quiet:_cinders(s,age,fade,d)
	if core:
		var heat:=fade*smoothstep(.11,.82,age)*(1.-.38*smoothstep(3.,18.,age))
		lamp(p-Vector3.UP*51.,112. if s.summit else 82.,Color(1.,.076,.005,(.84+.12*sin(age*7.+s.slot)*sin(age*3.7))*(1.-.74*smoothstep(2.,26.,age))*fade))
		for i in (10 if fine else 5):
			var u:=fposmod(age*1.13+i*.381,1.)
			var a:float=i*2.4+.49*age+s.slot
			var reach:=r*(.31+.29*sin(i*41.))
			var point:=p+Vector3(reach*cos(a),-52.+u*r*1.4,reach*sin(a))
			var size:=r*(.37+.24*u)
			_write(1,point,size,size*1.46,1.,Color(1.,.042 if i%2 else .235,.013,.96*(1.-u)*heat),Color(11.,.0,a,a))
	if age>=1.87:return
	_spray(s,age,fade,fine)
	var life:=age/(1.72 if core else 1.26)
	if life>=1.:return
	if not cinematic:
		var pulse:=(1.-smoothstep(.0,.5,life))*fade*(.36 if quiet else .76)
		lamp(p,r*3.3,Color(1.,.458 if s.summit else .055,.019,pulse*.6))
		lamp(p,r*3.3,Color(1.,.717,.279,pulse*exp(-life*12.)),3.)
	_fireball(p+Vector3.UP*r*(life*.94-.19),r*(1.56 if core else 1.38),life,s.slot+.4,d)
	if core and fine:
		for i in 2:
			var elapsed:=age-.12-i*.24
			var a:=.82+i*PI
			_fireball(p+r*Vector3(1.19*cos(a),elapsed*.72-.77,1.19*sin(a)),r*.95,elapsed/1.16,s.slot+i+4,d)

# A cheaper stack on the low detail preset. The base follows the same
# wind, emission height and clock as the volume on higher presets.
func _billows(s,age:float,fade:float):
	var core:bool=s.core
	var n:=32 if core else 12
	var height:=678. if s.summit else 548. if core else 138.
	var period:=9.1 if core else 2.61
	var stage:=1.-.39*smoothstep(3.,18.,age) if core else 1.-smoothstep(1.3,5.3,age)
	for i in range(0,n,2):
		var u:=fposmod(age/period+float(i)/n,1.)
		if u*period>age:continue
		var a:float=i*7.38+s.slot*2.16+u*2.1
		var w:float=(.62+(1.87 if core else 1.36)*u)*(.87+.17*sin(i*8.17))*s.radius
		var p:Vector3=s.center+Vector3(cos(a),0.,sin(a))*s.radius*(.17+.53*u)
		p.y+=u*height*(1.+.079*cos(a))-(52. if core else .0)
		p+=height*u*u*(.74+.079*sin(s.slot+u*4.6))*WIND
		var alpha:=fade*stage*smoothstep(w*2.,w*6.,p.distance_to(eye))*(1.-smoothstep(.46,1.,u))*smoothstep(.0,.35,age)*smoothstep(.0,.08,u)
		_smoke(p,w*1.29,Color(.038,.027,.046,.83*alpha),a+u,1.34)

var flakes:=[]
func _cinders(s,age:float,fade:float,d:float):
	var core:bool=s.core
	var end:=38. if core else 5.
	var reach:=1230. if core else 710.
	var flow:=fade*(1.-smoothstep(end*.54,end,age))*(1.-smoothstep(reach*.52,reach,d))
	if flow<.01:return
	if flakes.is_empty():
		var rng:=RandomNumberGenerator.new()
		rng.seed=7281
		for i in 44:
			flakes.append([rng.randf(),.72+.53*rng.randf(),.72+.56*rng.randf(),TAU*rng.randf(),1. if rng.randf()>.5 else -1.,.65+.55*rng.randf()])
	var h:=678. if s.summit else 548. if core else 138.
	for i in range(0,44 if core else 16,1 if level>1 else 2):
		var f:Array=flakes[i]
		var life:float=f[1]*(4.9 if core else 2.9)
		var start:float=.52+life*f[0] if core else .1+.61*f[0]
		var t:=(age-start)/life
		if t<.0 or not core and t>=1.:continue
		var u:=t-floorf(t)
		var a:float=f[3]+s.slot*2.16+floorf(t)*2.4
		var spin:float=a+u*f[4]*(4.5+f[2]*2.)
		var lift:float=h*(.56 if core else .86)*f[2]*u*(1.48-.48*u)
		var r:float=s.radius*(.48+.94*u)*f[5]
		var drift:=WIND*(lift*lift*.75/h+r*cos(spin))
		drift+=Vector3(-WIND.z,0.,WIND.x)*(r*sin(spin)+s.radius*.24*sin(a+u*11.))
		drift.y=lift-(52. if core else 9.+73.*start*start)
		var p:Vector3=s.center+drift
		var distance:=p.distance_to(eye)
		var alpha:=flow*smoothstep(.0,.1,u)*(1.-smoothstep(.69,1.,u))*smoothstep(14.,54.,distance)*(1.-smoothstep(reach*.6,reach,distance))
		if alpha<.018:continue
		var size:=minf(.86*f[5],distance*.0035)
		var hot:=(1.-smoothstep(.17,.78,u))*(.82+.18*cos(2.*spin))
		if hot>.03:_write(1,p,size*.61,size*.90,1.,Color(1.,.21 if i%3 else .462,.045,.59*alpha*hot),Color(.0,.73,spin,.0))
		if hot<.94:_write(2,p,size,size*(.7+.28*cos(spin)),1.,Color(.093,.081,.096,.57*alpha*(1.-hot)),Color(12.,.76,spin*2.,.0))
