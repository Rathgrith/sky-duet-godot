extends Node3D
## These batches live in world space. Their clock and phase come from the
## ship, so a frozen frame, a skipped cut and a resumed fall all agree.
const Hardware:=preload("res://citadel/art/hardware.gd")
const BANK:=preload("res://citadel/art/mist.gdshader")
const FIRE:=preload("res://citadel/art/fire.gdshader")
const SHADERS:=[preload("res://vfx/trace.gdshader"),preload("res://vfx/light.gdshader"),preload("res://vfx/vapour.gdshader")]
const BURSTS:=[
	[2,Vector3(-216,17,119),119.,.305],[3,Vector3(212,24,126),127.,.44],
	[4,Vector3(-446,22,120),82.,.53],[5,Vector3(454,17,116),99.,.635],
	[1,Vector3(-16,140,-28),128.,.73],[0,Vector3(9,-8,161),157.,.84]]
var pool:Array[MultiMesh]=[]
var count:=[0,0,0]
var wave:MeshInstance3D
var fire:Array[MeshInstance3D]=[]
var level:=2
var quiet:=false
var weather:=Vector4(0.,0.,1.,0.)
var stamp:=.0
var active:=0
var night:=false
var flashes:Array[OmniLight3D]=[]
var lit:=0
var trails:=preload("res://vfx/ember_trails.gd").new()

func build(g):
	top_level=true
	global_transform=Transform3D.IDENTITY
	var noise=g.sky._cloud.get_shader_parameter("detail")
	for i in 2:
		var flash:=OmniLight3D.new()
		flash.shadow_enabled=false
		flash.light_color=Color("ff7827")
		flash.omni_attenuation=.62
		flash.hide()
		add_child(flash)
		flashes.append(flash)
	for i in 3:
		var material:=ShaderMaterial.new()
		material.shader=SHADERS[i]
		material.render_priority=[7,9,6][i]
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.use_custom_data=true
		batch.instance_count=[390,364,362][i]
		batch.visible_instance_count=0
		var quad:=QuadMesh.new()
		quad.size=Vector2(2.,2.)
		quad.material=material
		batch.mesh=quad
		batch.custom_aabb=AABB(Vector3.ONE*-65000.,Vector3.ONE*130000.)
		var view:=MultiMeshInstance3D.new()
		view.multimesh=batch
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
		pool.append(batch)
	var box:=BoxMesh.new()
	box.size=Vector3.ONE*2.
	for i in 9:
		var material:=ShaderMaterial.new()
		material.shader=BANK if i==0 else FIRE
		material.render_priority=3 if i==0 else 5
		material.set_shader_parameter("gases",noise)
		if i: material.set_shader_parameter("sun",Vector3(.381,.247,-.892).normalized())
		var node:=Hardware.part(self,box,Vector3.ZERO,material)
		node.hide()
		if i==0: wave=node
		else:fire.append(node)
	add_child(trails)
	trails.build(noise,fire.size())

func begin(g,t:float,observer:Camera3D=null):
	for i in 3:count[i]=0
	active=0
	lit=0
	wave.visible=false
	stamp=t
	weather=g.sky._weather
	level=clampi(g.host.quality,0,3)
	quiet=not g.host.hud_shake
	night=g.host.night
	trails.begin(observer.global_position if observer else g.cam.position,level,quiet)

func finish():
	trails.finish(night)
	for i in 3:
		pool[i].visible_instance_count=count[i]
		if i>0:pool[i].mesh.material.set_shader_parameter("moment",stamp)
	for i in range(active,fire.size()):fire[i].hide()
	for i in range(lit,flashes.size()):flashes[i].hide()

func _write(i:int,p:Vector3,width:float,height:float,glow:float,color:Color,info:Color):
	var id:int=count[i]
	if id>=pool[i].instance_count or color.a<.002:return
	count[i]=id+1
	pool[i].set_instance_transform(id,Transform3D(Basis.from_scale(Vector3(width,height,glow)),p))
	pool[i].set_instance_color(id,color)
	pool[i].set_instance_custom_data(id,info)

func _line(a:Vector3,b:Vector3,r:float,last:float,rgb:Color,gain:float):
	var d:=b-a
	if d.length_squared()<.0001:return
	_write(0,(a+b)*.5,r,last,gain,rgb,Color(d.x,d.y,d.z,.0))

func lamp(p:Vector3,r:float,c:Color,style:=.0,angle:=.0,gain:=1.):
	_write(1,p,r,r,gain,c,Color(style,.0,angle,p.x*.03+p.z*.001))

func _smoke(p:Vector3,r:float,c:Color,angle:float,ratio:=1.):
	_write(2,p,r,r*ratio,1.,c,Color(2.,.0,angle,p.x*.03+p.z*.001))

func jewel(p:Vector3,r:float,tint:Color,impact:float,phase:float):
	lamp(p,r*1.69,Color(tint,.085+.031*sin(stamp*4.+phase)))
	lamp(p,r*1.23,Color(1.,.76,.49,.013+impact*.59+.009*cos(stamp*5.)))

func _fireball(p:Vector3,r:float,t:float,seed:float,d:=-1.):
	if d<.0:d=p.distance_to(trails.eye)
	if active>=fire.size() or t<.0 or t>=1. or d>r*210.:return
	var extent:=r*(.36+.98*sqrt(t)+.31*(1.-exp(-t*18.)))
	if d<extent*1.15:return
	var ball:=fire[active]
	active+=1
	ball.show()
	ball.position=p
	ball.scale=Vector3.ONE*extent
	trails.add(p,extent,t,seed)
	var paint:ShaderMaterial=ball.material_override
	var steps:float=12. if d>extent*21. or active>4 else [12.,18.,24.,31.][level]
	paint.set_shader_parameter("timing",Vector3(t,seed*.415,steps))
	paint.set_shader_parameter("weather",weather)
	paint.set_shader_parameter("moonlight",float(night))

func blast(p:Vector3,r:float,t:float,seed:int):
	_fireball(p,r*.58,t,seed)
	bloom(p,r*.79,t,seed)

# The volume and the flash run on different clocks in an aircraft shot.
# The flash should clear quickly, exposing the rolling gas and falling embers.
func bloom(p:Vector3,radius:float,t:float,seed:int):
	if t<.0 or t>=1.:return
	var r:=radius/.79
	var fade:=1.-smoothstep(.08,.76,t)
	var intensity:=.54 if quiet else 1.
	if lit<flashes.size() and t<.72:
		var flash:=flashes[lit]
		lit+=1
		flash.show()
		flash.position=p+Vector3(0.,r*.28,r*.61)
		flash.omni_range=r*3.4
		flash.light_energy=6.4*intensity*fade
	var pulse:=exp(-t*8.)*intensity
	var size:=radius*(.19+sqrt(t))
	lamp(p,radius*1.79,Color(1.,.185,.013,pulse))
	_write(1,p,radius*2.5,radius*1.6,1.,Color(1.,.823,.527,pulse),Color(3.,.0,.12,seed))
	lamp(p,size*1.68,Color(1.,.418,.08,pulse*.62),5.)
	# Sample from the shot clock to keep a deterministic path across seeks.
	var n:=12 if level>1 and not quiet else 7
	var opacity:=1.-smoothstep(.51,1.,t)
	for i in n:
		var angle:=2.4*i+seed
		if radius>20.:
			var spread:=size*(.33+.33*sin(i*11.3))
			var d:=p+Vector3(cos(angle)*spread,size*(cos(i*4.74)*.61+.94*t),sin(angle)*spread)
			_smoke(d,size*(.51+i%3*.14)*.81,Color(Color("292333" if i%2 else "484450").srgb_to_linear(),.73*opacity),angle+t)
			lamp(d,size*(.41+.13*(i%3)),Color(1.,.10 if i%3 else .44,.015,.85*opacity*(1.-t)*intensity),11.,angle-t*2.)
		if quiet:continue
		var v:=Vector3(sin(angle),sin(i*34.82),cos(angle))
		var tip:=p+v*radius*(1.5+i%5*.41)*t-Vector3.UP*radius*.8*t*t
		_line(tip,tip-v*radius*.19,radius*.009,.002,Color(1.,.45,.098,opacity),3.)
		var tumble:=angle+(9+i%5*3)*t
		var flake:=p+v*radius*(1.6+i%4*.59)*sqrt(t)+Vector3.UP*radius*(.25-1.28*t)*t
		var width:=radius*(.034+.019*(i%4))
		var tint:=Color("4b4351" if i%2 else "302737").srgb_to_linear()
		_write(2,flake,width,width*(.16+.63*absf(sin(tumble))),1.,Color(tint,opacity),Color(12.,1.,tumble*.74,seed))
		if t<.55:
			_line(flake,flake-v*radius*(.11+.21*(1.-t/.55)),radius*.021,.001,Color(1.,.15,.018,1.-t/.55),3.)

func vent(node:Node3D,side:int,age:float,fall:float,basis_:Basis):
	var fade:=1.-smoothstep(.77,2.9,fall)
	if fade<=.0:return
	var p:=node.global_transform*Vector3(0,0,20)
	var t:=stamp+side*7.63
	var burst:=1.-smoothstep(.18,1.64,age)
	var heat:=.62+.18*sin(t*11.8)+.13*cos(t*7.2)
	lamp(p,94.+28.*burst,Color(1.,.064,.007,fade*(.28+heat*.23)))
	lamp(p,32.+11.*heat,Color(1.,.305,.009,fade*.7),11.,t)
	blast(p,82.,age*1.72,side+5)
	var n:=21 if level>=2 else 12
	for j in n:
		var u:=fposmod(t*.42+float(j)/n,1.)
		if u*2.38>age:continue
		var a:=j*8.74+side+.88*t
		var q:=p+basis_*Vector3(-51.*u*u+(8.+18.*u)*sin(a),u*(163.+17.*sin(a*.7)),u*(94.+28.*cos(a)))
		var r:=(19.+60.*u+burst*13.)*(1.+.22*cos(2.73*j))
		_smoke(q,r,Color(Color("211f2c" if j%2 else "44323b").srgb_to_linear(),fade*.85*(1.-u*u)),a+u,1.33)
		if u<.44:lamp(q,r*1.53,Color(1.,.09 if j%3 else .42,.009,fade*.72*exp(-u*6.32)),11.,a-u*2.)
	if quiet:return
	for j in (17 if level>=2 else 7):
		var u:=fposmod(t*.88+j*.628,1.)
		if u>age:continue
		var a:=j*8.7+floorf(t*.88+j*.628)*3.1
		var v:=node.global_basis*Vector3(cos(a)*93.,48.+129.*sin(a),46.+41.*cos(a*.62))
		var tip:=p+v*u-Vector3.UP*(126.*u*u)
		v.y-=252.*u
		_line(tip,tip-v*.049,1.24,.08,Color(1.,.33,.02,fade*(1.-u)),3.)

func _condense(origin:Vector3,rotation_:Basis,u:float):
	if level==0 or u<=.15 or u>=1.53:return
	var t:=(u-.15)*2.45
	var r:=64.+507.*t/(1.+.14*t)
	var width:=42.+55.*t
	var heat:=smoothstep(.15,.31,u)*(1.-smoothstep(.36,.91,u))+.4*smoothstep(.67,.86,u)*(1.-smoothstep(.86,1.27,u))
	var opacity:=smoothstep(.15,.34,u)*(1.-smoothstep(.75,1.53,u))
	wave.show()
	wave.transform=Transform3D(rotation_*Basis.from_scale(Vector3(r+width,width,r+width)),origin-Vector3.UP*(56.+32.*t))
	var mat:ShaderMaterial=wave.material_override
	mat.set_shader_parameter("front",Vector4(r,width,t,opacity*(.23 if quiet else .71)))
	mat.set_shader_parameter("heat",heat*(.32 if quiet else 1.))
	mat.set_shader_parameter("night",float(night))
	mat.set_shader_parameter("samples",[0,8,13,18][level])

func collapse(wreck:Node3D,u:float,origin:Vector3,rotation_:Basis):
	if u>2.45:return
	_condense(origin,rotation_,u)
	var core:=wreck.global_transform*Vector3(0,26,214)
	blast(core,158.,(u-.08)*1.62,1)
	if u<.19:return
	# Keep the aperture lit as the fireball cools. When viewed obliquely
	# most of the main plume is behind the front edge of the broken iris.
	var heat:=(.73+.19*sin(stamp*6.8)+.13*cos(stamp*10.1))*(.65 if quiet else 1.)
	var glow:=heat*smoothstep(.49,.79,u)*(1.-smoothstep(1.78,2.45,u))
	var mouth:=wreck.global_transform*Vector3(0,37,188)
	lamp(mouth,126.,Color(1.,.076,.008,glow*.31))
	lamp(mouth,68.,Color(1.,.196,.009,glow*.84),11.,u)
	if lit<flashes.size() and glow>.025:
		var flash:=flashes[lit]
		lit+=1
		flash.show()
		flash.position=core+Vector3.UP*44.
		flash.omni_range=241.
		flash.light_energy=5.7*glow
	if u<.83:
		for i in 8:
			var angle:=i*PI/4.
			var offset:=Vector3(cos(angle),sin(angle),0.)*330.
			var p:Vector3=wreck.pieces[6+i].global_transform*offset
			var q:Vector3=wreck.pieces[6+posmod(i-1,8)].global_transform*offset
			var voltage:=(1.-smoothstep(.45,.83,u))*smoothstep(.0,80.,p.distance_to(q))
			var point:=p
			for j in range(1,8):
				var phase:=TAU*i*2.76+j*1.46+(.0 if quiet else u*19.)
				var amp:=sin(PI*j/7.)*voltage*19.
				var dest:=p.lerp(q,j/7.)+Vector3(amp*sin(phase*4.31),amp*cos(phase),amp*sin(phase))
				_line(point,dest,1.57,1.57,Color(1.,.558,.305,voltage),2.94)
				_line(point,dest,6.8,6.8,Color(1.,.029,.007,voltage*.33),1.64)
				point=dest
			lamp(p,36.,Color(1.,.235,.03,voltage),3.)
	for i in BURSTS.size():
		var item:Array=BURSTS[i]
		var t:float=u-item[3]
		if t<.0:continue
		var radius:float=item[2]
		var p:Vector3=wreck.pieces[item[0]].global_transform*item[1]
		blast(p,radius,t*2.55,i+2)
		var fade:=1.-smoothstep(1.12,2.4,t)
		lamp(p+Vector3.UP*radius*.16,radius*.69,Color(1.,.044,.003,fade*heat*.35))
		var n:=19 if level else 10
		for j in n:
			var v:=float(j)/n
			if v>t*2.7:break
			var a:=i*6.71+j*.91
			var point:=p+Vector3(v*(sin(a)*26.-34.),v*(156.+26.*sin(a*.9)),v*31.*sin(a*.81))
			_smoke(point,radius*(.25+.64*v),Color(Color("352831" if j%2 else "403547").srgb_to_linear(),.64*fade*(1.-v)),a+u*.54,1.1)
			lamp(point,radius*(.276+.35*v),Color(1.,.078,.009,.93*fade*exp(-5.*v)),11.,a-u,1.41)
