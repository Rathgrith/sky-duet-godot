extends Node3D
## NIGHT FERRY. The three clocks are convoy distance, the raiders' actual
## approach, and the end of the polar night. None advance in a cut or menu.
const Shipping=preload("res://ferry/marine/shipping.gd")
const Prism=preload("res://ferry/aurora/prism.gd")
const Tundra=preload("res://ferry/tundra.gd")
const Voyage=preload("res://ferry/voyage.gd")
const LIMITS:=[1050.,885.,750.]
const M=preload("res://air/motion.gd")
const START:=6000.
const EXIT:=-6100.
const CRUISE:=48.
const RADIO:=Vector3.UP*109.
const REACH:=1120.
const CYAN:=Color("70ffde")
const AMBER:=Color("ffbf64")
const PINK:=Color("ff546a")
const WAVES=[
	[0.,1,2,1],[34.,-1,1,2],[72.,1,2,0],[108.,-1,2,1],
	[145.,1,1,2],[184.,-1,2,1],[222.,1,1,1]]
var operations:=Voyage.new()
var screen:=preload("res://ferry/pair.gd").new()
var marine:=Shipping.new()
var prism:=Prism.new()
var halo:=preload("res://ferry/aurora/halo.gd").new()
var fairway:Node3D
var sprint:=false
var pilot_gate:=false
var prev_gate:=Vector3.ZERO
var ships:Array=[]
var towers:Array=[]
var danger
var nearest:=-1
var skuas:Dictionary={}
var bolts:Array=[]
var elapsed:=0.
var deadline:=885.
var lane:=START
var shield:=0.
var moored:=false
var finished:=false
var wave:=0
var active:=0
var lit:=0
var guiding:=false
var lead_time:=0.
var gap:=0.
var stopped:=0
var cleansed:=0
var dropped:=0
var launches:=0
var line:=""
var remaining:=0.
var priority_sfx:=0.
var released:=false
var ace_time:=0.
var last_shot:=-7.
var serial:=0
var left:=0.
var alert:=false
var shown_help:=false
var threat_time:=INF
var end_delay:=-1.

func setup(g):
	deadline=LIMITS[g.host.difficulty]
	add_child(operations)
	left=deadline
	for i in 3:
		ships.append({"pos":Vector3.ZERO,"hp":100.,"yaw":0.,"id":i,"safe":false})
	for p in [Vector3(-1080.,0.,2130.),Vector3(1180.,0.,-2220.)]:
		towers.append({"pos":p,"charge":0.,"active":false})
	_place()
	add_child(marine)
	marine.setup(g)
	marine.update(g,0.,ships,towers)
	add_child(prism)
	prism.setup(g)

func _place():
	for s in ships:
		if s.hp<=0.:continue
		var z:float=lane+([0.,303.,416.][s.id])
		var x:float=335.*sin(z*.00077)+[0.,-290.,332.][s.id]
		s.pos=Vector3(x,0,z)
		s.yaw=atan(-335.*.00077*cos(z*.00077))
		# The closing flyby keeps sailing beyond the finish line. Crossing
		# it after the deadline must never promote a two-ship result.
		if not finished:s.safe=z<=EXIT

func enter(g):
	g.phase=0
	g.air.scene="ferry"
	g.sound.say("iceOrder iceCold",true)
	_wave(g)
	g.selection.assist(g)
	notice(g,"重启西灯塔，掩护三艘撤离船",6.)

func notice(g,info:String,length:=3.65):
	line=info
	remaining=length
	g.sound.play("radio",-17.)

func height(p:Vector3)->float:
	if p.y<455. and (operations.mode==Voyage.ICE or operations.pieces):
		var ice:=operations.height(p)
		if ice>0.:return ice
	for b in towers:
		var d:Vector3=p-b.pos
		if d.x*d.x+d.z*d.z<1089.:return 124. if d.x*d.x+d.z*d.z<220. else 14.
	for s in ships:
		if s.hp<=0.:continue
		var d:Vector3=p-s.pos
		if d.length_squared()>16000.:continue
		d=d.rotated(Vector3.UP,s.yaw)
		if absf(d.x)<20. and absf(d.z)<101.:
			return 52. if absf(d.z)<45. else 32. if absf(d.z)<76. else 16.
	return -INF

func survivors()->int:
	return int(ships[0].hp>0.)+int(ships[1].hp>0.)+int(ships[2].hp>0.)

func escaped()->int:
	return int(ships[0].safe)+int(ships[1].safe)+int(ships[2].safe)

func grade(g)->String:
	if escaped()==3 and dropped==0 and g.health>=60. and elapsed<=610.:return "S"
	if escaped()==3 and elapsed<=759.:return "A"
	return "B" if g.health>=35. else "C"

func reward(g)->int:
	return roundi((escaped()*1200.+maxf(0.,675.-elapsed)*14.+g.health*12.+cleansed*85.)*[.8,1.,1.5][g.host.difficulty]/10.)*10

func result()->String:
	return "撤离船 %d / 3 艘抵港，海峡航线恢复。"%escaped()

func task()->String:
	if finished:return "护航完成"
	if operations.active():return operations.prompt()
	if moored:return "船队等待灯塔"
	if lit==0:return "重启西灯塔"
	if active==1 and lit==1:return "重启东灯塔"
	if halo.live:return "打断光轮锁船"
	if sprint:return "冲刺抵港"
	if fairway:return "穿越领航环"
	if guiding:return "低空领航中"
	if released and not finished:return "击落极光一号" if danger==null and not _ace_down() else "护送船队抵港"
	return "拦截袭船机"

var leader
func _ace_down()->bool:
	return leader!=null and not leader.alive

func completed()->bool:
	# The destruction camera can finish between simulation steps.
	if finished:return true
	if not _ace_down() or survivors()<2:return false
	var count:=escaped()
	return count>=2 and (count==survivors() or left<=0.)

func advice()->String:
	if operations.active():return operations.advice()
	if moored or lit==0 or (lit==1 and active==1):return "靠近橙色灯塔 1120 m 内自动充能。角色充能更快。"
	if halo.live:return "贴近极光一号或目标船 1340 米内干扰。魔法命中或近距突击也能打断。"
	if fairway:return "飞过海面上的青色光环，带领船队加速抵港。"
	if screen.kite:return "青色光弧连起鸢与贼鸥。贴近任一架至 1550 米干扰，或用魔法打散。"
	if danger:return "优先截击 SKUA。船队附近按干扰键可消除袭船光弹。"
	if released and not _ace_down():return "锁定金环真身。破坏机械架势能打断折光攻击。"
	return "保护至少两艘船抵达北侧出口。雷达上的青色标记是船队。"

func priority(g)->bool:
	if operations.mode==Voyage.RESCUE and operations.relay_ready(g):return operations.priority(g)
	if operations.active() and (operations.manual or not danger or danger==g.target) and operations.priority(g):return true
	var chosen=danger if danger and danger.alive and g.target!=danger else leader if leader and leader.alive else danger
	if not chosen or not chosen.alive:return false
	if operations.active():operations.cancel_route()
	g.target=chosen
	g.lock=0.
	g.scan=0.
	g.duo.focus(chosen)
	return true

func _least_threatened()->int:
	var k:=-1
	var value:=-INF
	for i in ships.size():
		var s=ships[i]
		if s.hp<=0. or s.safe:continue
		var bias:float=s.hp+float((i+serial)%3)*6.
		for slot in skuas.values():
			if slot.boat==i:bias-=48.
		for b in bolts:
			if b.boat==i:bias-=38.
		if bias>value:
			value=bias
			k=i
	return k

func _spawn(g,role:String,side:int,i:int):
	serial+=1
	var hunter:=role=="SKUA"
	var ace:=role=="AURORA"
	var boat:=_least_threatened()
	if hunter and boat<0:return null
	var home:Vector3=ships[boat].pos if hunter else Vector3(0.,0.,lane)
	var p:=home+Vector3(side*(3510.+280.*i),1040.+i*300.,-1760.+side*520.)
	if not hunter:p=home+Vector3(side*(2880.+210.*i),1790.+235.*i,-840.+i*510.)
	if ace:p=Vector3(-2160.,1720.,lane-1730.)
	var u=g.new_unit("GUARD" if ace else "BANDIT",p,5 if ace else 0,false,i,"crow" if not hunter and not ace else "")
	u.name_=role+" %02d"%(1 if ace else serial)
	u.raider=hunter
	u.aux=not ace
	u.radius=27. if ace else 24.
	u.value=3350 if ace else 780 if hunter else 510
	u.hp=158.
	if ace:
		var hulls:=[540.,865.,1180.] if g.host.intel.flight.active else [680.,1150.,1550.]
		u.hp=hulls[g.host.difficulty]
	u.health=u.hp
	u.guard=[220.,315.,385.][g.host.difficulty] if ace else 0.
	u.armor=u.guard
	u.phase=serial*1.67
	var axis:=M.bearing(home-p)
	M.enter(u,axis,-.09,157.,axis,side,serial)
	if not ace:Tundra.display(u,role,.0)
	if hunter:
		skuas[u]={"boat":boat,"state":0,"charge":0.,"age":0.,"wing":side,"exit":Vector3.ZERO,"number":0}
		u.delay=2.4
	return u

func _wave(g):
	var row=WAVES[wave]
	var side:int=row[1]
	for j in row[2]:
		if skuas.size()<3:_spawn(g,"SKUA",side if j==0 else -side,j)
	var count:int=row[3] if g.host.difficulty!=0 else mini(1,row[3])
	for i in count:
		if g.enemies.size()<6:_spawn(g,"KITE",side if i==1 else -side,i+1)
	wave+=1
	g.wave_count=wave
	if wave==2:g.calls.once(g,"iceRaid")
	if wave==4 and lit>0:g.calls.once(g,"nightWait")
	if wave==6 and ships[2].hp>0. and ships[2].hp<60.:g.calls.once(g,"nightHold")

func _ace(g):
	released=true
	g.phase=3
	g.stage_time=0.
	leader=_spawn(g,"AURORA",-1,0)
	g.boss=leader
	g.sound.song("core")
	g.sound.say("iceAce nightSpot",true)
	notice(g,"极光一号进场，识别带金环的真身",5.2)
	if g.host.highlights:g.movie("polar",3.42,leader.pos,"AURORA  01")
	g.foreshadow.reveal(g,3)

func _turn(g,u,point:Vector3,dt:float,speed:float,rate:float):
	var f:Dictionary=u.motion
	var goal:=point
	if u.alert>0.:
		goal=u.pos+M.direction(f.escape,f.rise)*1400.
		rate=2.31 if u.important else 1.69
		speed+=26.
	elif f.opening>.18:
		goal=u.pos+M.direction(f.level,.03)*710.
		rate=.74
	if absf(u.pos.x)>(11400. if operations.mode==Voyage.RESCUE else 6400.) or absf(u.pos.z)>13700.:goal=Vector3(0.,1160.,lane)
	g.steer_plane(u,goal,dt,speed,rate)
	f.yaw=M.bearing(u.vel)
	f.pitch=asin(clampf(u.vel.normalized().y,-1.,1.))
	f.bank=u.body.basis.get_euler().z

func fly(g,u,dt:float):
	if dt<=0. or not u.motion:return
	var rig:=u.body.get_node_or_null("Tundra") as Tundra
	if rig:
		var power:=.0
		match rig.variant:
			0:
				var pass_=skuas.get(u)
				if pass_ and pass_.state==1:power=.18+.82*pass_.charge/9.
			1:
				if screen.kite==u:power=1.
			2:
				if operations.masked>=0:power=clampf(.23+operations.jam_age*.2,.0,1.)
			3:
				if operations.rime.has(u) and operations.rime[u].tied:power=1.
		rig.pose(elapsed+u.phase,move_toward(rig.deployment,power,dt*1.55),not g.host.hud_shake)
	if u.retreat:
		_turn(g,u,u.pos+Vector3(0.,600.,-1600.),dt,248.,.65)
		return
	if u==operations.hunter.actor:
		operations.hunter.fly(g,operations,dt)
		return
	if u==screen.kite and screen.hunter.alive:
		screen.steer(g,self,dt)
		return
	if operations.rime.has(u):
		operations.fly(g,u,dt)
		return
	if skuas.has(u):
		_attack(g,u,skuas[u],dt)
		return
	var ace:bool=u==leader
	if ace and halo.live:
		_turn(g,u,halo.goal,dt,265.,1.91)
		return
	var at:Vector3=g.pos
	var center:=Vector3(0.,980.,lane)
	if operations.mode!=Voyage.RESCUE and at.distance_to(center)>5500.:at=center+center.direction_to(at)*3450.
	var side:float=u.motion.side
	var d:float=u.pos.distance_to(at)
	var a:float=elapsed*(.22 if ace else .14)+u.phase
	var swing:=Vector3(cos(a)*side*1120.,520.*sin(a*1.8),sin(a)*880.)
	var end:Vector3=at+swing*.48+g.velocity*.52
	if d<620. or cos(a)>.45:end=at+swing*1.28
	end.y=clampf(end.y,420.,4490.)
	_turn(g,u,end,dt,201. if ace else 174.,1.29 if ace else .83)
	if not prism.live:g.cues.turn(g,u,dt)

func _attack(g,u,r:Dictionary,dt:float):
	var s=ships[r.boat]
	if s.hp<=0. or s.safe:
		r.boat=_least_threatened()
		if r.boat<0:
			u.retreat=true
			return
		s=ships[r.boat]
	r.age+=dt
	var aim:Vector3=s.pos+Vector3(0.,540.,-440.)
	var distance:float=u.pos.distance_to(s.pos)
	if r.state==2:
		_turn(g,u,r.exit,dt,185.,1.25)
		if r.age>14.:
			r.state=0
			r.age=0.
			r.charge=0.
			r.wing*=-1
		return
	if r.state==0 and distance<3000.:
		r.state=1
		r.charge=0.
		if priority_sfx<=0.:
			g.calls.once(g,"iceRaid")
			g.sound.play("danger",-12.,.71)
			priority_sfx=4.
	if r.state==1:
		r.charge+=dt if u.alert<=0. else 0.
		if r.charge>=9. and elapsed-last_shot>2.8 and distance<3250.:
			bolts.append({"boat":r.boat,"age":0.,"from":u.pos,"p":u.pos,"prev":u.pos})
			launches+=1
			last_shot=elapsed
			g.sound.play("beam",-12.,.65)
			r.state=2
			r.age=0.
			r.number+=1
			r.exit=s.pos+Vector3(r.wing*3570.,1560.,1040.)
	_turn(g,u,aim,dt,142.,.92)

func _warning(g):
	danger=null
	threat_time=INF
	for u in skuas.keys():
		var r=skuas[u]
		if not u.alive:
			if r.state==1:
				stopped+=1
				g.bonus+=240
				g.duo.charge(g,4.)
			skuas.erase(u)
			continue
		if u.retreat or r.state==2:continue
		var s=ships[r.boat]
		var eta:=maxf(0.,9.-r.charge)+maxf(0.,u.pos.distance_to(s.pos)-3000.)/142.
		if eta<threat_time:
			danger=u
			threat_time=eta
		if r.state==1:
			var anchor:Vector3=s.pos+Vector3.UP*31.
			var t:=clampf(r.charge/9.,0.,1.)
			var c:=AMBER.lerp(PINK,t)
			for i in 9:
				var f:=fposmod(i/9.+elapsed*.27,1.)
				g.fx.streak(u.pos.lerp(anchor,f),u.pos.lerp(anchor,minf(f+.054,1.)),1.8+t*1.9,Color(c,.71))
			g.fx.orb(u.pos,12.+13.*t,Color(c,.7))

func _volley(g,dt:float):
	for i in range(bolts.size()-1,-1,-1):
		var b=bolts[i]
		var s=ships[b.boat]
		b.age+=dt
		var t:=clampf(b.age/3.8,0.,1.)
		b.prev=b.p
		b.p=b.from.lerp(s.pos+Vector3.UP*29.,t)+Vector3.UP*(sin(t*PI)*229.)
		var p:Vector3=b.p
		g.fx.streak(p,p+(b.prev-p).limit_length(24.)*6.,6.,PINK)
		g.fx.orb(p,19.,AMBER)
		var close:float=g.pos.distance_to(p)
		if shield>0. or g.pulse>0. and (close<1280. or g.pos.distance_to(s.pos)<1280.) or g.human and close<365.:
			if shield<=0.:g.calls.once(g,"nightSave")
			cleansed+=1
			g.bonus+=360
			g.duo.charge(g,8.)
			g.fx.burst(p,18.)
			g.sound.play("switch",-7.,1.2)
			notice(g,"拦截成功    /    船队安全    +360",1.8)
		elif s.safe or s.hp<=0.:pass
		elif t>=1.:
			s.hp=maxf(.0,s.hp-[19.,28.,36.][g.host.difficulty])
			dropped+=1
			g.fx.burst(p,55.)
			g.sound.play("explosion",-5.,.65)
			notice(g,"撤离船 0%d    /    "%(b.boat+1)+("失联" if s.hp<=0. else "受损    %d%%"%int(s.hp)),2.7)
			if s.hp<=0.:g.calls.once(g,"nightGone")
			elif s.hp<46.:g.calls.once(g,"nightHold")
		else:continue
		bolts.remove_at(i)

func _ignite(g,t):
	t.active=true
	t.charge=1.
	lit+=1
	shield=13.
	g.bonus+=1100
	g.duo.charge(g,18.)
	for s in ships:
		if s.hp>0.:s.hp=minf(100.,s.hp+18.)
	g.sound.play("magic",-4.,1.09)
	notice(g,("西" if lit==1 else "东")+"灯塔点亮    /    修复船体，护盾生效 13 秒",4.6)
	if lit==2:g.sound.song("ship")
	g.calls.once(g,"iceWest" if lit==1 else "iceBoth")
	if lit==1 and g.calls.once(g,"nightCall"):g.sound.say("nightLight"+g.host.partner())

# After the captain falls, one low precision pass can open the tidal
# current. The surviving ships keep sailing even if the pilot declines.
func _fairway(g,home:Vector3,dt:float):
	if sprint or not _ace_down() or finished:return
	if not fairway:
		if lane<EXIT+490. or escaped()>=2:return
		fairway=Voyage.Visual.hoops(self,false)
		var p:=home+Vector3(0.,575.,-1310.)
		p.z=maxf(EXIT-215.,p.z)
		fairway.position=p
		var forward:=Vector3(g.pos.x-p.x,.0,g.pos.z-p.z)
		if forward.length_squared()>1.:fairway.look_at(p+forward)
		prev_gate=g.pos
		g.calls.once(g,"iceSprint")
	var now:Vector3=fairway.to_local(g.pos)
	var before:Vector3=fairway.to_local(prev_gate)
	prev_gate=g.pos
	fairway.rotate_object_local(Vector3.BACK,.48*dt)
	var offset:=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,before,now)
	if absf(offset.z)<59. and Vector2(offset.x,offset.y).length()<=420.:
		pilot_gate=g.human
		sprint=true
		fairway.queue_free()
		fairway=null
		shield=maxf(shield,8.)
		g.bonus+=630
		g.sound.play("magic",-5.,1.2)
		g.fx.burst(g.pos+g.front*105.,46.)
		notice(g,"领航成功    /    船队全速进港   +630",3.)

func _sail(g,dt:float):
	shield=maxf(0.,shield-dt)
	if operations.active():return
	if active==0 and lit==1 and lane<=2140.:
		active=1
		g.phase=2
		g.stage_time=0.
		g.sound.song("gate")
		g.calls.once(g,"iceEast")
		notice(g,"东灯塔已接通，请前往东岸充能",5.)
	var t=towers[active]
	if not t.active:
		var d:float=g.pos.distance_to(t.pos+RADIO)
		if d<=REACH:
			t.charge+=dt/(1.25 if g.human else 5.)
			if t.charge>=1.-.00001:_ignite(g,t)
	var limit:float=EXIT-420. if t.active else t.pos.z+380.
	var wait:bool=lane<=limit and not t.active
	if wait and not moored:notice(g,"航道未点亮，船队停航等待",4.)
	moored=wait
	# Flying low above the convoy when the skies are clear lets it
	# sprint. The encounters follow the fleet, so none get skipped.
	var home:=Vector3(335.*sin(lane*.00077),0.,lane)
	_fairway(g,home,dt)
	gap=gap+dt if not g.enemies and not bolts and not moored else 0.
	guiding=gap>1. and g.pos.y<=960. and home.distance_squared_to(g.pos)<1900.*1900.
	if guiding:lead_time+=dt
	if gap>2. and not shown_help:
		shown_help=true
		notice(g,"低空领航    /    在船队上空 960 米以下飞行可提速",5.)
	lane=maxf(limit,lane-CRUISE*dt*(4.6 if sprint else 1.95 if guiding else 1.24 if gap>3. else 1.))
	_place()
	if lit==1 and active==0:g.phase=1

func tick(g,dt:float):
	if finished:
		end_delay-=dt
		_service(g,dt)
		if end_delay<=0.:g.ended(true,"极夜渡航    /    护航成功")
		return
	# Advance the convoy only up to the deadline within the last frame.
	dt=minf(dt,maxf(.0,deadline-elapsed))
	elapsed+=dt
	left=maxf(0.,deadline-elapsed)
	g.air.age=elapsed
	remaining=maxf(0.,remaining-dt)
	priority_sfx-=dt
	var previous:=lane
	_sail(g,dt)
	operations.advance(g,dt,previous)
	# Patrols guard stretches of the strait, not fixed minutes. A rescue
	# detour must not bank up several waves at the same point.
	if not operations.active():
		if wave<WAVES.size() and (START-lane)/CRUISE>=WAVES[wave][0] and escaped()<2:_wave(g)
		if not released and lane<(-2640. if operations.checkpoint==2 else -2040.) and lit==2:
			if not g.foreshadow.begin(g,3,Vector3(-2160.,1720.,lane-1730.)):_ace(g)
	if released and leader.alive and not g.cut:
		ace_time+=dt
		if not halo.live:prism.advance(g,dt,leader,ships)
		halo.tick(g,dt)
	elif halo.live:halo.clear()
	_warning(g)
	screen.advance(g,self,dt)
	_volley(g,dt)
	if survivors()<2:
		g.ended(false,"撤离船损失过半")
	elif completed():
		finished=true
		if fairway:
			fairway.queue_free()
			fairway=null
		for u in g.enemies:u.retreat=true
		g.projectiles.clear()
		g.incoming.clear()
		g.target=null
		g.phase_done=true
		end_delay=4.2
		shield=6.
		g.sound.play("ok")
		notice(g,"北侧出口已开放    /    船队通过",4.)
	elif left<=0.:g.ended(false,"未能在极夜结束前完成护航")
	elif left<45. and not alert:
		alert=true
		notice(g,"剩余 45 秒    /    尽快完成护航",4.)
	_service(g,dt)

func _service(g,dt:float):
	marine.update(g,dt,ships,towers)

func radar(chart):
	operations.radar(chart)
	for i in 2:
		var t=towers[i]
		var p:Vector2=chart._project(t.pos)
		if i==active or t.active:
			chart.h.draw_arc(p,6.,0.,TAU,18,CYAN if t.active else AMBER,2.1,true)
	for s in ships:
		if s.hp<=0.:continue
		var p:Vector2=chart._project(s.pos)
		chart.h.draw_rect(Rect2(p-Vector2(3.,3.),Vector2(6.,6.)),PINK if s.hp<35. else CYAN)
	if chart._wide:
		var a:Vector2=chart._project(Vector3(0.,0.,lane))
		var b:Vector2=chart._project(Vector3(0.,0.,EXIT))
		chart.h.draw_dashed_line(a,b,Color(CYAN,.64),1.55,6.)

func cinema(g,dt:float):
	var t:=clampf(1.-g.cut_left/g.cut_duration,0.,1.)
	if g.cut=="polar" and operations.active():
		operations.cinema(g,t)
	elif g.cut=="polar":
		var p:Vector3=leader.pos
		var b:Basis=leader.body.basis
		var ease:=smoothstep(.0,1.,t)
		g.cam.position=p+b*Vector3(lerpf(39.,-12.,ease),6.5+sin(t*PI)*3.,lerpf(-51.,-27.,ease))
		g.cam.look_at(p+b*Vector3(4.7,0.,0.))
		g.cam.fov=lerpf(39.,51.,ease)
		for side in [-1,1]:
			var e:Vector3=p+b*Vector3(side*3.1,.0,6.)
			g.fx.streak(e,e+b.z*120.,.56,Color("7effdb"))
	elif g.victory:
		lane-=dt*CRUISE
		_place()
		_service(g,dt)
		var p:=Vector3(0.,38.,lane+185.)
		g.cam.position=p+Vector3(-750.+t*680.,180.+125.*t,-840.)
		g.cam.look_at(p+Vector3.UP*70.)
		g.cam.fov=54.
	else:
		var p:Vector3=g.pos
		g.cam.position=p+Vector3(cos(t)*41.,14.,sin(t)*35.)
		g.cam.look_at(p)
		g.cam.fov=49.

func ward(g,u,magic:bool,own:bool)->float:
	if screen.intercept(g,self,u,magic,own):return .0
	if u==leader and halo.live:return halo.scale_hit(g,magic,own)
	return operations.ward(g,u,magic,own)

func snapshot(_g)->Dictionary:
	var v:=operations
	return {"lane":lane,"elapsed":elapsed,"serial":serial,"wave":wave,"dropped":dropped,
		"cleansed":cleansed,"stopped":stopped,"launches":launches,"lead_time":lead_time,
		"ships":[ships[0].hp,ships[1].hp,ships[2].hp],"lit":lit,
		"rescued":v.rescued,"pilot_lifts":v.pilot_lifts,"cracked":v.cracked,
		"stolen":v.stolen,"pulses":v.pulses,"left":left,"relay_used":v.relay_used}

func restore(g,d:Dictionary):
	for u in g.enemies:
		u.alive=false
		u.body.queue_free()
	g.enemies.clear()
	g.projectiles.clear()
	g.incoming.clear()
	g.target=null
	g.selection.clear()
	g.selection.pinned=null
	g.cues.reset(g)
	g.sound.silence()
	bolts.clear()
	screen.clear()
	skuas.clear()
	danger=null
	var leg:=clampi(int(d.leg),1,2)
	operations.checkpoint=leg
	operations.relay_used=d.get("relay_used",false)
	for key in ["rescued","pilot_lifts","cracked","stolen","pulses"]:
		operations.set(key,int(d.get(key,0)))
	for key in ["wave","serial","cleansed","stopped","dropped","launches"]:
		set(key,int(d.get(key,0)))
	elapsed=float(d.elapsed)
	lead_time=float(d.get("lead_time",0.))
	left=maxf(470. if leg==1 else 164.,float(d.left))
	deadline=elapsed+left
	lane=float(d.lane)
	lit=leg
	active=1 if leg==2 else 0
	for i in 2:
		towers[i].active=i<lit
		towers[i].charge=1. if i<lit else .0
	for i in 3:ships[i].hp=clampf(float(d.ships[i]),.0,100.)
	g.phase=leg
	g.stage_time=.0
	g.air.age=elapsed
	g.wave_count=wave
	shield=13.
	_place()
	_service(g,.0)
	g.sound.score.cue(g.sound,leg)
	g.sound.say("iceResume%d"%leg,true)
	notice(g,"恢复护航   /   前往东岸灯塔" if leg==1 else "恢复护航   /   迎击极光一号",4.)
