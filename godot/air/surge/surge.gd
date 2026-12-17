extends Node3D
## Two encounter-specific specials. All paths belong to the simulation
## clock. The red flight marks are commitments, never live homing points.
const Art=preload("res://air/surge/stage.gd")
const CHARGE=[preload("res://air/surge/choir.res"),preload("res://air/surge/ion.res")]
const RELEASE=[preload("res://air/surge/rose.res"),preload("res://air/surge/thunder.res")]
const SALVO=0
const RAIL=1
const TITLES=["冠羽齐射","天穹电磁炮"]
var stage:=Art.new()
var sound:=AudioStreamPlayer.new()
var kind:=-1
var charge:=0.
var age:=0.
var span:=0.
var wait:=0.
var serial:=0
var leader
var live:=false
var released:=false
var touched:=false
var grazed:=false
var start:=Vector3.ZERO
var end:=Vector3.ZERO
var mark:=Vector3.ZERO
var axis:=Vector3.FORWARD
var right:=Vector3.RIGHT
var above:=Vector3.UP
var radius:=0.
var previous:=Vector3.ZERO
var pilot:=false
var flight:Array[Dictionary]=[]
var time_left:=0.
var cue:=0.
var breaks:=0
var wins:=0

func _init():
	name="CrownAndCitadel"
	add_child(stage)
	add_child(sound)
	hide()

func _process(_dt):
	if not live:return
	var g=get_parent()
	if g and g.sound:sound.stream_paused=g.sound.paused

func clear():
	live=false
	released=false
	flight.clear()
	sound.stop()
	sound.stream_paused=false
	hide()

func reset():
	clear()
	leader=null
	kind=-1
	serial=0

func _available(g)->bool:
	return g.mission==0 and g.phase in [6,7] and g.boss and g.boss.alive and not g.boss.offline and not g.phase_done and not g.bastion.lost and not g.down

func _close(g):
	wait=(15. if kind==RAIL else 12.5 if g.squad.wings else 9.8)/[.82,1.,1.18][g.host.difficulty]
	clear()

func disrupt(g,u,loss:float,broken:bool):
	if not live or released or not u or not u.alive:return
	if kind==RAIL:
		if u.kind not in ["FORTRESS","SEAL"]:return
		cue+=loss
		if not broken and cue<245.:return
		g.bastion.open=maxf(4.3,g.bastion.open)
		g.ruptured=g.bastion.open
	else:
		if not broken or u.kind!="CROWN" or u!=leader and u!=g.link and g.boss.guard>0.:return
	if kind==SALVO:
		g.flourish.counter(g,0,leader)
		g.cards.mark(g,leader,0)
	breaks+=1
	g.score+=360
	g.duo.charge(g,7.)
	g.announced("BREAK   /   "+TITLES[kind]+"打断   +360",1.3)
	g.sound.play("switch",-9,1.33)
	_close(g)

func _voice(clip:AudioStream):
	sound.stream=clip
	sound.volume_db=-5.2 if released else -7.
	sound.play()

func _prepare(g):
	serial+=1
	cue=0.
	age=0.
	live=true
	released=false
	touched=false
	grazed=false
	previous=g.pos
	pilot=g.human
	var level:int=g.host.difficulty-1
	charge=(2.45 if kind==RAIL else 1.39)-level*.13
	span=.68 if kind==RAIL else 2.45
	radius=(55. if kind==RAIL else 11.)*(.75 if pilot else 1.)*(1.+.09*level)
	start=g.aim(leader)
	mark=g.pos+g.velocity*(charge+(.06 if kind==RAIL else 1.4))
	axis=start.direction_to(mark)
	if axis.is_zero_approx():axis=g.front
	right=axis.cross(Vector3.UP).normalized()
	if right.is_zero_approx():right=Vector3.RIGHT
	above=right.cross(axis).normalized()
	flight.clear()
	if kind==SALVO:
		g.flourish.begin(g,0,leader)
		var hand:=1. if serial%2 else -1.
		for u in g.enemies:
			if not u.alive or u.kind!="CROWN" or u.offline or u.retreat:continue
			var count:=6 if u==leader else 4
			for j in count:
				var side:=(-1. if j%2 else 1.)*hand
				var tier:=floori(j*.5)
				var curl:=Vector2(side*(198.+tier*130.),(tier-1)*135.+(77. if u.site==1 else -68.))
				var offset:=Vector2(side*(5.+tier*24.),0. if tier==0 else (22. if u.site==1 else -19.))
				var at:float=1.40+tier*.14+u.site*.087
				var aim:Vector3=mark+right*offset.x+above*offset.y+g.velocity*(at-1.40)
				flight.append({"actor":u,"origin":u.pos,"aim":aim,"bend":right*curl.x+above*curl.y,
					"delay":tier*.18+u.site*.066,"arrival":at,"fired":false,"dead":false,"site":u.site})
	else:g.flourish.begin(g,5,leader)
	show()
	_voice(CHARGE[kind])
	sound.pitch_scale=([1.39,2.45][kind])/charge

func _fire(g):
	released=true
	start=g.aim(leader)
	sound.pitch_scale=1.
	_voice(RELEASE[kind])
	if kind==RAIL:
		axis=start.direction_to(mark)
		end=mark+axis*2700.
		# Keep both the visible column and its collision inside the same air.
		if not g.clear_path(start,end):
			var lo:=0.
			var hi:=1.
			for i in 13:
				var mid:float=(lo+hi)*.5
				if g.clear_path(start,start.lerp(end,mid)):lo=mid
				else:hi=mid
			end=start.lerp(end,lo)
		if g.host.hud_shake:g.shake=maxf(g.shake,.136)
	else:
		for f in flight:
			if not f.actor.alive:f.dead=true

static func point(f:Dictionary,t:float)->Vector3:
	var k:=maxf(.0,(t-f.delay)/(f.arrival-f.delay))
	var a:Vector3=f.origin
	var b:Vector3=f.aim
	var delta:=b-a
	# Fan out, curl back and continue out of view on the last tangent.
	if k>=1.:return b+(delta-f.bend*PI)*(k-1.)
	return a+delta*k+f.bend*sin(PI*k)

func _contact(g,d:float,source:Vector3):
	if touched:return
	if d<radius*2.5:grazed=true
	if d>=radius:return
	touched=true
	if g.invulnerable<=0.:
		g.damaged(17. if kind==RAIL else 11.,"FIELD" if kind==RAIL else "MSL",source)
	else:grazed=true

func _salvo(g,t:float,dt:float,skip:bool):
	for f in flight:
		if f.dead:continue
		if not f.fired:
			if not f.actor.alive:
				f.dead=true
				continue
			f.origin=f.actor.pos
			if t<f.delay:continue
			f.fired=true
		if t>f.arrival+.56:
			f.dead=true
			continue
		var p:=point(f,t)
		var old:=point(f,t-dt)
		var jammed:bool=g.pulse>0. and p.distance_squared_to(g.pos)<330.*330. and g.clear_path(g.pos,p)
		if jammed:g.cards.mark(g,leader,0)
		if not g.clear_path(old,p) or jammed:
			f.dead=true
			g.fx.orb(p,16.,Color(.7,.85,1.,.8))
			continue
		if not skip:
			var closest:=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,old-previous,p-g.pos)
			_contact(g,closest.length(),old)

func advance(g,dt:float):
	if not _available(g):
		if live or leader:reset()
		return
	if leader!=g.boss:
		reset()
		leader=g.boss
		kind=RAIL if g.phase==6 else SALVO
		wait=7.7 if kind==RAIL else 2.6
	if g.cut or dt<=0.:return
	if not live:
		wait-=dt
		if wait>0. or g.detach>0. or g.return_t>0. or g.duo.recall or g.sigil.active:return
		if kind==RAIL:
			if g.storm_pattern.pattern or g.bastion.open>0. or g.bastion.next<4.45:return
		elif leader.armor_time>.1:return
		var d:float=g.aim(leader).distance_to(g.pos)
		if d<420. or d>5100. or not g.visible_contact(g.pos,leader):return
		_prepare(g)
	age+=dt
	time_left=maxf(0.,charge-age+(0. if kind==RAIL else 1.4))
	var t:=age-charge
	if not released:
		start=g.aim(leader)
		if t>=0.:_fire(g)
	var skip:bool=pilot!=g.human or g.duo.recall or g.pos.distance_squared_to(previous)>135.*135.
	if released:
		if kind==SALVO:_salvo(g,t,dt,skip)
		elif t<.33 and not skip:
			var line:=Geometry3D.get_closest_points_between_segments(start,end,previous,g.pos)
			_contact(g,line[0].distance_to(line[1]),start)
	previous=g.pos
	pilot=g.human
	if t>=span:
		if not touched:
			wins+=1
			g.duo.charge(g,6. if grazed else 3.)
			if grazed:
				g.score+=230
				g.announced("GRAZE    /    极限闪避   +230",1.)
		_close(g)
		return
	stage.render(g,self)

func warning(h,g):
	if not live or g.cut or g.down or age-charge>(.27 if kind==RAIL else 1.93):return
	var urgent:=time_left<.94
	var tint:=Color("ffd381") if not urgent else Color("ff7661")
	var hint:="脱离光束" if kind==RAIL else "横向脱离"
	if not released and time_left>1.7:hint="可打断蓄力"
	var msg:="%s    %s    %.1f"%[TITLES[kind],hint,time_left]
	var width:=278.
	h.box(800.-width*.5,127.,width,32.,Color("090f21cf"))
	h.box(800.-width*.5,158.,width*clampf(time_left/(charge+(1.4 if kind==SALVO else 0.)),0.,1.),2.,tint)
	h.center(149.,msg,18,tint,true)
