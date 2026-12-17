extends RefCounted
## Aircraft-specific seals share the sortie clock and FX batches. There are
## no delayed callbacks, timers or references to the host beyond a frame.
var fired:=false
var _drop_time:=0.
var _heading:=Vector3.FORWARD
var strikes:=0
const Tracking=preload("res://magic/options/tracking.gd")
const REACH:=5300.
const NOVA:=.83
const VORTEX:=645.
const FALL:=2.52
const GOLD:=Color(1.,.64,.092)
const CORAL:=Color(1.,.195,.125)
const SKY:=Color(.115,.62,1.)
const MINT:=Color(.31,1.,.76)
const PLUM:=Color(.76,.18,1.)
const LILAC:=Color(.56,.45,1.)
const WHITE:=Color(1.,.92,.82)
const SILVER:=Color(.73,.93,1.)
const END:=[5.25,4.4,1.77,3.36]
class Spirit:
	var unit
	var at:=Vector3.ZERO
	var from:=Vector3.ZERO
	var born:=0.
	var duration:=1.
	var phase:=0.
	var relay:=false
	var mark=null
var spirits:Array[Spirit]=[]
var _axis:=Vector3.ZERO
var _committed:=false
var _span:=0.
var _ring:=Basis.IDENTITY

func clear():
	spirits.clear()
	_span=0.
	fired=false
	_committed=false
	strikes=0

func candidates(x,g)->Array:
	if g.host.sp_mode==7:
		# Commit to separate marks. Rechecking the whole battle for each
		# slot costs more than the rest of a frame on a crowded shoreline.
		var result:=[]
		var scores:=[]
		for u in g.enemies:
			if not x._live(u):continue
			var delta:Vector3=g.aim(u)-g.pos
			var score:=delta.length_squared()
			if score>2920.*2920. or delta.dot(g.front)<.36*sqrt(score):continue
			if u==g.target:score=-1.
			if result.size()==4 and score>=scores[3]:continue
			if not g.visible_contact(g.pos,u):continue
			var k:=scores.bsearch(score,false)
			scores.insert(k,score)
			result.insert(k,u)
			if result.size()>4:
				scores.pop_back()
				result.pop_back()
		return result
	var u=x._pick(g,g.pos,REACH if g.host.sp_mode==9 else 2290.,.64,true)
	return [u] if u else []

func cast(x,g,units:Array):
	match x._mode:
		7:
			for i in units.size():
				var spirit:=Spirit.new()
				spirit.unit=units[i]
				x._seen[spirit.unit]=true
				spirit.from=g.pos+g.front*13.
				spirit.at=spirit.from
				spirit.phase=TAU*i/4.+PI*.25
				spirit.born=.04*i
				spirit.duration=.48+spirit.at.distance_to(g.aim(spirit.unit))*.00053
				spirits.append(spirit)
			g.sound.play("magic",-10,1.39)
		8:
			_heading=Vector3(g.front.x,.0,g.front.z).normalized()
			var pick=x._pick(g,g.pos,2850.,.93,true)
			x._center=g.aim(pick) if pick else g.pos+g.front*1520.
			_ring=Basis(Vector3.RIGHT,-PI*.5)
			g.sound.play("switch",-11,.82)
		9:
			x._seed=units[0]
			_axis=(g.aim(x._seed)-g.pos).normalized()
			_ring=_facing(_axis)
			g.sound.play("switch",-10,1.12)
		10:
			x._center=g.aim(units[0])
			if not units[0].air:x._center+=Vector3.UP*22.
			_ring=Basis(Vector3.RIGHT,-PI*.39)
			g.sound.play("magic",-11,.62)

func tick(x,g,dt:float):
	match x._mode:
		7:_hunt(x,g)
		8:_rain(x,g)
		9:_comet(x,g)
		10:_eclipse(x,g,dt)
	if x._mode and x._age>=END[x._mode-7]:x.clear()

func _facing(dir:Vector3)->Basis:
	if dir.length_squared()<.0001:return Basis.IDENTITY
	return Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>.94 else Vector3.UP)

func _ray(b:Basis,a:float)->Vector3:
	return b.x*cos(a)+b.y*sin(a)

func _path(s:Spirit,b:Basis,goal:Vector3,t:float)->Vector3:
	var reach:=minf(156.,s.from.distance_to(goal)*.227)
	var loop:=_ray(b,s.phase+t*3.67)*reach*sin(t*PI)
	return s.from.lerp(goal,t*(.48+.52*t))+loop

func _relay(x,g,s:Spirit)->bool:
	if s.relay:return false
	var fresh=x._pick(g,s.at,1170.,-.18,false)
	if not fresh:return false
	s.unit=fresh
	x._seen[fresh]=true
	s.from=s.at
	s.born=x._age
	s.duration=.34+s.at.distance_to(g.aim(fresh))*.00049
	s.relay=true
	s.mark=null
	return true

func _hunt(x,g):
	for i in range(spirits.size()-1,-1,-1):
		var s:=spirits[i]
		if s.born>x._age:continue
		if not x._live(s.unit):
			if not _relay(x,g,s):spirits.remove_at(i)
			continue
		var goal:Vector3=g.aim(s.unit)
		var t:=clampf((x._age-s.born)/s.duration,0.,1.)
		if s.mark==null:
			# A relay starts a new approach. Keep steering a receding
			# contact, but let a crossing one force an early commitment.
			var offset:=goal-s.from
			var loss:=Tracking.loss(s.unit,-x._frame.z,offset,-.18 if s.relay else .36)
			if t>=.49-.17*loss:
				var ray:=offset.normalized()
				var drift:Vector3=s.unit.vel
				var away:=maxf(.0,drift.dot(ray))
				s.mark=goal+(drift*.17+ray*away*(.17+.17*loss))*s.duration
		var mark:Vector3=s.mark if s.mark!=null else goal
		var next:=_path(s,x._frame,mark,t)
		var end:bool=next.distance_to(goal)<=s.unit.radius+25.
		if not (g.visible_contact(s.at,s.unit) if end else g.clear_path(s.at,next)):
			spirits.remove_at(i)
			continue
		s.at=next
		var tint:=SKY if s.relay else GOLD
		var scale:=clampf(g.cam.position.distance_to(next)*.009,1.8,16.)
		var tip:=next
		for k in range(1,12):
			var v:=k/11.
			var tail:=_path(s,x._frame,mark,maxf(0.,t-v*.28))
			var width:=scale*(1.-v*.95)
			g.fx._line(0,tip,tail,width*.51,width*.37,Color(tint,.94-v*.74),2.36)
			g.fx._line(0,tip,tail,width*.13,width*.093,Color(WHITE,.9-v*.73),3.)
			tip=tail
		x._star(g.fx,next,scale*3.51,tint,1.,t*3.)
		g.fx._sprite(1,next,scale*1.45,WHITE,0.,3.)
		var size:=maxf(27.,g.pos.distance_to(mark)*.036)
		var a:float=s.phase+x._age*2.05
		for j in 3:
			var angle:=a+j*TAU/3.
			x._rim(g.fx,mark,x._frame,size,angle,1.42,8,size*.029,Color(tint,.82))
			var axis:=_ray(x._frame,angle)
			x._gem(g.fx,mark+axis*size,axis*size*.19,_ray(x._frame,angle+PI*.5)*size*.12,tint,.96)
		if not end and t<1.:continue
		if not end:
			spirits.remove_at(i)
			if not x._count:x._miss(g)
			continue
		var struck=s.unit
		s.at=goal
		g.sound.play("beam",-15,.88+.094*x._count)
		g.fx.burst(goal,9.)
		x._count+=1
		g.hurt(struck,83. if s.relay else 148.,false,true,false,false,false,goal)
		if not x._mode or g.cut:return
		if struck.alive or not _relay(x,g,s):spirits.remove_at(i)
	if spirits.is_empty():x.clear()

# Holding SP sweeps a row of five impact sites with the pilot's nose.
# Releasing freezes all sites. The falling stars never seek a moving unit.
func _rain(x,g):
	if not fired and Input.is_action_pressed("sp") and x._age<2.4 and not g.human:
		var u=x._pick(g,g.pos,2850.,.963,true)
		var ahead:Vector3=g.pos+g.front*1520.
		if u:ahead=g.aim(u)
		x._center=ahead
		_heading=Vector3(g.front.x,.0,g.front.z).normalized()
	else:
		if not fired:
			fired=true
			_drop_time=x._age
			g.sound.play("magic",-10.,.82)
	for i in 5:
		var site:Vector3=x._center+_heading*((i-2)*264.)
		site.y=maxf(site.y,g.sky.height_at(site.x,site.z)+23.)
		var until:float=.64+i*.183-(x._age-_drop_time) if fired else .92
		if until<-.37:continue
		var tone:=GOLD if fired else MINT
		x._rim(g.fx,site,_ring,169.,x._age,TAU,35,2.3,Color(tone,.84))
		x._star(g.fx,site,42.,tone,.63,x._age)
		if not fired:continue
		if until>0.:
			var at:=site+Vector3.UP*(until*until*1910.)
			g.fx._line(0,at,at+Vector3.UP*428.,19.,1.,tone,2.)
			x._star(g.fx,at,53.,WHITE,1.,x._age)
		elif i==strikes:
			strikes+=1
			g.fx.burst(site,22.)
			g.sound.play("explosion",-12.,.84+i*.061)
			for u in g.enemies.duplicate():
				if not x._live(u) or x._seen.has(u):continue
				var p:Vector3=g.aim(u)
				if site.distance_squared_to(p)>pow(169.+u.radius,2.) or not g.visible_contact(site+Vector3.UP*24.,u):continue
				x._count+=1
				x._seen[u]=true
				g.hurt(u,192.,false,true,false,false,false,p)
				if not x._mode or g.cut:return
			if strikes==5 and not x._count:x._miss(g)
	if fired and x._age-_drop_time>1.85:x.clear()

# Stop the luminous trail at the first ridge. A nearer target may move away
# during charge, exposing enemies lying farther along the original axis.
func _line_end(g,p:Vector3)->float:
	if g.clear_path(p,p+_axis*REACH):return REACH
	var lo:=0.
	var hi:=REACH
	for i in 11:
		var k:=(lo+hi)*.5
		if g.clear_path(p,p+_axis*k):lo=k
		else:hi=k
	return lo

func _pierce(x,g):
	var c:Vector3=x._center
	_span=_line_end(g,c)
	var list:=[]
	var depth:=[]
	for u in g.enemies:
		if not x._live(u):continue
		var delta:Vector3=g.aim(u)-c
		var t:=delta.dot(_axis)
		if t<0. or t>_span+u.radius:continue
		if (delta-_axis*t).length()>u.radius+31.:continue
		if not g.visible_contact(c,u):continue
		var k:=depth.bsearch(t,false)
		depth.insert(k,t)
		list.insert(k,u)
	g.sound.play("beam",-7,.67)
	for u in list:
		if not x._live(u):continue
		var goal:Vector3=g.aim(u)
		g.fx.burst(goal,13.)
		var strength:float=247.-31.*x._count
		x._count+=1
		g.hurt(u,strength,false,true,false,false,false,goal)
		if not x._mode or g.cut or x._count>=5:return
	if not x._count:
		g.feedback="MISSED"
		g.hit_time=.65

func _comet(x,g):
	var t:float=x._age
	if t<NOVA:
		# Lock the beam to a point in the world before the final chime.
		if t<.17 and not _committed and x._live(x._seed):
			var offset:Vector3=g.aim(x._seed)-x._center
			var loss:=Tracking.loss(x._seed,-x._frame.z,offset,.64)
			_committed=t>=.17-.125*loss
			if not _committed:
				_axis=offset.normalized()
				_ring=_facing(_axis)
		var k:=smoothstep(.0,NOVA,t)
		var center:Vector3=x._center+_axis*118.
		for i in 6:
			var a:=i*TAU/6.+t*2.9
			var v:=_ray(_ring,a)
			var point:=center+v*(64.-38.*k)
			x._rim(g.fx,center,_ring,64.-38.*k,a-.74,.69,8,.7,Color(CORAL,.79))
			x._gem(g.fx,point,v*7.4,_ray(_ring,a+PI*.5)*3.7,GOLD,.95)
			x._star(g.fx,point,7.,GOLD,.8,a)
		x._star(g.fx,center,k*27.,GOLD,k*.84,t)
		if t>.17 and not x._next:
			x._next=1.
			g.sound.play("magic",-13,1.4)
		return
	if x._next<2.:
		x._next=2.
		_pierce(x,g)
		if not x._mode or g.cut:return
	var life:=clampf((t-NOVA)/.9,0.,1.)
	var glow:=1.-smoothstep(.02,.96,life)
	var head:Vector3=x._center+_axis*minf(18.,_span)
	var tip:Vector3=x._center+_axis*_span
	# The thin white core fades first, leaving a rotating pair of tails.
	var fade:=glow*smoothstep(16.,52.,g.cam.position.distance_to(head))
	g.fx._line(0,head,tip,5.*glow,39.*glow,Color(CORAL,fade*.33),1.77)
	g.fx._line(0,head,tip,1.3*glow,14.*glow,Color(GOLD,fade*.84),2.93)
	g.fx._line(0,head,tip,.32*glow,5.*glow,Color(WHITE,fade*glow),4.33)
	for arm in 2:
		var prev:=head
		var tint:=CORAL if arm else GOLD
		for j in range(1,47):
			var k:=j/46.
			var r:=(24.+81.*life)*smoothstep(0.,.14,k)
			var v:=_ray(_ring,arm*PI+k*15.1-t*6.)
			var point:=head.lerp(tip,k)+v*r
			g.fx._line(0,prev,point,.51+k*4.,.63+k*4.,Color(tint,.91*glow),2.1)
			if j%4==0:x._star(g.fx,point,11.+22.*k,tint,.82*glow,t)
			prev=point
	for j in 4:
		var k:=.092+j*.17+life*.22
		var center:=head.lerp(tip,k)
		x._rim(g.fx,center,_ring,54.+175.*life,t,TAU,26,1.+k*2.,Color(GOLD,.61*glow))

func _pull(x,g,dt:float):
	var c:Vector3=x._center
	var power:=smoothstep(0.,.49,x._age)
	for u in g.enemies:
		if not u.air or not x._live(u) or u==g.boss:continue
		if not g.light(u) and not u.kind in ["CROWN","GUARD"]:continue
		var delta:Vector3=c-u.pos
		var d:=delta.length_squared()
		if d>VORTEX*VORTEX or d<68.*68.:continue
		if not g.visible_contact(c,u):continue
		var influence:float=(1. if g.light(u) else .29)*power
		var tangent:=Vector3.UP.cross(delta)
		var shift:Vector3=(delta*.92+tangent*.51).limit_length(249.)*influence*dt
		var point:Vector3=u.pos+shift
		if point.y<g.sky.height_at(point.x,point.z)+115. or not g.clear_path(u.pos,point):continue
		u.pos=point

func _collapse(x,g):
	var c:Vector3=x._center
	g.sound.play("pulse",-9,.74)
	g.fx.burst(c,19.)
	var caught:=[]
	for u in g.enemies:
		if not x._live(u) or g.aim(u).distance_squared_to(c)>327.*327.:continue
		if g.visible_contact(c,u):caught.append(u)
	caught.sort_custom(func(a,b):return g.aim(a).distance_squared_to(c)<g.aim(b).distance_squared_to(c))
	for u in caught:
		if not x._live(u):continue
		var point:Vector3=g.aim(u)
		var strength:=163.-92.*smoothstep(61.,327.,c.distance_to(point))
		x._count+=1
		g.hurt(u,strength,false,true,false,false,false,point)
		if not x._mode or g.cut or x._count>=6:return
	if not x._count:
		g.feedback="MISSED"
		g.hit_time=.65

func _eclipse(x,g,dt:float):
	var t:float=x._age
	var center:Vector3=x._center
	if t<FALL:
		_pull(x,g,dt)
		if t>1.88 and x._next==0.:
			g.sound.play("switch",-13,.87)
			x._next=1.
	elif x._next<2.:
		x._next=2.
		_collapse(x,g)
		if not x._mode or g.cut:return
	var open:=smoothstep(.0,.48,t)
	var close:=smoothstep(1.87,FALL,t)
	var pulse:=smoothstep(FALL,FALL+.76,t)
	var fade:=open*(1.-pulse)
	var r:=VORTEX*open*(.82-.74*close)+pulse*307.
	var spin:=.84*t+close*2.47
	var tint:=PLUM.lerp(CORAL,close)
	g.fx._sprite(1,center,r,Color(LILAC,fade*.12),0.,2.,1.,spin,1.95)
	for j in 3:
		var prev:=center
		var offset:=j*TAU/3.+spin
		for i in range(1,38):
			var k:=i/37.
			var a:=offset+7.38*k
			var q:=_ray(_ring,a)
			var point:=center+q*(r*k)+_ring.z*(r*k*.19*cos(k*PI*2.+t*2.))
			var w:=1.67+k*2.04
			g.fx._line(0,prev,point,w,w,Color(SILVER.lerp(tint,k),(.85-.4*k)*fade),1.91)
			if i%7==0:
				x._star(g.fx,point,12.+k*8.,LILAC,fade,a)
				x._gem(g.fx,point,q*17.,_ray(_ring,a+PI*.5)*8.,tint,fade)
			prev=point
	var inner:=28.+close*29.+pulse*176.
	for i in 2:
		var a:=i*PI+spin
		x._rim(g.fx,center,x._frame,inner,a,2.71,20,2.67,Color(LILAC,fade))
		x._rim(g.fx,center,x._frame,inner*.81,a+.26,2.08,17,1.17,Color(SILVER,fade*.8))
	x._star(g.fx,center,inner*1.44,tint,fade,spin)
	if t>=FALL:g.fx._sprite(1,center,pulse*731.,Color(CORAL,fade*.72),5.,2.)
