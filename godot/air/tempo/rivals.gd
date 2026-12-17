extends RefCounted
## Only existing pilots on the long air route can offer these casts. A
## cast owns the warning channel, never the player's target or controls.
const Evasion=preload("res://air/evasion.gd")
const SPACING:=.81
const REACH:=273.
const SWEEP:=2.14
var marks=preload("res://air/tempo/marks.gd").new()
var live:=false
var paired:=false
var gaze:=false
var quiet:=.0
var focus:=.0
var release_point:=Vector3.ZERO
const HOLD:=1.5
const REPLY:=1.56
var age:=0.
var wait:=0.
var crossing:=0.
var center:=Vector3.ZERO
var axis:=Basis.IDENTITY
var pilots:Array=[]
var trail:Array[Dictionary]=[]
var magic_loss:=.0
var touched:=false
var before:=Vector3.ZERO
var human:=false
var starts:=0
var counters:=0
var escapes:=0

func prepare(g):
	paired=g.air.scene=="knight"
	gaze=g.air.scene=="sentry"
	wait=2.65
	# Leave the first warning channel for the named pilot. Shots already
	# in flight are never deleted; non-player duels can still play out.
	g.cues.next_pair=maxf(g.cues.next_pair,g.cues.t+wait+.15)
	g.cues.next_shot=maxf(g.cues.next_shot,g.cues.t+wait+.15)
	marks.preview(g,paired,gaze)

func clear():
	marks.clear()
	live=false
	pilots.clear()
	trail.clear()

func _eligible(g,u)->bool:
	return u and u.alive and not u.retreat and not u.offline and u.guard>.0 and u.pos.distance_squared_to(g.pos)<4800.*4800.

func _offer(g):
	if g.sigil.active or g.incoming or g.inbound or g.cues.source or g.beam_time>0. or g.duo.recall or g.return_t>0. or g.detach>0.:return
	var team:Array=[]
	for u in g.enemies:
		if u.kind!="GUARD" or not _eligible(g,u):continue
		if paired:
			if u.name_ in ["KNIGHT 01","KNIGHT 02"]:team.append(u)
		elif u.name_==("SENTRY 01" if gaze else "PEREGRINE"):
			team.append(u)
	if team.size()!=(2 if paired else 1):return
	pilots=team
	age=.0
	starts+=1
	touched=false
	live=true
	magic_loss=.0
	human=g.human
	before=g.pos
	wait=14.5 if paired else 12.
	quiet=.0
	focus=3.48+(.48 if g.host.difficulty==0 else .0)
	crossing=focus+REPLY if gaze else 2.96+(.44 if g.host.difficulty==0 else .0)
	axis=_basis(g)
	center=g.pos-axis.z*maxf(84.,g.velocity.length()*crossing)
	if paired and axis.x.dot(pilots[1].pos-pilots[0].pos)<0.:pilots.reverse()
	g.sigil._delay=6.7
	g.calls.once(g,"airVice" if paired else "airGaze" if gaze else "airWake")
	g.sound.play("magic",-9.,.74 if paired else 1.11)

func _basis(g)->Basis:
	var f:Vector3=g.velocity.normalized() if g.velocity.length_squared()>4. else g.front.normalized()
	return Basis.looking_at(f,Vector3.UP if absf(f.y)<.99 else Vector3.FORWARD)

func _finish(g,broken:bool):
	if not touched:
		if broken:counters+=1
		else:escapes+=1
		for u in pilots:
			if not u.alive:continue
			Evasion.expose(g,u)
			u.delay=maxf(u.delay,2.9 if broken else 1.9)
			u.body.set_meta("window_until",g.duo.simulation_time+(2.8 if broken else 1.8))
			u.motion.opening=maxf(u.motion.opening,2.8 if broken else 1.8)
		g.duo.charge(g,10. if broken else 5.)
		g.announced(("打断" if broken else "闪过")+("双骑合剪" if paired else "绿瞳凝视" if gaze else "逐风印")+"    /    追击机会",1.26)
		if broken:g.sound.play("magic",-7.,1.57)
	clear()

func strike(g,u,loss:float,magic:bool,broken:bool):
	if not live or u not in pilots or touched:return
	if magic and not gaze:magic_loss+=loss
	if broken or magic_loss>=14.:_finish(g,true)

func _damage(g):
	if touched or g.invulnerable>0. or g.duo.recall:return
	touched=true
	g.damaged(10. if paired else 8. if gaze else 7.,"VICE" if paired else "GAZE" if gaze else "WAKE",pilots[0].pos)

func _wake(g,old:float,travel:bool):
	if trail.size()<3 and age>=trail.size()*SPACING:
		# Freeze the center at the instant of inscription. A change of
		# direction, a burst of speed or a pilot sidestep will leave it.
		var b:=_basis(g)
		var fuse:=1.86+(.24 if g.host.difficulty==0 else .0)
		trail.append({"at":age,"p":g.pos-b.z*(46. if g.human else 198.),"b":b,
			"r":99. if g.human else 191.,"fuse":fuse})
		g.sound.play("magic",-13.,1.1+trail.size()*.12)
	for mark in trail:
		var at:float=mark.at+mark.fuse
		if old<at and age>=at:
			var here:Vector3=before.lerp(g.pos,(at-old)/(age-old)) if travel else g.pos
			g.sound.play("impact",-13.,.87)
			if here.distance_squared_to(mark.p)<=mark.r*mark.r:
				_damage(g)
				if not live:return
	var last:=trail.back() as Dictionary
	if age>=last.at+last.fuse+.46:
		_finish(g,false)
		return
	marks.wake(g,self)

func blade_at(i:int,t:float)->Vector3:
	var d:=clampf((t-crossing)/SWEEP,-1.,1.)
	return center+axis.x*(REACH*d*(1.-2.*i))

func _vice(g,old:float,travel:bool):
	if age>=crossing-SWEEP and old<=crossing+.82:
		if old<crossing-SWEEP:g.sound.play("magic",-6.,.61)
		var first:=maxf(old,crossing-SWEEP)
		var last:=minf(age,crossing+.82)
		var p:Vector3=before.lerp(g.pos,(first-old)/(age-old)) if travel else g.pos
		var q:Vector3=before.lerp(g.pos,(last-old)/(age-old)) if travel else g.pos
		var scale_:=Vector3(44.,87.,128.)
		for i in 2:
			# Swept relative motion in the two blades' shared local frame.
			var a:=((p-blade_at(i,first))*axis)/scale_
			var b:=((q-blade_at(i,last))*axis)/scale_
			if Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b).length_squared()<=1.:
				_damage(g)
				if not live:return
	if age>=crossing+.99:
		_finish(g,false)
		return
	marks.vice(g,self)

func aperture()->float:
	return 1.-smoothstep(.0,HOLD,quiet)

func _gaze(g,old:float,travel:bool):
	# The projected eye follows only during the observation. An interrupted
	# trigger resets the quiet period, but never extends the entire cast.
	if old<focus:
		var held:bool=Input.is_action_pressed("primary") or (g.human and Input.is_key_pressed(KEY_SPACE))
		quiet=.0 if held else quiet+minf(age,focus)-old
		if quiet>=HOLD-.00001:
			_finish(g,true)
			return
		axis=_basis(g)
		center=g.pos-axis.z*473.+axis.y*6.
		if age>=focus:
			var at:Vector3=before.lerp(g.pos,(focus-old)/(age-old)) if travel else g.pos
			center=at-axis.z*maxf(66.,g.velocity.length()*REPLY)
			release_point=pilots[0].pos
			g.sound.play("magic",-6.,.62)
	if old<crossing and age>=crossing:
		var p:Vector3=before.lerp(g.pos,(crossing-old)/(age-old)) if travel else g.pos
		if p.distance_squared_to(center)<=81.*81.:
			_damage(g)
			if not live:return
		g.sound.play("impact",-15.,.82)
	if age>=crossing+.42:
		_finish(g,false)
		return
	marks.gaze(g,self)

func advance(g,dt:float):
	if g.cut or g.down:
		clear()
		return
	if dt<=0.:return
	if not live:
		marks.clear()
		wait-=dt
		if wait<3. and g.air.age<3.:g.sigil._delay=maxf(g.sigil._delay,.52)
		if wait>0.:return
		_offer(g)
		if not live:
			# A dead or distant wing never silences the surviving group.
			wait=4.7
			return
	for u in pilots:
		if not _eligible(g,u):
			clear()
			return
	var travel:bool=human==g.human and before.distance_squared_to(g.pos)<160.*160. and not g.duo.recall
	var old:=age
	age+=dt
	if paired:_vice(g,old,travel)
	elif gaze:_gaze(g,old,travel)
	else:_wake(g,old,travel)
	before=g.pos
	human=g.human

func warning(h,g):
	if not live or g.cut or g.down or touched:return
	var left:=crossing-age
	var hint:="双骑合剪    拉高或下潜"
	if gaze:
		var watching:=age<focus
		hint="绿瞳凝视    松开主攻" if watching else "绿瞳反击    侧移"
		var remaining:=focus-age if watching else left
		if remaining<-.06:return
		var ink:=Color("72ffcf") if watching else Color("ff7861")
		h.box(660.,113.,280.,32.,Color("090f21cf"))
		h.box(660.,144.,280.*clampf(quiet/HOLD if watching else left/REPLY,.0,1.),2.,ink)
		h.center(135.,hint+"    %.1f"%maxf(.0,remaining),18,ink,true)
		return
	if not paired:
		for mark in trail:
			left=mark.at+mark.fuse-age
			if left>0.:break
		hint="逐风印    持续移动" if g.human else "逐风印    加速脱离"
	if left<-.16:return
	if g.human and g.target in pilots and left>1.1:hint="双骑合剪    魔法打断" if paired else "逐风印    魔法打断"
	var tint:=Color("ffd381") if left>.7 else Color("ff7861")
	h.box(660.,113.,280.,32.,Color("090f21cf"))
	h.box(660.,144.,280.*clampf(left/(crossing if paired else 1.86),.0,1.),2.,tint)
	h.center(135.,hint+"    %.1f"%maxf(.0,left),18,tint,true)
