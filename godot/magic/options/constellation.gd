extends RefCounted
## Crystal familiars are solid, bank with the airplane and run on sortie
## time. Only the luminous edges and trails use the shared particle batches.
const Tracking=preload("res://magic/options/tracking.gd")
const ICE=[Color("28dcff"),Color("708aff"),Color("59ffdb")]
const SUN=[Color("ff743a"),Color("ffbe28"),Color("ff459b"),Color("ff9138")]
var mode:=0
var phase:=-1
var age:=0.
var emitted:=0
var contacts:Array=[]
var bodies:Array[MeshInstance3D]=[]
var trail:Array=[]
var crystal:Mesh

func clear():
	for node in bodies:
		if is_instance_valid(node):
			node.visible=false
			node.queue_free()
	bodies.clear()
	trail.clear()
	contacts.clear()
	fleet.clear()
	held=false
	hold_time=0.
	mode=0
	age=0.
	emitted=0

func _live(u)->bool:
	return u and u.alive and not u.friend and not u.offline and not u.retreat

func candidates(g)->Array:
	if g.human or g.duo.recall or g.phase_done or g.cut:return []
	var bits:bool=g.host.sp_mode==1
	var cap:=1
	if bits and (energy<1. or fleet.size()>=6):return []
	var radius:=2150. if bits else 3350.
	var arc:=.23 if bits else .79
	var wanted:=[]
	var dist:=[]
	for u in g.enemies:
		if not _live(u):continue
		var v:Vector3=g.aim(u)-g.pos
		var d:=v.length_squared()
		if d>radius*radius or v.dot(g.front)<sqrt(d)*arc:continue
		if u==g.target:d=-1.
		if dist.size()==cap and d>=dist.back():continue
		if not g.visible_contact(g.pos,u):continue
		var slot:=dist.bsearch(d)
		wanted.insert(slot,u)
		dist.insert(slot,d)
		if wanted.size()>cap:
			dist.pop_back()
			wanted.pop_back()
	return wanted

# Facets have alternating enamel and metal faces. Use one mesh for every
# crystal in this sortie, including the larger prisms.
func _mesh()->Mesh:
	if crystal:return crystal
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces:=[Color("2d6694"),Color("57d3ed"),Color("fff1b5"),Color("123762")]
	for i in 4:
		var a:=Vector3(.55,0.,0.).rotated(Vector3.FORWARD,PI*.5*i)
		var b:=a.rotated(Vector3.FORWARD,PI*.5)
		for tip in [Vector3.FORWARD*1.36,Vector3.BACK*1.99]:
			s.set_color(faces[i])
			s.add_vertex(a)
			s.add_vertex(b)
			s.add_vertex(tip)
	var mat:=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	s.set_material(mat)
	crystal=s.commit()
	return crystal

func cast(g,units:Array):
	if not units:return
	if g.host.sp_mode==1:
		launch_bit(g,units[0])
		return
	clear()
	held=Input.is_action_pressed("sp")
	prism_focus=g.aim(units[0])
	prism_axis=g.pos.direction_to(prism_focus)
	contacts=units.duplicate()
	mode=g.host.sp_mode
	phase=g.phase
	for i in 4:
		var body:=MeshInstance3D.new()
		body.mesh=_mesh()
		body.visible=false
		body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(body)
		bodies.append(body)
	g.sound.play("switch",-10,1.33 if mode==1 else .8)

func _animate(g,i:int,b:Basis,open:float):
	var bits:=mode==1
	var side:float=1. if i%2==0 else -1.
	var lane:=floori(i*.5)
	var spin:float=age*(2.9 if bits else 1.6)+lane*1.5
	var color:Color=ICE[lane] if bits else SUN[i]
	var offset:=Vector3(side*(16.-lane*3.+sin(spin)*1.5),-2.+lane*6.2+cos(spin)*1.3,-5.-lane*3.) if bits else Vector3(side*(12.-lane*4.),1.+lane*11.,-15.)
	var p:Vector3=g.hero.position+b*Vector3(side*3.,.45,1.).lerp(offset,open)
	var tilt:=b.rotated(b.z,side*(.62-.37*lane+sin(spin)*.21)).rotated(b.x,.93 if bits else 1.36)
	tilt=tilt.rotated(tilt.z,.52+sin(spin)*.3)
	var size:=maxf(.001,open*(.94 if bits else 1.7))
	var body:=bodies[i]
	body.transform=Transform3D(tilt.scaled(Vector3.ONE*size),p)
	body.visible=open>.01
	var from:=p-tilt.z*size*1.36
	var tip:=p+tilt.z*size*1.99
	# Two swept fins on each bit peel away while the center turns.
	if bits:
		for side_fin in [-1.,1.]:
			var wing:Vector3=tilt.x*size*side_fin
			var elbow:=p+wing*1.21+tilt.z*size*.55
			var end:=p+wing*1.67+tilt.z*size*1.81
			g.fx._line(0,from,elbow,.066,.175,color,1.37)
			g.fx._line(0,elbow,end,.21,.018,color,1.51)
			g.fx._line(0,elbow,p,.09,.025,Color(color,.5),1.7)
	var old:=Vector3.ZERO
	for j in 13:
		var ray:=tilt.x.rotated(tilt.z,float(j)*TAU/12.+spin*side)
		var point:=p+ray*size*(1.28 if j%3==0 else 1.09)+tilt.z*size*sin(float(j)*TAU/12.+spin)*.5
		if j:g.fx._line(0,old,point,.085,.085,Color(color,.82),1.9)
		if j%3==0 and j<12:
			var corner:=p+tilt.x.rotated(tilt.z,float(j)*TAU/12.)*size*.55
			g.fx._line(0,from,corner,.04,.105,color,1.85)
			g.fx._line(0,corner,tip,.105,.03,color,1.78)
		old=point
	g.fx._sprite(1,from,size*1.62,Color(color,.57),3.,1.,1.,spin,1.2)
	g.fx._line(0,tip,tip+b.z*size*6.,size*.23,.02,Color(color,.67),1.38)
	if not bits:
		# A rotating diamond gathers the four prism lights into a single star.
		var angle:=i*PI*.5+age*1.6
		var center:Vector3=g.hero.position-b.z*36.+b.y*7.
		var orbit:=center+b.x.rotated(b.z,angle)*size*3.6
		var other:=center+b.x.rotated(b.z,angle+PI*.5)*size*3.6
		g.fx._line(0,p,orbit,.115,.31,Color(color,.7*open),1.72)
		g.fx._line(0,orbit,other,.19,.16,Color(color,.83*open),1.91)
		g.fx._sprite(1,orbit,size*2.,Color(color,.7),3.,1.)

# One launch buys one crystal. Launches can overlap, but a crystal never
# changes its assigned contact and never shares a firing timer.
const CAPACITY:=6.
const RECOVER:=.625
var energy:=CAPACITY
var rest:=0.
var spent:=0
var fleet:Array=[]
var prism_axis:=Vector3.ZERO
var prism_focus:=Vector3.ZERO
var held:=false
var hold_time:=0.

func refill(amount:=CAPACITY):
	energy=minf(CAPACITY,energy+amount)
	rest=0.

func launch_bit(g,u):
	if energy<1. or fleet.size()>=6 or not _live(u):return
	if mode!=1:
		clear()
		mode=1
		phase=g.phase
	energy=maxf(.0,energy-1.)
	rest=.88
	spent+=1
	var body:=MeshInstance3D.new()
	body.mesh=_mesh()
	body.visible=false
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(body)
	bodies.append(body)
	contacts.append(u)
	fleet.append({"body":body,"unit":u,"t":0.,"wave":0,"slot":(spent-1)%6,
		"from":g.pos,"mark":null,"ray":null,"hit":false})
	g.sound.play("switch",-13.,1.03+.064*float(spent%6))

func _bits(g,dt:float):
	for j in range(fleet.size()-1,-1,-1):
		var bit:Dictionary=fleet[j]
		var body:MeshInstance3D=bit.body
		var u=bit.unit
		bit.t+=dt
		var time:float=bit.t
		var slot:int=bit.slot
		var side:=1. if slot%2==0 else -1.
		var tint:Color=ICE[slot/2]
		var live:bool=_live(u) and u in g.enemies
		var source:Vector3=g.hero.position
		var frame:Basis=g.hero.basis.orthonormalized()
		var desired:Vector3=g.aim(u) if live else source+g.front*480.
		var angle:=time*2.6+.98*slot
		var arm:=Vector3(side*(24.+slot*5.+cos(angle)*8.),14.+sin(angle)*15.,-23.-slot*6.)
		var anchor:Vector3=source+frame*arm
		var open:=smoothstep(.0,.25,time)*(1.-smoothstep(2.08,2.52,time))
		var q:Vector3=source.lerp(anchor,open)
		var aim:Vector3=bit.mark if bit.mark!=null else desired
		var turn:Vector3=q.direction_to(aim)
		var axis:=Basis.looking_at(turn,Vector3.RIGHT if absf(turn.y)>.97 else Vector3.UP) if turn.length_squared()>.99 else frame
		axis=axis.rotated(axis.z,angle)
		var size:=maxf(.001,open*1.26)
		body.transform=Transform3D(axis.scaled(Vector3.ONE*size),q)
		body.visible=open>.01
		for sign_ in [-1.,1.]:
			var a:Vector3=q+axis.x*size*sign_*1.23+axis.z*size
			g.fx._line(0,q-axis.z*size,a,.088,.18,tint,1.9)
			g.fx._line(0,a,a+axis.z*size*2.,.18,.01,tint,1.44)
		g.fx._sprite(1,q,1.36*size,tint,3.,1.)
		if bit.from.distance_to(q)<90.:g.fx.streak(bit.from,q,.38,tint)
		bit.from=q
		# Each pulse takes a fresh mark. A bit can still swivel toward
		# a distant crossing, but loses sideways lead on a close pass.
		var beat:float=.46+bit.wave*.68
		if live and bit.wave<3 and time>=beat-.235 and bit.mark==null:
			var offset:=desired-source
			var loss:=Tracking.loss(u,g.front,offset,.23)
			var drift:Vector3=u.vel
			if loss>0.:
				var across:=drift.slide(offset.normalized())
				var sweep:=across.length()/offset.length()
				drift-=across*loss*lerpf(.3,1.,smoothstep(.08,.20,sweep))
			bit.mark=desired+drift*.095
		if bit.mark!=null:
			var spot:Vector3=bit.mark
			g.fx._sprite(1,spot,11.,tint,5.,2.)
		if bit.wave<3 and time>=beat:
			bit.wave+=1
			emitted+=1
			if live and bit.mark!=null and q.distance_to(desired)<2420. and q.direction_to(desired).dot(g.front)>-.06 and g.visible_contact(q,u):
				var end:Vector3=bit.mark
				var struck:bool=end.distance_to(desired)<u.radius+16.
				bit.ray=[time,q,desired if struck else end]
				g.sound.play("beam",-19.,1.18+.065*slot)
				if struck:
					bit.hit=true
					g.hurt(u,22.,false,true,false,false,false,desired)
					if g.cut or not mode:return
			bit.mark=null
			if bit.wave==3 and not bit.hit and live and g.hit_time<=0.:
				g.feedback="MISSED"
				g.hit_time=.48
		if bit.ray:
			var ray:Array=bit.ray
			var opacity:=1.-smoothstep(.01,.195,time-ray[0])
			g.fx._line(0,ray[1],ray[2],.27,2.6,Color(tint,opacity),2.75)
			g.fx._sprite(1,ray[2],22.,Color(tint,opacity),3.,1.)
		if time>=2.52:
			body.queue_free()
			fleet.remove_at(j)
			bodies.remove_at(j)
			contacts.remove_at(j)
	if not fleet:clear()

func _pulse(g,i:int):
	var u=contacts[0]
	if not _live(u) or u not in g.enemies:return
	var a:=bodies[i].position
	var p:Vector3=g.aim(u)
	var offset:Vector3=p-prism_focus
	var hot:bool=g.front.dot(prism_axis)>.935 and offset.length()<u.radius+32. and g.visible_contact(a,u)
	if not g.clear_path(a,prism_focus) and not hot:return
	trail.append([i,age,p if hot else prism_focus,SUN[i]])
	g.sound.play("beam",-11,.74+.083*i)
	if hot:g.hurt(u,88.+hold_time*28.,false,true,false,false,false,p)
	else:
		g.feedback="MISSED"
		g.hit_time=.55

func tick(g,dt:float):
	if g.host.sp_mode==1:
		rest=maxf(0.,rest-dt)
		if rest<=0.:energy=minf(CAPACITY,energy+dt*RECOVER)
	if not mode:return
	if mode!=g.host.sp_mode or g.cut or g.down or g.phase_done or g.phase!=phase:
		clear()
		return
	if mode==1:
		age+=dt
		_bits(g,dt)
		return
	var bits:=false
	var span:=1.42
	if held and Input.is_action_pressed("sp") and hold_time<1.32:
		hold_time=minf(1.32,hold_time+dt)
		age=minf(.39,age+dt)
		var u=contacts[0]
		if _live(u):
			# Holding can steer the mark only while it stays in the cone.
			# Recentering before release can pick it up again.
			var point:Vector3=g.aim(u)
			var axis:Vector3=g.pos.direction_to(point)
			var loss:=Tracking.loss(u,g.front,point-g.pos,.947)
			if g.front.dot(axis)>.947+.026*loss:
				prism_focus=point
				prism_axis=axis
	else:
		held=false
		age+=dt
	if g.cut or g.down or g.phase_done or g.phase!=phase or age>=span+dt:
		clear()
		return
	var open:=smoothstep(0.,.38,age)*(1.-smoothstep(span-.33,span,age))
	var frame:Basis=g.hero.basis.orthonormalized()
	for i in bodies.size():_animate(g,i,frame,open)
	while emitted<4:
		var next:float=.54+emitted*.09
		if age<next:break
		_pulse(g,emitted)
		emitted+=1
		if g.cut or g.down or g.phase_done:
			clear()
			return
	for i in range(trail.size()-1,-1,-1):
		var shot:Array=trail[i]
		var f:float=(age-shot[1])/(.24 if bits else .46)
		if f>=1.:
			trail.remove_at(i)
			continue
		var a:Vector3=bodies[shot[0]].position
		var p:Vector3=shot[2]
		var color:Color=shot[3]
		var width:=.46 if bits else 1.1
		g.fx._line(0,a,p,width*(1.-f*.7),width*5.,Color(color,1.-f),2.3)
		g.fx._line(0,a,p,width*.24,width*1.1,Color(Color.WHITE,1.-f),1.7)
		var mid:=a.lerp(p,f*.85+.05)
		g.fx._sprite(1,mid,width*16.,Color(color,1.-f),3.,3.,.54,f*TAU)
		g.fx._sprite(1,a,width*5.,Color(color,1.-f),3.,3.,1.,age*3.)
		g.fx._sprite(1,p,width*77.,Color(color,(1.-f)*.78),3.,7.,.74,age*2.)
		if not bits:g.fx._sprite(1,p,35.+f*115.,Color(color,(1.-f)*.55),5.,3.)
	if age>=span:clear()
