extends Node3D
## Objectives advance as the convoy crosses the respective latitudes.
## Time never completes an objective. Rescue sites and Rime patrols can be
## visited in any order, and the ice links are independent of one another.
const Tundra=preload("res://ferry/tundra.gd")
const Visual=preload("res://ferry/signals.gd")
const Plumes=preload("res://ferry/chorus/plumes.gd")
const Spells=preload("res://ferry/chorus/score.gd")
const Fisher=preload("res://ferry/chorus/osprey.gd")
var hunter:=Fisher.new()
var chorus:=Spells.new()
const M=preload("res://air/motion.gd")
const IDLE:=0
const RESCUE:=1
const ICE:=2
const BAY:=2290.
const FRONT:=-1920.
const ORANGE:=Color("ff9e38")
const ICEBLUE:=Color("7cf7ff")
const LILAC:=Color("d19aff")
const SITES:=[Vector3(-8060,0,8480),Vector3(8430,0,8220),Vector3(-7790,0,-6020)]
const NESTS:=[Vector3(-8050,2650,3730),Vector3(8110,3910,-6610),Vector3(-3340,4540,-12500)]
const DECK:=1160.
const LOCK:=1570.
const DIVE:=1380.
const CHANNEL:=-3440.
var mode:=IDLE
var rescued:=0
var cracked:=0
var aboard:=-1
var selected:=-1
var flown:=0.
var next_notice:=0.
var sites:Array=[]
var rime:Dictionary={}
var anchors:Dictionary={}
var hearts:Array=[]
var pieces:Array=[]
var pod:Node3D
var checkpoint:=0
var echo
var shadow:=Vector3.ZERO
var masked:=-1
var sent_echo:=false
var bypassed:=false
var route:Dictionary={}
var manual:=false
var pilot_lifts:=0
var stolen:=0
var pulses:=0
var relay_used:=false
var courier:Node3D
var lift_id:=-1
var lift_origin:=Vector3.ZERO
var lift_time:=0.
var jam_age:=0.
var trap:=Vector3.ZERO
var trap_evaded:=false
var flare:=.0
var wire:=Vector3.ZERO
var guide_left:=0.
var reticle:=Vector3.ZERO
var breaks:=0

func active()->bool:return mode!=IDLE

func prompt()->String:
	if mode==RESCUE:
		return "送回撤离船    %d/3"%rescued if aboard>=0 else "接应失联者    %d/3"%rescued
	if mode==ICE:
		if anchors:return "击碎冰锚    %d/3"%cracked
		return "切断光索    %d/3"%breaks
	return ""

func advice()->String:
	if mode==RESCUE:
		if aboard>=0:return "靠近撤离船 1160 米交接。前两批可任选一次交由僚机接驳。"
		if masked>=0:return "绕开紫色落雷，击落 ECHO 或靠近橙灯至 610 米。"
		if hunter.alive():return "青钩进入 1250 米内干扰，或让搭档贴近夺索。也能直接接人。"
		if selected==lift_id:return "最后一批已升空，爬升接近气囊下的救援舱。"
		return "靠近橙色信标。战机在 980 米内接应，搭档在 1550 米内可直接救人。"
	if chorus.active>=0:return chorus.hint
	return "靠近霜鸦干扰或用魔法切断光索。击落后降到 1380 米以下击碎冰锚。"

func start(g,what:int):
	mode=what
	flown=0.
	g.ferry.moored=true
	g.ferry.guiding=false
	g.ferry.gap=0.
	g.stage_time=0.
	g.sound.score.cue(g.sound,4+mode)
	if mode==RESCUE:
		g.ferry.lane=BAY
		for i in SITES.size():
			var p:Vector3=SITES[i]
			p.y=g.sky.height_at(p.x,p.z)+8.
			for n in 16:
				var rim:=p+Vector3.FORWARD.rotated(Vector3.UP,TAU*n/16.)*44.
				p.y=maxf(p.y,g.sky.height_at(rim.x,rim.z)+5.)
			var beacon:=Visual.station(self,p)
			sites.append({"pos":p,"node":beacon,"progress":.0,"called":false,"done":false})
		selected=nearest(g)
		g.calls.once(g,"iceSos")
		g.ferry.notice(g,"避风湾    /    三处求救信号，自选接应顺序",5.)
	else:
		g.ferry.lane=FRONT
		for i in NESTS.size():_freeze(g,i)
		g.calls.once(g,"iceWall")
		g.calls.once(g,"iceRime")
		g.ferry.notice(g,"冰墙封航    /    截击拖着紫色光索的霜鸦",5.)
	g.ferry._place()
	if g.host.highlights:g.movie("polar",3.2 if mode==RESCUE else 4.3,g.pos,"SOS" if mode==RESCUE else "RIME")

func cinema(g,t:float):
	if g.caption=="OSPREY" and hunter.alive():
		hunter.cinematic(g,t)
		return
	var smooth:=smoothstep(.0,1.,t)
	if mode==RESCUE:
		var focus:Vector3=sites[selected].pos
		var a:=lerpf(-1.7,-.24,smooth)
		g.cam.position=focus+Vector3(sin(a),.43+.23*t,cos(a))*lerpf(195.,82.,smooth)
		g.cam.look_at(focus+Vector3.UP*15.)
		g.cam.fov=47.
	elif t<.53:
		var u=rime.keys()[0]
		var a:=lerpf(1.02,-.18,smoothstep(.0,.53,t))
		g.cam.position=u.pos+u.body.basis*Vector3(sin(a)*105.,33.-t*47.,-cos(a)*105.)
		g.cam.look_at(u.pos+Vector3.UP*6.)
		g.cam.fov=51.
		for side in [-1.,1.]:
			var p:Vector3=u.pos+u.body.basis*Vector3(side*7.,1.,15.)
			g.fx.streak(p,p+u.body.basis.z*780.,2.8,LILAC)
	else:
		g.cam.position=Vector3(lerpf(-3050.,-1420.,smoothstep(.53,1.,t)),750.,CHANNEL+1650.)
		g.cam.look_at(Vector3(.0,247.,CHANNEL))
		g.cam.fov=58.
		for u in rime:g.fx.streak(u.pos,rime[u].p,6.,LILAC)

func _complete(g):
	var f=g.ferry
	checkpoint=mode
	mode=IDLE
	selected=-1
	route.clear()
	f.moored=false
	f.gap=0.
	f.shield=13.
	g.health=minf(100.,g.health+12.)
	g.duo.charge(g,22.)
	g.special=.0
	g.recharge=.0
	g.sound.play("ok",-7.)
	if checkpoint==RESCUE:
		g.calls.once(g,"iceRescue")
		f.notice(g,"全员获救    /    船队复航，前往东岸",4.)
	else:
		g.calls.once(g,"iceClear")
		g.sound.say("iceSkate"+g.host.partner())
		f.notice(g,"冰墙瓦解    /    返回船队，掩护撤离",5.)
	if g.host.has_method("save_leg"):g.host.save_leg(checkpoint)

func nearest(g)->int:
	var best:=INF
	var id:=-1
	for i in sites.size():
		if sites[i].done:continue
		var d:float=g.pos.distance_squared_to(sites[i].pos)
		if d<best:
			best=d
			id=i
	return id

func boat(g,from:=Vector3.INF)->Vector3:
	if from==Vector3.INF:from=g.pos
	var p:=Vector3.ZERO
	var best:=INF
	for s in g.ferry.ships:
		if s.hp<=0.:continue
		var q:Vector3=s.pos+Vector3.UP*47.
		var d:float=q.distance_squared_to(from)
		if d<best:
			best=d
			p=q
	return p

func cancel_route():
	manual=true
	route.clear()

func _navigate(g):
	if manual or mode!=RESCUE or selected<0:return
	if aboard>=0:route.pos=boat(g)+Vector3.UP*455.
	else:
		var dest:Vector3=sites[selected].pos
		var d:=Vector2(g.pos.x-dest.x,g.pos.z-dest.z).length()
		var deck:=dest.y+465.
		dest.y=lerpf(deck,maxf(1560.,deck+520.),smoothstep(1040.,2560.,d))
		route.pos=dest

func priority(g)->bool:
	if mode==RESCUE:
		var resume:=manual
		manual=false
		if aboard>=0:
			if not resume and relay_ready(g):
				_dispatch(g)
				return true
			_navigate(g)
			g.ferry.notice(g,"返回任意撤离船    /    靠近 1160 m 自动交接",2.1)
			return true
		if not resume:
			for i in sites.size():
				selected=posmod(selected+1,sites.size())
				if not sites[selected].done:break
		_navigate(g)
		g.ferry.notice(g,"接应   SOS 0%d    /    %d m"%[selected+1,roundi(g.pos.distance_to(sites[selected].pos))],1.7)
		return true
	if mode!=ICE:return false
	var targets:Array=[]
	for u in anchors:
		if u.alive:targets.append(u)
	for u in rime:
		if u.alive:targets.append(u)
	if not targets:return false
	var choice=targets[(targets.find(g.target)+1)%targets.size()]
	g.target=choice
	g.lock=.0
	g.scan=.0
	g.duo.focus(choice)
	return true

func relay_ready(g)->bool:
	if relay_used or aboard<0 or rescued>=2 or g.pos.distance_to(boat(g))<1960.:return false
	for u in g.friends:
		if u.kind=="FALCON" and u.alive:return true
	return false

# The wing remotely guides one detachable sled. Completion still requires
# contact with a live ship, even if the intended receiver has sunk en route.
func _dispatch(g):
	relay_used=true
	g.calls.once(g,"iceRelay")
	courier=pod
	Visual.glider(courier)
	pod=null
	sites[aboard].done=true
	aboard=-1
	selected=nearest(g)
	_navigate(g)
	g.sound.play("switch",-7.,1.23)
	g.ferry.notice(g,"僚机接管滑翔舱    /    直飞下一处求救信标",3.6)

func _glide(g,dt:float):
	var dest:=boat(g,courier.position)
	var point:=dest
	var range_:float=courier.position.distance_to(dest)
	point.y+=smoothstep(440.,2700.,range_)*1640.
	var origin:Vector3=courier.position
	courier.position=origin.move_toward(point,dt*527.)
	var dir:=point-courier.position
	if Vector2(dir.x,dir.z).length_squared()>.1:courier.look_at(point)
	courier.scale=Vector3.ONE*move_toward(courier.scale.x,1.,dt*1.4)
	for side in [-1.,1.]:
		var tip:=courier.global_transform*Vector3(side*29.,3.,17.)
		g.fx.streak(tip,tip+courier.basis.z*119.,1.4,ICEBLUE)
	if dest.distance_to(courier.position)<410.:
		courier.queue_free()
		courier=null
		_handover(g,dest,true)

func _handover(g,p:Vector3,remote:=false):
	if not remote:
		sites[aboard].done=true
		aboard=-1
		manual=false
		pod.queue_free()
		pod=null
		selected=nearest(g)
	rescued+=1
	g.bonus+=1370
	g.duo.charge(g,17.)
	g.health=minf(100.,g.health+7.)
	g.special=maxf(.0,g.special-5.)
	for ship in g.ferry.ships:
		if ship.hp>0.:ship.hp=minf(100.,ship.hp+10.)
	g.ferry.shield=5. if remote else 11.
	g.fx.burst(p,26.)
	g.sound.play("magic",-7.,1.25)
	g.ferry.notice(g,("僚机交接" if remote else "救援完成")+"   %d / 3    /    船队修复，护盾 %d 秒"%[rescued,g.ferry.shield],3.6)
	if rescued==2 and aboard<0:
		lift_id=nearest(g)
		if lift_id>=0:
			_raise_basket(g,lift_id)
			g.calls.once(g,"iceUp")
			hunter.watch()
	if rescued==3:_complete(g)

func _raise_basket(_g,id:int):
	selected=id
	lift_id=id
	var s=sites[id]
	lift_origin=s.pos
	s.node.hide()
	s.node=Visual.aerostat(self,s.pos)

func _lift(g,id:int):
	if id==lift_id:hunter.pickup(g)
	aboard=id
	manual=false
	if g.human:pilot_lifts+=1
	pod=Visual.sled(self)
	_position_pod(g)
	sites[id].node.hide()
	g.sound.play("switch",-6.,.85)
	if relay_ready(g):
		g.ferry.notice(g,"救援舱已接入    /    按 "+("←" if g.host.pad else "B")+" 交给僚机或亲自送回",3.3)
	else:g.ferry.notice(g,"救援舱已接入    /    飞回青色船队交接",4.)
	# The dispatch call is a confirmation, not an order. Don't queue it
	# against an instruction to return to the ship before the player chooses.
	if rescued==0:g.calls.once(g,"iceHold"+g.host.partner())
	if not relay_ready(g):g.calls.once(g,"iceCarry")
	var attacker=g.ferry._spawn(g,"SKUA",-1 if id==1 else 1,id%2) if g.ferry.skuas.size()<2 else null
	if attacker:
		var side:float=signf(sites[id].pos.x)
		attacker.pos=Vector3(side*4540.,1310.,g.ferry.lane-2710.)
		attacker.body.look_at(boat(g))

func _spoof(g,id:int):
	sent_echo=true
	masked=id
	var p:Vector3=sites[id].pos
	var offset:=Vector3(-signf(p.x)*900.,1120.,1310.)
	echo=g.new_unit("JAMMER",p+offset,3,false,id)
	Tundra.display(echo,"ECHO",.0)
	echo.name_="ECHO 01"
	echo.aux=true
	echo.value=935
	echo.radius=37.
	echo.raider=true
	var a:=M.bearing(-offset)
	M.enter(echo,a,.0,181.,a,1,1)
	g.calls.once(g,"iceEcho")
	g.sound.play("danger",-10.,.97)
	g.ferry.notice(g,"ECHO 正在伪造信号    /    识别橙色灯柱，靠近干扰或击落它",4.4)

func _signal(g,dt:float):
	if flare>0.:
		flare-=dt
		g.fx.streak(trap+Vector3.UP*1750.,trap-Vector3.UP*435.,19.*flare,LILAC)
	if masked<0:return
	var base:Vector3=sites[masked].pos
	shadow=base+Vector3(1450.*sin(flown*.32),420.,1500.*cos(flown*.32))
	var near:float=base.distance_to(g.pos)
	var counter:bool=g.pulse>.0 and (near<=LOCK or g.pos.distance_to(echo.pos)<=LOCK or jam_age>=3.6 and jam_age<6. and g.pos.distance_to(trap)<875.)
	if not echo.alive or near<610. or counter:
		bypassed=echo.alive
		masked=-1
		echo.raider=false
		g.fx.burst(shadow,24.)
		g.bonus+=240
		g.sound.play("ok",-11.,1.16)
		g.ferry.notice(g,"假信号消失    /    救援航向已确认",2.2)
		return
	jam_age+=dt
	if jam_age<3.6:trap=g.pos+g.velocity.limit_length(392.)*2.2
	if jam_age<6.:
		var t:=minf(1.,jam_age/3.6)
		var previous:=trap+Vector3.RIGHT*365.
		for n in 24:
			var q:=trap+Vector3.RIGHT.rotated(Vector3.UP,(n+1)*TAU/24.)*365.
			g.fx.streak(previous,q,3.+t*2.,LILAC)
			if n%4==0:g.fx.streak(q,q+Vector3.UP*395.*t,2.5,LILAC)
			previous=q
		g.fx.streak(echo.pos,trap,1.8,LILAC)
		if jam_age-dt<3.6 and jam_age>=3.6:g.sound.play("danger",-7.,1.31)
	elif jam_age-dt<6.:
		flare=.6
		g.fx.burst(trap,54.)
		g.sound.play("beam",-7.,.77)
		var offset:Vector3=trap-g.pos
		trap_evaded=absf(offset.y)>425. or Vector2(offset.x,offset.z).length()>365.
		if trap_evaded:g.duo.charge(g,9.)
		elif not g.duo.recall and g.detach<=0. and g.return_t<=0.:g.damaged(8.,"FIELD",trap)
	g.fx.orb(shadow,27.,LILAC)
	for i in 7:
		var u:=fposmod(i/7.+flown*.31,1.)
		g.fx.streak(echo.pos.lerp(shadow,u),echo.pos.lerp(shadow,minf(u+.04,1.)),3.,LILAC)

func _position_pod(g):
	var anchor:Node3D=g.pilot if g.human else g.hero
	var frame:=anchor.global_basis.orthonormalized()
	pod.position=g.pos+frame*(Vector3(1.56,.34,1.88) if g.human else Vector3(6.04,.83,9.6))+Vector3.UP*(.13*sin(flown*2.1))
	pod.basis=frame.scaled_local(Vector3.ONE*(.051 if g.human else .19))
	g.fx.streak(g.pos,pod.position,.052 if g.human else .21,ORANGE)

func _rescue(g,dt:float):
	if courier:_glide(g,dt)
	if lift_id>=0 and aboard<0 and not sites[lift_id].done:
		var s=sites[lift_id]
		# A slowed aircraft can otherwise orbit just outside pickup range
		# while the basket drifts away faster than its minimum airspeed.
		var drift_scale:=1.
		if lift_time>=17.:
			drift_scale=lerpf(.25,1.,smoothstep(1180.,2450.,g.pos.distance_to(s.pos)))
		lift_time+=dt*drift_scale
		var t:=smoothstep(.0,17.,lift_time)
		s.pos=lift_origin+Vector3(1340.*sin(.078*lift_time),2050.+360.*sin(.17*lift_time),920.*cos(.11*lift_time))*t
		s.pos=hunter.drift(g,s.pos)
		s.node.position=s.pos
		hunter.advance(g,self,dt)
		s.node.rotation.z=.16*sin(lift_time*.65)
		# Ribbons reach above the nose when the amber basket is obscured.
		for side in [-1.,1.]:
			var stem:Vector3=s.node.global_transform*Vector3(side*64.,143.,0.)
			var tail:=stem
			for j in 10:
				var q:=stem+Vector3(side*(16.*j+4.*sin(j*.7+flown*3.)),18.*sin(j*.8+flown*3.)+j*10.,j*5.)
				g.fx.streak(tail,q,7.-j*.39,ORANGE)
				tail=q
	_signal(g,dt)
	if aboard>=0:
		_position_pod(g)
		var p:=boat(g)
		if not relay_used and p.distance_to(g.pos)<3820.:g.calls.once(g,"iceCarry")
		if p.distance_to(g.pos)<=DECK:_handover(g,p)
		return
	for i in sites.size():
		var s=sites[i]
		if s.done:continue
		var d:float=s.pos.distance_to(g.pos)
		if (rescued==1 or courier) and not sent_echo and d<5330.:_spoof(g,i)
		if not s.called and d<3820.:
			s.called=true
			g.calls.once(g,"iceLift")
			# A coast patrol crosses the chosen approach, not the convoy.
			for side in ([] if i==lift_id else [-1] if masked==i else [-1,1]):
				if g.enemies.size()>=5:break
				var wing=g.ferry._spawn(g,"KITE",side,i+1)
				wing.pos=s.pos+Vector3(1300.*side,1030.+i*154.,-1530.)
				wing.body.look_at(g.pos)
		if masked==i:continue
		if d<=(1550. if g.human else 980.) and g.clear_path(g.pos,s.pos+Vector3.UP*28.):
			selected=i
			s.progress=minf(1.,s.progress+dt/(.62 if g.human else 1.35 if i==lift_id else 3.8))
			g.fx.streak(s.pos+Vector3.UP*21.,g.pos,2.3+2.*s.progress,ORANGE)
			if s.progress>=1.:
				_lift(g,i)
				break

func _freeze(g,i:int):
	var p:=Vector3((i-1)*1630.,409.,CHANNEL+82.*sin(i))
	var view:=Visual.glacier(self,p,i)
	var u=g.new_unit("BANDIT",NESTS[i],4,false,i)
	u.name_="RIME 0%d"%(i+1)
	u.raider=true
	u.radius=32.
	u.hp=174.
	u.health=u.hp
	u.value=1260
	var side:=-1 if i==1 else 1
	M.enter(u,.0,.0,172.,.0,side,i)
	var outfit=Tundra.display(u,"RIME",3.17)
	Plumes.equip(u,i)
	var r={"id":i,"tied":true,"p":p,"shield":outfit.hub,"drain":.0,"stun":.0,"wall":view,"age":.0}
	rime[u]=r
	hearts.append(r)

func _break_wire(g,u,r:Dictionary,magic:bool):
	breaks+=1
	r.tied=false
	r.stun=4.6
	r.shield.hide()
	u.alert=.0
	if magic:stolen+=1
	else:pulses+=1
	g.fx.burst(u.pos,26.)
	g.sound.play("switch",-5.,1.3)
	g.ferry.notice(g,"光索切断    /    击落霜鸦",2.3)
	g.duo.charge(g,8.)

func ward(g,u,magic:bool,own:bool)->float:
	if u==hunter.actor:
		if u.retreat:return .0
		if not own:return .24
	if mode!=ICE:return 1.
	if anchors.has(u):
		if not own:return .0
		if g.pos.y<=DIVE:return 1.8 if magic else 1.
		if next_notice<=0.:
			g.ferry.notice(g,"冰锚反射    /    降到 1380 m 以下攻击",1.6)
			next_notice=2.
		return .0
	if rime.has(u) and rime[u].tied:
		if not own:return .0
		if magic:
			_break_wire(g,u,rime[u],true)
			return 1.
		if next_notice<=0.:
			g.ferry.notice(g,"光索保护    /    贴近干扰或用魔法扯断",1.95)
			next_notice=2.5
		return .0
	return 1.

func fly(g,u,dt:float):
	var r=rime[u]
	var center:Vector3=NESTS[r.id]
	var side:float=u.motion.side
	var wind:float=flown*(.14+.02*r.id)*side+u.phase
	var end:=center+Vector3(1290.*cos(wind),470.*sin(wind*1.64),1670.*sin(wind))
	r.stun=maxf(.0,r.stun-dt)
	if not r.tied:
		end=g.pos+Vector3(980.*sin(wind),410.*cos(wind),1040.*cos(wind))
		end.y=clampf(end.y,2050.,5410.)
		if r.stun>0.:
			u.alert=.0
			end=u.pos+u.vel*1.4+Vector3.DOWN*60.
	if u.alert>0. and r.stun<=0.:
		end=u.pos+M.direction(u.motion.escape,u.motion.rise)*1430.
	if u.pos.distance_to(center)>2830. and r.tied:end=center
	g.steer_plane(u,end,dt,117. if r.stun>0. else 194.,1.24)
	u.motion.yaw=M.bearing(u.vel)
	u.motion.pitch=asin(clampf(u.vel.normalized().y,-1.,1.))
	if r.stun<=0.:g.cues.turn(g,u,dt)

func _unseal(g,u,r:Dictionary):
	var key=g.new_unit("GLACIER",r.p,0,false,r.id,"lantern")
	key.name_="ICE LOCK 0%d"%(r.id+1)
	key.raider=true
	key.radius=66.
	key.hp=127.
	key.health=key.hp
	key.value=1150
	anchors[key]=r
	Visual.core(key.body)
	wire=u.pos
	reticle=r.p
	guide_left=7.6
	if cracked==0:g.calls.once(g,"iceDive")
	elif cracked==1:g.calls.once(g,"iceWire")
	g.ferry.notice(g,"冰锚 0%d 暴露    /    降到 1380 m 以下攻击"%(r.id+1),4.)
	g.special=maxf(.0,g.special-5.)
	# Follow the severed link unless the player deliberately selected a
	# different live aircraft. Automatic range selection is not a manual pin.
	if not g.target or not g.selection.pinned or not g.selection.pinned.alive:
		g.target=key
		g.lock=.0
		g.scan=.0
		g.selection.pinned=key
		g.duo.focus(key)

func _thaw(g,u,r:Dictionary):
	if r.p==reticle:guide_left=.0
	cracked+=1
	r.age=.001
	pieces.append(r)
	g.fx.burst(r.p,102.)
	g.sound.play("explosion",-5.,.65)
	g.duo.charge(g,16.)
	g.health=minf(100.,g.health+7.)
	g.recharge=.0
	if cracked==3:_complete(g)
	else:
		g.calls.once(g,"iceCrack")
		g.ferry.notice(g,"冰锚破碎   %d / 3    /    继续截击霜鸦"%cracked,3.)
		if not g.target and priority(g):g.selection.pinned=g.target

func _siege(g,dt:float):
	if guide_left>0.:
		guide_left-=dt
		for j in 21:
			var q:=fposmod(j/21.+flown*.24,1.)
			g.fx.streak(wire.lerp(reticle,q),wire.lerp(reticle,minf(1.,q+.024)),5.7*clampf(guide_left,.0,1.),ORANGE)
	for u in rime.keys():
		var r=rime[u]
		if not u.alive:
			rime.erase(u)
			_unseal(g,u,r)
			continue
		if r.tied:
			var d:float=g.pos.distance_to(u.pos)
			if g.pulse>0. and d<=LOCK:
				_break_wire(g,u,r,false)
				continue
			var p:Vector3=u.pos
			var q:Vector3=r.p
			g.fx.streak(p,q,4.,Color(LILAC,.65))
			for j in 10:
				var k:=fposmod(flown*.23+j*.1,1.)
				g.fx.streak(p.lerp(q,k),p.lerp(q,minf(1.,k+.024)),7.6,LILAC)
	for u in anchors.keys():
		if not u.alive:
			var r=anchors[u]
			anchors.erase(u)
			_thaw(g,u,r)
	if mode!=ICE:return
	var seen:=chorus.started
	var won:=chorus.won
	chorus.advance(g,self,dt)
	if chorus.started!=seen:
		var key:String=["iceFork","iceTide","iceStar"][chorus.last_id]
		# Don't queue a time-critical cue once its window is almost over.
		if not g.sound.spoken and g.sound.duration<1.15:g.calls.once(g,key)
	if chorus.won!=won:
		if chorus.won==3:g.calls.once(g,"iceAll")
		elif chorus.won==1:g.calls.once(g,"iceCatch"+g.host.partner())

func advance(g,dt:float,previous:float):
	next_notice-=dt
	hunter.tick_exit(g,dt)
	var f=g.ferry
	for i in range(pieces.size()-1,-1,-1):
		var r=pieces[i]
		r.age+=dt
		r.wall.position.y=-760.*smoothstep(.0,2.85,r.age)
		if r.age>=2.85:
			r.wall.queue_free()
			pieces.remove_at(i)
	if not active():
		if previous>BAY and f.lane<=BAY and f.lit==1 and checkpoint<1:start(g,RESCUE)
		elif previous>FRONT and f.lane<=FRONT and f.lit==2 and checkpoint<2:start(g,ICE)
		else:return
	flown+=dt
	if mode==RESCUE:
		_rescue(g,dt)
		_navigate(g)
	elif mode==ICE:_siege(g,dt)

func height(p:Vector3)->float:
	var top:float=-INF
	for r in hearts:
		if r.age>=2.85:continue
		var distance:Vector3=p-r.p
		if absf(distance.x)>990. or absf(distance.z)>286.:continue
		top=maxf(top,Visual.surface(r.id,distance.x,distance.z)+r.wall.position.y)
	return top

func radar(chart):
	if courier:chart.h.draw_circle(chart._project(courier.position),3.,ICEBLUE)
	for i in sites.size():
		var s=sites[i]
		if s.done or aboard>=0:continue
		var p:Vector2=chart._project(s.pos)
		chart.h.draw_arc(p,9. if i==selected else 5.,.0,TAU,20,ORANGE,2.,true)
		chart.h.draw_circle(p,2.4,ORANGE)
	if masked>=0:
		chart.h.draw_arc(chart._project(shadow),7.,0.,TAU,16,LILAC,1.8,true)
	for u in rime:
		if not u.alive:continue
		var r=rime[u]
		if r.tied:chart.h.draw_dashed_line(chart._project(u.pos),chart._project(r.p),Color(LILAC,.72),1.5,8.)
