extends Node3D
## A lost formation slot carries only a timestamp and a flight pose into the
## log. Its analytic trajectory is shared by live effects and replay seeking.
const Contacts=preload("res://contacts/models.gd")
const Panels=preload("res://citadel/art/ace_fall.gd")
const Fire=preload("res://citadel/art/embers.gd")
const Damage=preload("res://air/wreck_trail.gd")
const SPAN:=9.8
const SPREAD:=32.
const GRAVITY:=18.
const BURN:=1.37

var flames:Fire
var soot:Damage
var items:Array=[]
var flashes:Dictionary={}
var pieces:Dictionary={}
var clock:=-INF
var eye:Vector3
var forward:Vector3
var bright:=.0
var replay_slot:=-1

static func wing_split(slot:int)->float:
	return .72+.043*((slot*3)%5)

static func _turn(event:Dictionary)->Basis:
	return Basis(event.q) if event.q is Quaternion else event.q

static func wing_path(event:Dictionary,t:float)->Transform3D:
	var side:=1. if event.i%2 else -1.
	var q:=_turn(event)
	var travel:=(1.-exp(-.24*t))/.24
	var origin:Vector3=event.pos+event.vel*travel+q.x*(side*8.7*t*t)
	origin.y-=(16.+4.*t)*t*t
	var turn:=Basis.from_euler(Vector3(-.12*t-.49*t*t,-side*.19*t*t,-side*(.46+t*1.34)*t))
	return Transform3D(q*turn,origin)

static func _velocity(event:Dictionary,t:float)->Vector3:
	return event.vel*exp(-.24*t)+_turn(event).x*((17.4 if event.i%2 else -17.4)*t)-Vector3.UP*((32.+12.*t)*t)

static func _shard(pose:Transform3D,speed:Vector3,side:float,i:int,t:float)->Vector3:
	var drag:=.52 if i==0 or i==4 else .97
	var travel:=(1.-exp(-drag*t))/drag
	var v:Vector3=Panels.FLY[i]
	if i==1 or i==2:v.y+=v.x*.31*side
	else:v.x*=side
	return pose*(Panels.PIVOT[i]*SPAN+v*(SPREAD*travel))+speed*travel-Vector3.UP*(GRAVITY*t*t)

static func focus(event:Dictionary,age:float)->Vector3:
	var t:=minf(maxf(0.,age),wing_split(event.i))
	return _shard(wing_path(event,t),_velocity(event,t),-1. if event.i%2 else 1.,0,maxf(0.,age-t))

func setup(_g):
	hide()

func _prepare(g):
	if flames:return
	flames=Fire.new()
	add_child(flames)
	flames.build(g)
	flames.pool[2].mesh.material.shader=preload("res://vfx/wing_debris.gdshader")
	soot=Damage.new()
	add_child(soot)
	soot.setup(g)

func _assemble(slot:int,jet:Node3D):
	# Use the same cached triangle partitions as a destroyed ace. Only
	# indices change, preserving original positions, UVs and fin numbers.
	if pieces.has(slot):return
	var sections:Array[Node3D]=[]
	for i in 5:
		var hull:=Node3D.new()
		add_child(hull)
		hull.hide()
		sections.append(hull)
	var divider:=Panels.new()
	for m:MeshInstance3D in jet.get_child(0).find_children("*","MeshInstance3D",true,false):
		if m.name==&"Silhouette" or not m.mesh or m.mesh is QuadMesh:continue
		var part:Node3D=m
		var local:=Transform3D.IDENTITY
		while part!=jet:
			local=part.transform*local
			part=part.get_parent()
		for s in m.mesh.get_surface_count():
			for patch in divider._panel(m.mesh,s,local):
				var element:=MeshInstance3D.new()
				element.mesh=patch[1]
				element.material_override=m.get_active_material(s)
				element.transform=local
				element.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sections[patch[0]].add_child(element)
	pieces[slot]=sections

func _release(slot:int):
	if not pieces.has(slot):return
	for hull in pieces[slot]:
		hull.hide()
		hull.queue_free()
	pieces.erase(slot)

func hit(g,u):
	if u.kind!="FALCON" or not u.friend or u.hp<=0.:return
	flashes[u.site]={"at":g.duo.simulation_time,"p":u.body.transform*Vector3(1.18 if u.site%2 else -1.18,.06,8.7),"v":u.vel}

func down(g,u)->Dictionary:
	if u.kind!="FALCON" or not u.friend or not is_instance_valid(u.body):return {}
	for item in items:
		if item.i==u.site:return item
	_prepare(g)
	var event:={"i":int(u.site),"at":float(g.duo.simulation_time),"pos":u.pos,"q":u.body.basis.orthonormalized(),"vel":u.vel}
	_assemble(event.i,u.body)
	flashes.erase(event.i)
	if items.size()>=8:_release(items.pop_front().i)
	items.append(event)
	return event

func _begin(g,cam:Camera3D,t:float):
	_prepare(g)
	eye=cam.global_position
	forward=-cam.global_basis.z
	bright=0.
	flames.begin(g,t,cam)
	show()

func _hits(t:float):
	for slot in flashes.keys():
		var hit_=flashes[slot]
		var age:float=t-hit_.at
		if age<0. or age>.19:
			flashes.erase(slot)
			continue
		var point:Vector3=hit_.p+hit_.v*age*.78
		var d:=point.distance_to(eye)
		var strength:=(1.-smoothstep(.0,.19,age))*smoothstep(12.,46.,d)*(.37 if flames.quiet else .68)
		_lamp(point,4.5,Color(1.,.2,.027,strength),11.,float(slot)+age)
		_lamp(point,3.7,Color(1.,.61,.21,strength*.7))

func advance(g,_delta:float=-1.):
	var now:float=g.duo.simulation_time
	if g.cut or now<clock:
		clear()
		return
	clock=now
	if items.is_empty() and flashes.is_empty() and (not soot or soot.tracks.is_empty()):
		var hurt:=false
		for u in g.friends:
			if u.alive and u.kind=="FALCON" and u.hp<=50.:
				hurt=true
				break
		if not hurt:
			hide()
			return
	_begin(g,g.cam,now)
	_hits(now)
	for j in range(items.size()-1,-1,-1):
		var event:Dictionary=items[j]
		var age:float=now-event.at
		if age<0. or age>=wing_split(event.i)+2.51:
			_release(event.i)
			items.remove_at(j)
		else:_fall(event,age)
	soot.advance(g,now,flames)
	flames.finish()

func sample(g,event:Dictionary,age:float,camera:Camera3D)->Vector3:
	# No randomness or incremental emission here. A reverse seek evaluates
	# every position at the same simulation time as forward playback.
	if event.is_empty():
		clear()
		return Vector3.ZERO
	if replay_slot!=event.i:
		clear()
		replay_slot=event.i
		var model:=Contacts.make("FALCON",0,true,replay_slot,0)
		_assemble(replay_slot,model)
		model.free()
	if age<0. or age>=wing_split(event.i)+2.51:
		hide()
	else:
		_begin(g,camera,age)
		_fall(event,age)
		flames.finish()
	return focus(event,age)

func clear():
	hide()
	for slot in pieces.keys():_release(slot)
	if soot:soot.clear()
	items.clear()
	flashes.clear()
	replay_slot=-1
	clock=-INF

func _lamp(p:Vector3,r:float,c:Color,style:=0.,angle:=0.,gain:=1.,ratio:=1.):
	var d:=eye.distance_to(p)
	if d<=12.:return
	r=minf(r,d*.102)
	c.a*=smoothstep(12.,53.,d)
	flames._write(1,p,r,r*ratio,gain,c,Color(style,0.,angle,p.x*.03+p.z*.001))

func _line(a:Vector3,b:Vector3,width:float,last:float,c:Color,gain:float):
	if eye.distance_squared_to(a)>225. and eye.distance_squared_to(b)>225.:
		flames._line(a,b,width,last,c,gain)

func _tip(event:Dictionary,t:float)->Vector3:
	return wing_path(event,t)*Vector3(1.18 if event.i%2 else -1.18,.06,8.7)

func _sparks(event:Dictionary,t:float,weight:float):
	for j in 11:
		var age:=fposmod(t+j*.047,.38)
		var birth:=t-age
		if birth<0. or birth>wing_split(event.i):continue
		var pose:=wing_path(event,birth)
		var seed_:float=j*1.76+event.i
		var travel:=(1.-exp(-age*4.))*.25
		var v:Vector3=pose.basis*Vector3(14.*sin(seed_*4.),18.*cos(seed_),16.+8.*cos(seed_*3.))+event.vel*(.8*exp(-.24*birth))
		var p:=pose*Vector3(1.18 if event.i%2 else -1.18,.06,8.7)+v*travel-Vector3.UP*17.*age*age
		var shade:=Color("ff8421" if j%3 else "ffde87").srgb_to_linear()
		_line(p,p-v*minf(.027,age),.09,.014,Color(shade,weight*(1.-age/.38)),3.)

func _plume(event:Dictionary,pose:Transform3D,speed:Vector3,side:float,k:int,t:float,width:float,life:float,n:int,opacity:float):
	var burn:=wing_split(event.i) if k<0 else BURN
	var dt:=life/n
	var head:=floori(t/dt)
	for j in range(mini(head,n+floori(burn/dt)),maxi(0,head-n)-1,-1):
		var birth:=j*dt
		if birth>burn:continue
		var age:=clampf((t-birth)/life,0.,1.)
		var seed_:=maxi(k,0)*17.+j*1.81
		var a:=opacity*(1.-smoothstep(.4,1.,age))*(1.-smoothstep(burn*.72,burn,birth))
		if a<.012:continue
		var p:=_tip(event,birth) if k<0 else _shard(pose,speed,side,k,birth)
		p+=Vector3(.88*sin(seed_*2.77)+2.8,.84*sin(seed_*1.8)+3.65*age,cos(seed_*4.71))*width*age
		var d:=eye.distance_to(p)
		if d<=12.:continue
		var r:=width*(.62+1.82*sqrt(age))*(1.+.22*sin(seed_*3.37))
		var soot_rgb:=Color("2c2632" if j%2 else "403944").srgb_to_linear()
		var span:=minf(r,d*.102)
		flames._write(2,p,span,span*.84,1.,Color(soot_rgb,.77*a*smoothstep(12.,53.,d)),Color(15.,0.,seed_+.56*age,p.x*.03+p.z*.001))
		if age<.37:
			var heat:=pow(1.-age/.37,2.)*a
			_lamp(p,r*.92,Color(1.,.086,.003,heat*.91),11.,seed_+age*2.,1.6,.94)
			if age<.16:_lamp(p,r*.53,Color(1.,.51,.051,heat*.78))
	if t<burn:
		var end:=maxf(0.,t-.056)
		var source:=_tip(event,t) if k<0 else _shard(pose,speed,side,k,t)
		var to:=_tip(event,end) if k<0 else _shard(pose,speed,side,k,end)
		var strength:=(1.-smoothstep(burn*.58,burn,t))*opacity
		_lamp(source,width*1.06,Color(1.,.413,.056,strength*.8))
		_line(source,to,width*.31,width*.038,Color(1.,.32,.025,strength),2.2)

func _fall(event:Dictionary,t:float):
	var slot:int=event.i
	var split:=wing_split(slot)
	var age:=t-split
	var u:=maxf(0.,age)
	var pose:=wing_path(event,minf(t,split))
	var speed:=_velocity(event,minf(t,split))
	# Angular momentum reverses the direction of the failing-side roll
	# as the five pieces separate around their own centres of mass.
	var side:=-1. if slot%2 else 1.
	var body:=_shard(pose,speed,side,0,u)
	var delta:=body-eye
	var d:=delta.length()
	var depth:=delta.dot(forward)
	var clear_factor:=1.-.65*smoothstep(.965,.999,depth/maxf(.01,d))*(1.-smoothstep(80.,400.,d))
	var fade:=(1.-smoothstep(1.92,2.46,u))*smoothstep(14.,45.,d)
	var in_range:=d<=5200. and body.y>=-15.
	var draw:=in_range and fade>.01 and depth>-(15.+u*(56.+.18*speed.length()))
	var sections:Array=pieces[slot]
	for i in 5:
		var node:Node3D=sections[i]
		node.visible=draw
		if not draw:continue
		var center:=_shard(pose,speed,side,i,u)
		var size:=fade*maxf(.0001,smoothstep(9.,29.,center.distance_to(eye)))
		var phase:=side*(u+.54*(1.-exp(-u*2.45)))
		var spin:=Basis(Panels.AXIS[i].normalized(),phase*Panels.RATE[i])
		var frame:=pose.basis*spin*Basis.from_scale(Vector3.ONE*size)
		node.transform=Transform3D(frame,center-frame*(Panels.PIVOT[i]*SPAN))
	if not in_range:return
	var weight:=clear_factor*smoothstep(14.,66.,d)*(1.-smoothstep(3200.,5100.,d))
	if weight<.01:return
	var lean:=flames.quiet or flames.level==0 or d>1500. or items.size()>3
	if t<split+.88:_plume(event,pose,speed,side,-1,t,2.97,.88,28 if lean else 56,.82*weight)
	if not lean and t<split+.38:_sparks(event,t,weight)
	var hot:=body if age>=0. else _tip(event,t)
	if age>=0.:
		_plume(event,pose,speed,side,0,u,3.94,1.09,19 if lean else 38,weight*.83)
		if not lean:
			_plume(event,pose,speed,side,2 if slot%2 else 1,u,1.76,.75,32,weight*.81)
			_plume(event,pose,speed,side,3,u,1.34,.62,24,weight*.64)
		if u<1.25:
			var core:=pose.origin+speed*(.21*(1.-exp(-u*4.8)))+Vector3.UP*6.*u
			var r:=minf(11.5,core.distance_to(eye)*.079*clear_factor)
			if r>.08:flames._fireball(core,r,u/1.25,slot+8)
	var pulse:=.47*exp(-t*10.)+.14 if age<0. else .83*exp(-age*4.6)
	var power:=pulse*weight*(.46 if flames.quiet else 1.)
	var radius:=5.3 if age<0. else 13.
	_lamp(hot,radius,Color(1.,.123,.007,power),11.,slot+t,1.42,.94)
	_lamp(hot,radius*.88,Color(1.,.604,.171,power*.81))
	if not flames.quiet:_lamp(hot,radius*1.32,Color(1.,.8,.485,power*.74),3.,-side*.09,1.,.48)
	if power>.035 and power/(d+38.)>bright and flames.lit<flames.flashes.size():
		bright=power/(d+38.)
		var lamp:OmniLight3D=flames.flashes[flames.lit]
		flames.lit+=1
		lamp.position=hot
		lamp.omni_range=radius*3.2
		lamp.light_energy=5.5*power
		lamp.show()
