extends RefCounted
## World-space wing samples remain behind the jet while it rolls. The
## outside panels use exactly the same pivots as the navigation lights.
const STEP:=1./60.
const LIFE:=.275
const CAP:=18
class Track:
	var tick:=0
	var start:=.0
	var tip:=Vector3.ZERO
	var time:=-INF
	var path:=PackedVector3Array()

	func _init():path.resize(CAP)

	func push(t:float,p:Vector3):
		var dt:=t-time
		if tick==0 or dt<0. or dt>.45000001 or p.distance_to(tip)>800.*dt+10.:
			start=t
			tick=1
			path[0]=p
		elif dt==0.:
			if absf(start+(tick-1)*STEP-t)<.00000001:path[(tick-1)%CAP]=p
		else:
			var end:=floori((t-start+.00000001)/STEP)
			tick=maxi(tick,end-CAP+1)
			while tick<=end:
				var k:=clampf((start+tick*STEP-time)/dt,0.,1.)
				path[tick%CAP]=tip.lerp(p,k)
				tick+=1
		tip=p
		time=t

var tracks:=[Track.new(),Track.new()]
var age:=-1.
var marker:MeshInstance3D
var silk:=Color("fff6e7").srgb_to_linear()
var bank_time:=-INF
var flares:Array[Dictionary]=[]
var previous:=false
var orbiters:=0
var rng:=RandomNumberGenerator.new()

func _init():
	rng.seed=3187

func clear():
	if marker:marker.hide()
	for track in tracks:track.tick=0
	age=-1.
	previous=false
	orbiters=0
	flares.clear()

func _random(length:float)->Vector3:
	var angle:=TAU*rng.randf()
	var y:=2.*rng.randf()-1.
	var x:=sqrt(maxf(.0,1.-y*y))
	return Vector3(cos(angle)*x,y,sin(angle)*x)*length

func _release(t:float,kind:int,p:Vector3,v:Vector3,color:Color):
	if flares.size()>=70:flares.pop_front()
	flares.append({"birth":t,"kind":kind,"pos":p,"vel":v,"color":color,"phase":rng.randf()*TAU,"spin":rng.randf()*3.})

func erase(g,s):
	_release(g.duo.simulation_time,3,s.p,_random(18.),s.color.srgb_to_linear())

func _particles(f,g):
	var res:Dictionary=g.duo.bank_result
	if res and res.at!=bank_time:
		bank_time=res.at
		if f.clock-bank_time<.12:
			for i in int(res.units)*8:
				_release(bank_time,7,g.hero.global_position,g.jet_ai.vel*.98+_random(11.+rng.randf()*9.),f.dye(0x72ffd2))
	for i in range(flares.size()-1,-1,-1):
		var item:=flares[i]
		var duration:=.76 if item.kind==7 else .424 if item.kind==3 else .53
		var u:float=(f.clock-item.birth)/duration
		if u>=1. or u<0.:
			flares.remove_at(i)
			continue
		var pos:Vector3=item.pos+item.vel*duration*u
		if item.kind==3:
			f.lamp(pos,24.*(.69+u),item.color,pow((1.-u)*.89,2.),3.,6.,.74,item.phase*.15)
		elif item.kind==7:
			f.card(pos,.38,item.color,(1.-u)*.92,7.,1.,.36+.8*absf(sin(item.phase+u*8.43)),item.phase+u*item.spin)
		else:f.lamp(pos,127.*smoothstep(.0,1.,u),item.color,(1.-u)*.53,5.,3.)

func _mark(f,g):
	if marker:marker.hide()
	orbiters=0
	var u=g.duo.mark
	if not g.human or not u or not u.alive or g.duo.window<=0.:
		previous=false
		return
	var p:Vector3=g.aim(u)
	if not previous:
		previous=true
		_release(f.clock,5,p,Vector3.ZERO,f.dye(0xffbe48))
	var dir:Vector3=g.pos-p
	var distance:=dir.length()
	if distance<=u.radius+10.:return
	if not marker:
		marker=MeshInstance3D.new()
		marker.name="RelaySeal"
		marker.mesh=g.magic.stamp.mesh
		marker.material_override=g.magic.stamp.material_override.duplicate()
		marker.material_override.set_shader_parameter("tint",Color("ffc449" if f.pilot else "ffbc61"))
		marker.material_override.render_priority=2
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.fx.add_child(marker)
	var enter:=smoothstep(4.08,4.5,g.duo.window)
	var scale:=minf(distance*.43,u.radius*3.85+14.)*(1.+enter*.44)
	var orientation:=Basis(Quaternion(Vector3.BACK,dir.normalized()))*Basis(Vector3.BACK,f.clock*.71)
	marker.global_transform=Transform3D(orientation*scale,p)
	marker.material_override.set_shader_parameter("intensity",.54*smoothstep(0.,.32,g.duo.window)*smoothstep(90.,270.,distance))
	marker.show()

func _orbit(f,g):
	if not g.human or g.spirit<1.:return
	orbiters=clampi(floori(g.spirit),0,3)
	var a:float=1.-g.pilot.seal
	for i in orbiters:
		var phase:float=f.clock*2.26+i*TAU/orbiters
		for j in 8:
			var angle:=phase-.074*j
			var u:=1.-j/8.
			var tip:Vector3=g.pilot.global_position+g.rider.basis*Vector3(1.13*cos(angle),-.08+.23*sin(angle*2.),.78*sin(angle))
			f.lamp(tip,.104*u,f.dye(0xffcf67),a*u*.85,0.,1.)
			if not j:
				f.card(tip,.062,Color.WHITE,a,1.,2.)
				f.lamp(tip,.31,f.dye(0xffb429 if f.pilot else 0xff294b),a*.66,3.,2.,1.,f.clock*2.)

func _clearance(f,p:Vector3)->float:
	var delta:Vector3=p-f.eye
	return smoothstep(.9,6.,delta.dot(f.sight))*smoothstep(2.,8.,delta.length())

func _ribbon(f,track:Track,tint:Color,gain:float):
	var head:=track.tip
	var width:=.138
	var alpha:=gain*_clearance(f,head)
	for k in range(track.tick-1,maxi(0,track.tick-CAP)-1,-1):
		var dt:float=f.clock-track.start-k*STEP
		if dt>LIFE:break
		if dt<=.00000001:continue
		var p:=track.path[k%CAP]
		var u:=dt/LIFE
		var w:=.138+.19*u
		var a:=gain*_clearance(f,p)*pow(1.-u,1.63)
		var v:=minf(a,alpha)
		if v>.006:
			f.line(head,p,width,tint,.57*v,1.74,w)
			f.line(head,p,width*.29,silk,.82*v,1.58,w*.29)
		head=p
		width=w
		alpha=a

func _collar(f,basis:Basis,u:float,tint:Color,gain:float):
	var span:=1.-pow(1.-u,2.)
	var radius:float=tracks[0].tip.distance_to(tracks[1].tip)*(.33+.62*span)
	var center:Vector3=tracks[0].tip.lerp(tracks[1].tip,.5)
	var power:=gain*(1.-smoothstep(.09,1.,u))
	for side in [-1.,1.]:
		var prev:=.0
		var last:=Vector3.ZERO
		for i in 15:
			var angle:=(i/7.-1.)*1.15
			var r:=radius*(1.+.021*cos(7.*angle+5.*u))
			var p:=center+basis*Vector3(side*r*cos(angle),r*.81*sin(angle),u*8.-.97*cos(2.*angle))
			var opacity:=power*_clearance(f,p)*(1.-smoothstep(.48,1.15,absf(angle)))
			var a:=minf(prev,opacity)
			if a>.006:
				f.line(last,p,.43,tint,a*.16,1.28)
				f.line(last,p,.095,silk,a*.49,1.62)
			prev=opacity
			last=p

func draw(f,g):
	_mark(f,g)
	_orbit(f,g)
	_particles(f,g)
	if g.overdrive<=0. or not g.hero.visible or g.human or g.duo.recall:
		if age>=0.:
			for track in tracks:track.tick=0
			age=-1.
		return
	var next:=maxf(.0,.70+.4*g.duo.banked-g.overdrive)
	if next<age:
		for track in tracks:track.tick=0
	age=next
	var tint:Color=f.dye(0xffb833 if f.pilot else 0xff254b)
	var gain:=(.78+.22*clampf((g.duo.banked-1)*.5,0.,1.))*smoothstep(0.,.15,g.overdrive)*(.57 if f.quiet else 1.)
	for i in 2:
		tracks[i].push(f.clock,g.hero.to_global(g.Aircraft.wingtip(g.hero,2*i-1)))
	if not f.quiet and age<.225:_collar(f,g.hero.global_basis,age/.225,tint,gain)
	for track in tracks:
		_ribbon(f,track,tint,gain)
		var shine:=gain*_clearance(f,track.tip)
		if shine>.01:
			var pulse:=.0 if f.quiet else 1.-smoothstep(.012,.19,age)
			f.lamp(track.tip,.69+.49*pulse,tint,shine*(.28+.19*pulse))
			f.lamp(track.tip,.37+.42*pulse,silk,shine*.57,3.,0.,.73)
