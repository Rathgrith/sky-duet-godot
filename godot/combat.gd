extends "res://encounter.gd"

# The primary flash uses real time, even during a partner slow-motion cut.
var primary_at:=-INF

const Signature=preload("res://magic/options/signature.gd")

class Shot:
	var signature:Signature.Trace
	var arcade_speed:=0.
	var special_id:=-1
	var seen:=false
	var missed:=false
	var pursuit:=0
	var deck_id:=-1
	var bead:=0
	var ground_stream:=false
	var wing_warned:=false
	var close_lamp:=false
	var p:Vector3
	var v:Vector3
	var who
	var kind:String
	var side:int
	var left:float
	var power:float
	var guided = false
	var phase:=0.
	var pattern:=false
	var cold = 0.0
	var grazed = false
	var radius = 1.7
	var nova:=false
	var age = 0.0
	var color:Color

var magic=preload("res://magic/duet.gd").new()
var plumes=preload("res://air/plumes.gd").new()
var portal=preload("res://duet/portal.gd").new()
var gun_delay = 0.0
var shot_delay = 0.0
var rack = [0.0,0.0]
var special = 0.0
var extra_sp=preload("res://magic/options/extras.gd").new()
var familiar_sp=preload("res://magic/options/constellation.gd").new()

func clear_options():
	for i in range(magic_queue.size()-1,-1,-1):
		if magic_queue[i][4]=="SP":magic_queue.remove_at(i)
	for i in range(projectiles.size()-1,-1,-1):
		if projectiles[i].signature:projectiles.remove_at(i)
	extra_sp.clear()
	familiar_sp.clear()

var spell = 0.0
var recharge = 0.0
const Cadence=preload("res://magic/cadence.gd")
var double = 0.0
var incantation:=0
var incantation_time:=-10.
var chant_glare:=0.

func announce_cast(kind:int):
	incantation=kind
	incantation_time=time
	chant_glare=.25 if kind==2 else .13
	shake=.50 if kind==2 else .38
	portal.cast(time,kind==2)

func silence_cast():
	incantation=0
	incantation_time=-10.
	chant_glare=0.
	double=0.
	flash=0.
	beam_focus=null
var strafe = 0
var salvo = 0
var followup = 0.0
var flash = 0.0
var warning_pos = Vector3.ZERO
var terrain_seen = true
var aa_sfx = 0.0
var hit_arc = 0.0
var mounts = []
var equipment=preload("res://magic/ordnance/mount.gd").new()
var gforce = 0.0

func scenery_fraction(a:Vector3,b:Vector3)->float:
	if mission==0 and (not sky or not sky.harbor):return INF
	if a.distance_squared_to(b)<.0001 or minf(a.y,b.y)>2600.:return INF
	if sky and sky.harbor and minf(a.y,b.y)>1120.:return INF
	var ray:=PhysicsRayQueryParameters3D.create(a,b,8)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return INF
	return clampf(a.distance_to(hit.position)/a.distance_to(b),0.,1.)

func hits_scenery(a:Vector3,b:Vector3):
	return is_finite(scenery_fraction(a,b))

func clear_path(a:Vector3,b:Vector3):
	if b.y < sky.height_at(b.x,b.z) or hits_scenery(a,b): return false
	var n = clampi(ceili(a.distance_to(b)/110.0),1,110)
	for j in range(1,n):
		var q = a.lerp(b,float(j)/n)
		if q.y<sky.height_at(q.x,q.z): return false
	return true

# A tower or ship can be part of a solid scene mesh. Test the path to
# its outer hit surface, never to a point inside its own walls.
func visible_contact(a,u):
	var delta=aim(u)-a
	var radius=minf(delta.length(),u.radius)
	return clear_path(a,a+delta.normalized()*(delta.length()-radius))

func closest_friend(u):
	var who = null
	var distance = u.pos.distance_squared_to(pos)*1.07
	for other in friends:
		if other.kind=="RECON": continue
		var d = u.pos.distance_squared_to(other.pos)
		if d < distance:
			who = other
			distance = d
	return who

# Air-to-air rails and evasive AI must agree on which contacts have a
# full flight model. In the valley only the two aces use that model.
func tracked_aircraft(u)->bool:
	return u.air and not u.motion.is_empty() and (mission in [0,3,4] or mission==1 and u.kind=="GUARD")

func launch_shot(start:Vector3,direction:Vector3,who,kind,side,power):
	var s = Shot.new()
	s.p = start
	s.who = who
	s.kind = kind
	s.side = side
	s.power = power
	s.guided = kind in ["MSL","SP","SPELL"]
	s.color = FX.HOT if side==2 else FX.SKY
	if kind in ["MAGIC","SPELL"]: s.color = FX.GOLD if host.pilot else FX.PINK
	s.radius=4. if s.guided else 1.7
	if kind=="SPELL":
		s.v=direction.normalized()*(1585.*.23)
		s.left=4.86
		s.radius=5.46
	elif s.guided:
		s.v = direction.normalized()*(410 if side!=2 else 320)
		s.left = 8 if side!=2 else 9
		if side==0 and who and who.air and not who.friend:
			if tracked_aircraft(who):
				s.special_id=host.plane if kind=="SP" else -1
				s.arcade_speed=2200. if s.special_id==2 else 1830. if s.special_id==3 else 1585.
				s.left=4.86
			elif mission!=0 and randf()<(.54 if who.important else .18):
				who.alert=randf_range(1.1,2.5)
	elif kind=="MAGIC":
		s.v = direction.normalized()*264.
		s.left = 4.86
		s.radius=1.72
	else:
		s.v = direction.normalized()*(2850 if side==0 else 2780 if kind=="AIDE" else 1420 if side==1 else 850)
		s.left = 1730./2850. if side==0 else 1.5 if side!=2 else 2.55
	projectiles.append(s)

func shoot_missile(u,kind="MSL",power=88):
	if not u or not u.alive: return
	var side = (1 if strafe%2 else -1)
	if kind=="MSL": strafe += 1
	if host.hud_shake:
		kick = minf(1.45,kick+.89)
		kick_side = clampf(kick_side+side*.16,-.24,.24)
	var start = pos+hero.basis.x*side*3.6-up*1.35
	var dir = front if not human else (aim(u)-pos).normalized()
	if human: start = pos+Vector3.UP
	if kind=="SP":
		Signature.enqueue(self,[u])
		return
	if kind=="MSL" and tracked_aircraft(u):
		start=pos+hero.basis*Vector3(3.99*side,-.56,-.89)
		dir=hero.basis*Vector3(.11*side,-.057,-1.)
	launch_shot(start,dir,u,kind,0,power)
	sound.play("missile" if not human else "magic",-6,randf_range(.95,1.12))
	shake = maxf(.085,shake)

const LOCK_DISTANCE = [5100,5940,5500,4710]
const LOCK_CONE:=.846

func reach(u)->float:
	if human:return duo.RANGE[host.pilot]
	return 2680. if mission==1 and not u.air else float(LOCK_DISTANCE[host.plane])

const RELOAD = [5.2,4.55,5.9,5.1]
const SP_RANGE = [4300.,3550.,5500.,1870.]
const SP_ARC = [.64,.76,.89,.18]
const SPECTRUM = ["ff1839","ff9021","ffef31","2fff96","1aceff","873bff","ff36c6"]
var magic_queue=[]
var beam_focus
var warning_eta=INF
var aim_feedback=0.
var aide=.82
var cast_round=0
var ready_sp=[]
var previous_seen
var kick=0.
var kick_side=0.

func clear_field(radius):
	var count=0
	for i in range(projectiles.size()-1,-1,-1):
		var shot=projectiles[i]
		if shot.side==2 and shot.p.distance_to(pos)<radius:
			projectiles.remove_at(i)
			if count<53: fx.orb(shot.p,4,Color(.3,.9,1,.8))
			count+=1
	if count:
		duo.charge(self,minf(12.,count*.52))
		bonus+=count*13

func sp_candidates():
	var list=[]
	if human or duo.recall or phase_done: return list
	if host.sp_mode>=3:return extra_sp.candidates(self)
	if host.sp_mode:return familiar_sp.candidates(self)
	var type=host.plane
	for u in enemies:
		if not u.alive or u.retreat or u.offline or u.friend: continue
		var v=aim(u)-pos
		if v.length_squared()>SP_RANGE[type]*SP_RANGE[type] or v.normalized().dot(front)<SP_ARC[type]: continue
		list.append(u)
	list.sort_custom(func(a,b):return a==target or b!=target and a.pos.distance_squared_to(pos)<b.pos.distance_squared_to(pos))
	var visible_targets:=[]
	for u in list:
		if not visible_contact(pos,u):continue
		visible_targets.append(u)
		if visible_targets.size()>=(4 if type==0 else 1):break
	return visible_targets

func sp_readout()->String:
	if host.sp_mode==1:return "%d/6"%floori(familiar_sp.energy)
	if host.sp_mode==2 and familiar_sp.held:return "%d%%"%mini(100,roundi(familiar_sp.hold_time*100./1.32))
	if host.sp_mode>=3:return extra_sp.status()
	return ""

func ability():
	if human or duo.recall or phase_done or cut or down or special>0. or mission==2:return
	var candidates=sp_candidates()
	if host.sp_mode and (candidates or host.sp_mode>=3 and extra_sp.self_cast(self)):
		special=.29 if host.sp_mode==1 else host.sp_cooldown()
		equipment.fire()
		ready_sp=[]
		if host.sp_mode!=1:announced("SP    /    "+host.sp_name(),1.13)
		if host.sp_mode>=3:extra_sp.cast(self,candidates)
		else:familiar_sp.cast(self,candidates)
		return
	if not candidates:
		announced("SP    /    前方没有可用目标",.9)
		return
	var mode=host.plane
	special=host.sp_cooldown()
	equipment.fire()
	Signature.enqueue(self,candidates)
	announced("SP    /    "+host.SP[mode]+(" ×%d"%candidates.size() if mode==0 else ""),1.13)

func light(u):
	return u.kind in ["BANDIT","INTERCEPTOR"]

func volley(nova):
	var others=[]
	var cap=duo.RANGE[host.pilot]
	for u in enemies:
		if u!=target and u.alive and not u.retreat and not u.offline and pos.distance_to(aim(u))<=cap and u.pos.distance_to(target.pos)<(820 if nova else 610):
			others.append(u)
	others.sort_custom(func(a,b):return a.pos.distance_squared_to(target.pos)<b.pos.distance_squared_to(target.pos))
	others=others.slice(0,2)
	var minor=light(target)
	var elite=target.kind in ["CROWN","GUARD"]
	var count=(7 if nova else 5) if minor or elite else (23 if nova else 13)
	var total=count+2*others.size()
	for i in total:
		var u=target if i<count else others[(i-count)%others.size()]
		var factor=.77 if i>=count else 1.12 if minor else 1.86 if target.kind=="CROWN" else 2.4 if elite else 1.51
		magic_queue.append([.051*i,u,(14. if nova else 18.7)*factor,i,"SPELL",TAU*i/total,nova])

func queue_tick(dt):
	for i in range(magic_queue.size()-1,-1,-1):
		var item=magic_queue[i]
		item[0]-=dt
		if item[0]>0: continue
		magic_queue.remove_at(i)
		var u=item[1]
		if item[4]=="SP":
			Signature.start(self,Shot.new(),item)
		elif u.alive and not u.retreat and not u.offline:
			var angle=item[5]
			var basis=pilot.basis
			var origin=pos+basis*Vector3(.86*(1 if item[3]%2 else -1),.15,-.47)
			var orbit=aim(u)-origin
			var v=(orbit+u.vel*minf(.67,orbit.length()*.69/1585.)).normalized()*.35+basis*Vector3(cos(angle),sin(angle)*.82+.29,.16)*1.23
			launch_shot(origin,v,u,"SPELL",0,item[2])
			projectiles.back().color=Color(SPECTRUM[item[3]%7])*1.7
			projectiles.back().nova=item[6]
			magic.chant.thread(projectiles.back(),angle,item[3],item[6])

func ignite():
	if not human:
		announced("按 V 脱离后可发动共鸣",1.)
	elif duo.sync<100:
		announced("共鸣积累中    %d%%"%int(duo.sync),1.)
	elif not target or not target.alive or target.retreat or target.offline:
		announced("暂时没有可锁定的目标",1.35)
	elif pos.distance_to(aim(target))>duo.RANGE[host.pilot]:
		announced("靠近目标后发动共鸣",1.25)
	else:
		double=Cadence.DURATION
		shot_delay=0.
		announce_cast(2)
		duo.sync=0.
		invulnerable=1.8
		spell=maxf(spell,1.25)
		clear_field(2600)
		pulse=.62
		sound.voice("link"+host.partner())
		volley(true)

func cast_spell():
	rider.flash=1.
	announce_cast(1)
	spell=7.9 if host.pilot else 6.2
	invulnerable=maxf(invulnerable,1.09)
	clear_field(343.)
	duo.slow=.19
	sound.voice("spark" if host.pilot else "dream")
	if host.pilot:
		flash=2.41
		beam_focus=target
		beam_dir=(aim(target)-pos).normalized()
	else:
		volley(false)

var beam_tip:=Vector3.ZERO

func beam_tick(dt):
	if beam_focus and beam_focus.alive: beam_dir=(aim(beam_focus)-pos).normalized()
	var origin=pos+beam_dir*1.1
	var beam_end=origin+beam_dir*1530.
	var end=beam_end
	if not clear_path(origin,end):
		var low=0.
		var high=1530.
		for i in 9:
			var mid=(low+high)*.5
			if clear_path(origin,origin+beam_dir*mid): low=mid
			else: high=mid
		end=origin+beam_dir*low
	beam_tip=end
	for enemy in enemies.duplicate():
		var point=aim(enemy)
		if not enemy.alive or Geometry3D.get_closest_point_to_segment(point,origin,end).distance_to(point)>enemy.radius+52 or not visible_contact(origin,enemy): continue
		var rate=123. if enemy==beam_focus else 65.
		if light(enemy):
			rate=lerpf(76.,48.,smoothstep(440.,1090.,pos.distance_to(point))) if enemy==beam_focus else 32.
		var bare:bool=enemy.guard<=0.
		var before:float=enemy.hp
		hurt(enemy,rate*dt,true)
		if bare and enemy.hp<before:sound.chant.hit(self,"beam",point)

func _charm(index:int,angle:float,value:float,echo:=0.,row:=0.):
	var side:=1. if index%2 else -1.
	var frame:Basis=rider.attitude
	var start:Vector3=pos+frame*Vector3(side*.86,.15,-.47)
	var line:Vector3=aim(target)-start
	var point:Vector3=(line+target.vel*minf(.67,line.length()*.69/1320.)).normalized()
	var axis:Vector3=(point+frame*Vector3(side,.34*sin(angle),0)*.28).normalized()
	if echo:
		start+=frame*Vector3(-echo*(1.25+.75*cos(row)),.22+row*1.18,.32)
		axis+=frame*Vector3(-echo*(.27+.18*cos(row)),row*.51,0)
	launch_shot(start,axis,target,"MAGIC",0,value)
	if echo:projectiles.back().color=Color("baf4ff" if host.pilot else "ffd07d")
	portal.pass_fx.charm(projectiles.back(),echo!=0.,index)

func primary_magic(distance):
	if not target or not target.alive or target.retreat or target.offline:return
	rider.fire=1.
	var cap=duo.RANGE[host.pilot]
	var strength=1.19 if distance<720 else 1.
	if target.kind=="CROWN": strength=lerpf(1.19,.57,smoothstep(520.,cap,distance))
	elif light(target): strength=lerpf(.81,.43,smoothstep(450.,cap,distance))*lerpf(.55,1.,smoothstep(0.,.78,duo.dwell))
	var value=(5.1 if host.pilot else 6.95)*strength*(1.+floor(spirit)*.05)
	_charm(cast_round,cast_round*.94,value)
	# Bank a single response. The next legal shot after the wind-up
	# sends a paper fan or a constellation from the dodge's trailing side.
	if rider.slip and rider.slip.ready and rider.slip.age>=duo.WINDUP and rider.slip.age<duo.SLIP_LIFE and duo.can_slip(self):
		var n:=4 if host.pilot else 3
		for i in n:
			_charm(cast_round+i+1,cast_round*.94+i+1,value*.91,rider.slip.side,i*2./(n-1)-1.)
		duo.counter=0.
		rider.slip.ready=false
		rider.slip.fired=rider.slip.age
	cast_round+=1
	gun_delay=(.068 if host.pilot else .102)/(1.38 if double>0 else 1.)
	sound.play("magic",-17,randf_range(.86,1.12))

func attack(dt):
	gun_delay -= dt
	shot_delay -= dt
	special -= dt
	equipment.tick(dt,special)
	recharge -= dt
	spell -= dt
	flash -= dt
	double = maxf(0.,double-dt)
	fire_sfx -= dt
	aide -= dt
	kick *= exp(-dt*11.2)
	kick_side *= exp(-dt*10.3)
	for i in 2:
		rack[i] = maxf(0,rack[i]-dt)
		if mounts: mounts[i].visible = rack[i]<=0
	if mission==0 and phase==6 and bastion.lost or mission==1 and ridge.complete or training_active() and phase_done:
		clear_options()
		return
	if host.sp_mode>=3:extra_sp.tick(self,dt)
	elif host.sp_mode:familiar_sp.tick(self,dt)
	if cut or down:return
	selection.update(self)
	if previous_seen!=target:
		previous_seen=target
		lock=0.
		scan=0.
	var distance=INF
	var facing=0.
	var locked=false
	if target:
		var v=aim(target)-pos
		distance=v.length()
		facing=v.normalized().dot(front)
		scan-=dt
		if scan<=0:
			scan=.1
			terrain_seen=visible_contact(pos,target)
		lock_range=reach(target)
		locked=not human and not duo.recall and facing>=LOCK_CONE and distance<=lock_range and terrain_seen
		var old=lock
		lock=minf(1.,lock+dt/.31) if locked else 0.
		if old<1. and lock>=1.: sound.play("lock",-7)
	else: lock=0.
	duo.track(self,dt,distance)
	ready_sp = sp_candidates() if special<=0 else []
	if duo.recall or mission==2: return
	var trigger=Input.is_action_pressed("primary") or human and Input.is_key_pressed(KEY_SPACE)
	Aircraft.set_casting(pilot,human and (trigger or flash>0))
	if trigger and (target and distance<=lock_range if human else gun_delay<=0):
		primary_at=time
	if trigger and gun_delay<=0:
		if human:
			if target and distance<=lock_range: primary_magic(distance)
		else:
			var point=pos+hero.basis*Vector3(.86 if cast_round%2 else -.86,.03,-5.7)
			var dir=front
			cast_round+=1
			if target and distance<1730 and facing>(.998 if target.alert>0 else .993 if expert else .96):
				dir=(aim(target)+target.vel*(distance/2850.)-point).normalized()
			launch_shot(point,dir,target,"GUN",0,3.28*[1.,.92,1.14,.96][host.plane])
			gun_delay=.056
			sound.play("gun",-11,randf_range(.86,1.12))
			shake=maxf(shake,.025)
	if Input.is_action_just_pressed("second"):
		if locked: duo.buffer=.21
		elif not human or distance>lock_range: announced("超出符卡射程    /    V 战机追击" if human else "NO LOCK    /    目标未锁定",.85)
	if human:
		if Input.is_action_just_pressed("second") and spell<=0 and target and not target.retreat and distance<=lock_range and terrain_seen: cast_spell()
		if flash>0: beam_tick(dt)
		if target and aide<=0 and distance<(lock_range*1.22 if light(target) else 3560.):
			aide=(1.55 if light(target) else .95)/(1.38 if double>0 else 1.)
			for side in [-1,1]:
				var p=hero.position+hero.basis*Vector3(side*2.46,0,-4.52)
				launch_shot(p,aim(target)-p,target,"AIDE",1,4.41)
	elif (duo.buffer>0 or Input.is_action_pressed("second")) and shot_delay<=0 and locked and lock>=1 and rack.min()==0:
		var slot=strafe%2
		if rack[slot]>0: slot=1-slot
		rack[slot]=RELOAD[host.plane]*.38
		strafe=slot
		duo.buffer=0.
		shot_delay=.236
		shoot_missile(target)
	duo.buffer=maxf(0.,duo.buffer-dt)
	if not human and not (Input.is_action_pressed("standard") and rescue.active) and not (mission==1 and ridge.express.chord):
		if Input.is_action_just_pressed("sp"):
			if not extra_sp.trigger(self) and special<=0.:
				if host.sp_mode==1 and familiar_sp.energy<1.:announced("浮游炮    /    能量恢复中",.7)
				else:ability()
		elif host.sp_mode==1 and Input.is_action_pressed("sp") and special<=0. and ready_sp:ability()
	if Input.is_action_just_pressed("jam") and recharge<=0 and not Input.is_action_pressed("standard"):
		recharge=6.7 if host.plane==1 else 8.2
		pulse=.62
		sound.play("pulse",-6)
		var radius:=610. if human else 1030.
		clear_field(radius)
		rival.jam(self)
		if mission==0 and air.vault:air.vault.jam(self)
		if mission==1:ridge.express.jam(self)
		if rescue._valid(self) and rescue.wing.pos.distance_to(pos)<=radius:rescue.end(self,true)
		invulnerable=maxf(1.17,invulnerable)
	if Input.is_action_just_pressed("team") and not Input.is_action_pressed("standard"): ignite()
	queue_tick(dt)


func projectile_tick(dt):
	inbound.clear()
	incoming.clear()
	warning_eta=INF
	var urgent=[]
	var closest = 1e12
	for i in range(projectiles.size()-1,-1,-1):
		var s = projectiles[i]
		s.left -= dt
		s.age += dt
		if s.signature:
			if Signature.advance(self,s,dt):
				projectiles[i]=projectiles.back()
				projectiles.pop_back()
			continue
		var player_hit = s.side==2 and s.who==null
		var live = player_hit or s.who and s.who.alive and not s.who.offline
		var point = pos if player_hit else (aim(s.who) if live else s.p+s.v)
		var v = point-s.p
		var distance = v.length()
		if s.side==2 and s.who and s.who.kind=="FALCON" and not live:s.left=0.
		if s.side==1 and s.kind in ["MSL","AA"]: orders.amend(self,s,dt,live)
		elif s.kind=="SPELL":
			# Launch the seven-colour ribbons outwards. They curl back in
			# two beats, with the long tails catching up during the second.
			if not live or s.who.retreat:s.left=0.
			else:
				var focus=(v+s.who.vel*minf(.29,distance*.55/1585.)).normalized()
				var curl=(3.2 if s.age<.172 else 9.)+24.*(1.-smoothstep(50.,240.,distance))
				var span=1585.*lerpf(.23,1.,smoothstep(0.,.483,s.age))
				s.v=s.v.normalized().lerp(focus,1.-exp(-curl*dt)).normalized()*span
		elif s.kind=="MAGIC":
			if not live or s.who.retreat:
				s.left=0.
			else:
				var curl=16.+24.*(1.-smoothstep(50.,240.,distance))
				var wanted=(v+s.who.vel*minf(.29,distance*.55/1320.)).normalized()
				var pace=1320.*lerpf(.2,1.,smoothstep(0.,.178,s.age))
				s.v=s.v.normalized().lerp(wanted,1.-exp(-dt*curl)).normalized()*pace
		elif s.kind=="AIDE" and live:
			var wanted=(v+s.who.vel*minf(.48,distance/1570.)).normalized()
			s.v=s.v.normalized().lerp(wanted,1.-exp(-dt*26.)).normalized()*2780.
		elif s.guided and s.left>0:
			var old = s.v.normalized()
			var goal = v.normalized()
			if s.pattern:
				cues.animate(self,s,goal,distance,dt)
			elif s.arcade_speed:
				if live:Evasion.advance(s,v,distance,dt)
				else:s.left=0.
			else:
				var agility = 1.85 if s.side==2 else 3.2
				var standard:bool=s.side==0 and s.kind=="MSL"
				if standard:agility=lerpf(2.3,1.54,smoothstep(.22,.84,s.age))
				if live and s.age>.18 and old.dot(goal)<(.67 if standard else .14): s.cold = 1
				if live and not player_hit and s.who.alert>0 and distance<600 and s.kind=="MSL": agility = .36
				if s.cold==0:
					var correction = old.cross(goal)
					if correction.length_squared()>.000001: old = old.rotated(correction.normalized(),minf(agility*dt,old.angle_to(goal)))
				s.v = old*minf(650 if s.side==2 else 1090,s.v.length()+dt*550)
			if player_hit and distance>.001 and not phase_done and not (mission==0 and air.pending):
				var approach=(s.v-velocity).dot(goal)
				var eta=distance/maxf(100.,approach)
				if approach>=(75. if s.cold else 15.):
					if distance<=1920. and eta<=2.75:
						urgent.append({"eta":eta,"pos":s.p,"shot":s})
					elif not inbound or eta<inbound.eta:
						inbound={"eta":eta,"distance":distance,"pos":s.p,"shot":s}
		var next = s.p+s.v*dt
		if live and s.side!=2 and not s.who.air and distance<s.v.length()*dt+180.:
			var entry=Geometry3D.segment_intersects_sphere(s.p,next,point,s.who.radius)
			if entry: next=entry[0]
		var floor_ = sky.height_at(next.x,next.z)
		var blocked = false
		if next.y<floor_+28 and dt>.008:
			var mid = s.p.lerp(next,.5)
			blocked = mid.y<sky.height_at(mid.x,mid.z)
		if next.y<maxf(sky.water_level,floor_) or blocked or hits_scenery(s.p,next):
			s.left = 0
			fx.trail(next,UP*4,9,Color(1,.68,.32,.7),.25)
		if s.left>0. and duo.sweep(self,s,next):
			s.left=0.
			if s.pursuit and s.pursuit==rescue.serial and rescue._valid(self):rescue.end(self,true)
		if s.kind=="GUN" and s.side==0 and s.left>0:
			var best=INF
			for enemy in enemies:
				if not enemy.alive or enemy.offline or enemy.pos.distance_squared_to(next)>180000.: continue
				var at=aim(enemy)
				var miss=Geometry3D.get_closest_point_to_segment(at,s.p,next).distance_squared_to(at)
				if miss<best and miss<pow(enemy.radius+6.,2.):
					best=miss
					s.who=enemy
					point=at
					distance=s.p.distance_to(at)
					live=true
		var contact:=false
		if live and s.left>0 and distance<s.v.length()*dt+180:
			var r = (2.5 if human else 12.3)+s.radius if player_hit else s.who.radius+(11 if s.guided else 6 if s.side==0 else 0)
			if s.arcade_speed:r=s.who.radius+9.
			var near = Geometry3D.get_closest_point_to_segment(point,s.p,next)
			var ally_hit:bool=s.side==2 and not player_hit and s.who.kind=="FALCON"
			if ally_hit:
				var rain:bool=s.ground_stream or s.deck_id>=0
				r=23. if rain else 29. if s.guided else 17.
				if rain and not s.wing_warned and near.distance_squared_to(point)<7396. and clear_path(near,point):
					s.wing_warned=true
					orders.wing[s.who.site].under_fire=duo.simulation_time+1.2
			elif s.side==1:r=s.who.radius+(9. if s.guided else 6.)
			if near.distance_squared_to(point)<r*r and (not (ally_hit or player_hit) or clear_path(near,point)):
				contact=true
				if player_hit: damaged(s.power,s.kind,s.p,near)
				elif s.who.kind=="FALCON":
					orders.hit(self,s)
				else:
					var exposed:bool=s.kind=="SPELL" and s.who.guard<=0.
					var before:float=s.who.hp
					hurt(s.who,s.power,s.kind in ["MAGIC","SPELL"],s.side==0,s.kind=="MAGIC",s.kind=="AIDE",s.guided,near)
					if exposed and s.who.hp<before:sound.chant.hit(self,"nova" if s.nova else "dream",point)
				if s.kind=="SPELL": magic.chant.contact(self,s,near)
				elif s.guided: fx.burst(near,12)
				else: fx.orb(near,9,FX.HOT)
				s.left = 0
		# A direct contact wins over grazing, even during a dash.
		if player_hit and s.left>0. and next.distance_squared_to(pos)<8100.:
			duo.near_pass(self,s,next,dt)
		if s.arcade_speed and live and not contact and not s.missed and (s.left<=0. and s.age>=4.86 or s.left>0. and s.cold and next.distance_squared_to(point)>distance*distance):
			s.missed=true
			if s.side==0:verdict.miss(self,s.who)
			if hit_time<=0.:
				feedback="MISSED"
				hit_time=.86
		if s.left<=0 or s.cold and s.age>2 and not s.pattern and not s.arcade_speed:
			if not s.arcade_speed and s.kind in ["MSL","SP"] and s.side==0 and live and not contact and (s.cold or s.age>7.95):
				verdict.miss(self,s.who)
				if hit_time<=0:
					feedback = "MISSED"
					hit_time = .86
			projectiles[i] = projectiles.back()
			projectiles.pop_back()
		else:
			if s.deck_id>=0 or s.ground_stream:
				bastion.lamps.draw(self,s,next)
				s.p=next
				continue
			if s.kind=="SPELL" or s.kind=="MAGIC" and portal.pass_fx.charms.has(s):
				s.p=next
				continue
			if s.kind in ["MAGIC","RIBBON","DRUM"]:
				fx.orb(s.p,2.6,s.color)
				fx.orb(s.p,5.8,Color(s.color,.3))
			if s.guided:
				plumes.follow(self,s,s.p,next,dt)
				if not s.cold:
					fx._sprite(1,next,6.2,Color(1.,.48,.107,.59),0.,3.,1.,0.,1.5)
					fx.streak(s.p,next,.69,s.color)
			else: fx.streak(s.p-s.v*(.044 if s.guided else .016),next,1.1 if s.guided else .55,s.color)
			s.p = next
	if inbound:
		if inbound.shot.left<=0.: inbound.clear()
		else: inbound.erase("shot")
	if urgent:
		urgent.sort_custom(func(a,b):return a.eta<b.eta)
		for cue in urgent:
			if cue.shot.left<=0.: continue
			incoming.append(cue.pos)
			if cue.eta<warning_eta:
				warning_eta=cue.eta
				warning_pos=cue.pos
				closest=pos.distance_to(warning_pos)
	warning -= dt
	if incoming and warning<=0:
		warning = clampf(closest*.00023,.13,.56)
		sound.play("danger",-7,1.15 if closest<840 else 1)
	duo.resolve(self,dt)
	if pulse>0:
		pulse -= dt
		fx.orb(pos,(.62-pulse)*470,Color(.15,.8,1,pulse*.6))

func steer_plane(u,goal:Vector3,dt,cruise,turn):
	var heading = -u.body.basis.z
	var delta = (goal-u.pos).normalized()
	var ground = 0.0
	for distance in [0,220,470,770]:
		var at = u.pos+heading*distance
		ground = maxf(ground,sky.height_at(at.x,at.z))
	if u.launch>0:
		u.launch -= dt
		delta = (FWD+UP*.58).normalized()
		cruise = 114
	elif u.pos.y<ground+215:
		delta.y = clampf((ground+285-u.pos.y)/285,.27,2.2)
		delta = delta.normalized()
	if u.pos.y>6300: delta.y = -.46
	var bank = clampf(-u.body.basis.x.dot(delta)*2.15,-1.21,1.21)
	var cross = heading.cross(delta)
	if cross.length_squared()>.000001:
		heading = heading.rotated(cross.normalized(),minf(heading.angle_to(delta),turn*dt))
	var side = planar(heading).cross(UP)
	var stable = Basis.looking_at(heading,side.cross(heading))
	var actual = (stable.inverse()*u.body.basis).get_euler().z
	u.body.basis = stable*Basis(FWD,-lerp_angle(actual,bank,1-exp(-dt*2.7)))
	u.vel = heading*clampf(cruise-heading.y*43,87,340)
	u.pos += u.vel*dt
	var y = sky.height_at(u.pos.x,u.pos.z)
	if u.pos.y<y+18: u.pos = Vector3(u.pos.x,y+18,u.pos.z)
	animate_traffic(u,dt,bank,u.alert>0)

func actors(dt):
	aa_sfx -= dt
	threat = maxf(0,threat-dt)
	if mission!=2: cues.begin(self,dt)
	if mission==0: rescue.step(self)
	var previous_warning=lock_warning
	lock_warning=null
	lock_progress=0.
	if mission==0 and phase==6: bastion.advance(self,dt)
	if mission==1 and not rival.practice and not ridge.express.solo: ridge.pressure.step(self,dt)
	if mission!=2: orders.tick(self,dt)
	for u in friends+enemies:
		if not u.alive or u.offline or u.deck_id>=0 or u==fairies.actor: continue
		if mission==1 and not u.air: continue
		var flying:float=dt
		if u.kind=="INTERCEPTOR" and u.launch>0:
			flying=scramble.lift(u,dt)
			if u.launch>0. or not u.sea_flight:continue
		if mission==2 or not u.air and u.kind not in ["SEAL","FORTRESS","GATE"] or u.friend: u.delay -= dt
		u.gun -= dt
		if mission in [0,3,4] and u.air and not u.friend and u.motion:Evasion.step(self,u,flying)
		elif mission!=1 or u!=ridge.storm.ace and u!=ridge.phoenix.actor:u.alert-=dt
		if u.friend and u.kind=="FALCON":
			orders.step(self,u,dt)
			continue
		u.armor_time -= dt
		if u.armor>0 and u.guard<=0 and u.armor_time<=0:
			u.guard = u.armor*.65
			aegis.reform(self,u)
		if u==rival.actor:
			rival.fly(self,u,flying)
			continue
		if mission==0 and air.vault and u==air.vault.actor:continue
		if mission==1 and u==ridge.express.actor:
			ridge.express.fly(self,u,flying)
			continue
		if mission==1 and u==ridge.phoenix.actor:
			ridge.phoenix.fly(self,u,flying)
			continue
		if mission==1 and u==ridge.storm.ace:
			if u.retreat:steer_plane(u,u.pos+(-u.body.basis.z+Vector3.UP*.19)*900.,flying,324.,.8)
			else:ridge.storm.fly(self,u,flying)
			continue
		if mission==4 and u.air and not u.friend:
			solstice.fly(self,u,flying)
			continue
		if mission==3 and u.air and not u.friend:
			ferry.fly(self,u,flying)
			continue
		if u.kind in ["CORE","RELAY","SEAL","HANGAR","RECON"] or u.raider: continue
		if u.kind=="GATE":
			var a=u.phase+duo.simulation_time*.118
			var former:Vector3=u.pos
			if training_active():
				u.pos=Motion.local(u.station,drill.orbit_yaw,sin(a)*442.,sin(a*2.)*123.,cos(a)*341.)
			else:u.pos=u.station+Vector3(cos(a)*217,sin(a*1.48)*121,sin(a)*146)
			u.vel=(u.pos-former)/maxf(dt,.0001)
			if u.pos.distance_squared_to(pos)>1: u.body.look_at(pos)
			if mission==0:cues.turn(self,u,dt)
			continue
		if u.kind=="FORTRESS": continue
		if not u.air and u.pos.distance_squared_to(pos)>18000000: continue
		if mission==0 and u.air and u.motion:
			if flying>0.:Motion.course(self,u,flying)
			if not u.retreat:
				if u==rescue.foe:rescue.fire(self)
				else:cues.turn(self,u,dt)
			continue
		var other = closest_friend(u)
		var goal = aim(other) if other else pos
		var d = goal-u.pos
		var dist = d.length()
		var fire = true
		var heading = d.normalized()
		if u.air:
			var cruise = 177.0 if not u.important else 211.0
			var turn = .67 if not u.important else 1.02
			var intercept = goal
			var side = Vector3(sin(u.phase),0,cos(u.phase))
			if u.alert>0:
				intercept = u.pos+side*1200+UP*(450 if u.slot%2 else -380)
				turn = 1.42
			elif u.kind in ["CROWN","GUARD"]:
				var course=squad.move(self,u)
				intercept=course[0]
				cruise=course[1]
				turn=course[2]
			elif dist<460 or (dist<1240 and sin(time*.59+u.phase)>.42):
				intercept = u.pos+side*1150+UP*sin(time+u.phase)*430
			elif u.pos.distance_to(pos)>7300:
				intercept = pos
				cruise = 271
			else:
				intercept += side*minf(470,dist*.14)
			if u.motion and (not u.important or u.motion.stage=="entry"):
				if flying>0.:Motion.course(self,u,flying)
			else: steer_plane(u,intercept,dt,cruise,turn)
			if u.launch>0 or u.retreat: continue
			if mission!=2:
				if u==rescue.foe:rescue.fire(self)
				else:cues.turn(self,u,dt)
				continue
			if -u.body.basis.z.dot(heading)<.47: fire=false
		if not fire or dist>3950 or dist<30: continue
		if not other and u.kind not in ["TANK","AA","FLAK","CIWS"] and dist>440 and u.delay>0 and u.delay<2.35:
			var amount=1.-u.delay/2.35
			if amount>lock_progress and clear_path(u.pos,pos):
				lock_progress=amount
				lock_warning=u
		if u.delay>0 and (u.gun>0 or dist>2000): continue
		var origin = u.pos if u.air else aim(u)
		if other and not other.air:
			if not visible_contact(origin,other): continue
		elif not clear_path(origin,goal): continue
		var own = 2
		if u.kind not in ["TANK","AA","FLAK","CIWS"] and u.delay<=0 and dist>440:
			var amount = 13
			u.delay = (randf_range(6.0,12.0) if not u.important else randf_range(3.9,6.8))*[1.21,1.0,.82][host.difficulty]
			launch_shot(origin,heading,other,"MSL",own,amount)
			if other==null: threat = 1.35
			if dist<1800: sound.play("missile",-19,.9)
		if dist<(1210 if u.air else 1960) and u.gun<=0 and u.kind!="SAM":
			u.gun = .117 if u.air else .076
			if u.air and sin(time*3+u.phase)<-.08: continue
			var advance = other.vel if other else velocity
			var prediction = goal+advance*(dist/875.0)*(.87+.11*sin(time*1.88+u.phase))
			prediction += Vector3(18*sin(time*4+u.phase),14*cos(time*2.4+u.phase),0)
			launch_shot(origin,prediction-origin,other,"AA",own,2.6)
			if aa_sfx<=0 and dist<1150:
				sound.play("gun",-18,.72)
				aa_sfx = .105

	if lock_warning and not previous_warning and not incoming:
		sound.play("danger",-12,1.18)
