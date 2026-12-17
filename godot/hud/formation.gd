extends "res://hud/ink.gd"
## The pilot remains the HUD reference until the aircraft reaches the rider.
## The rendezvous tape reads separation, independent of the switch timer.

# Keep the mission line and the rolling graze row on one left margin.
func air_report(g) -> void:
	if h.minimal.active(g):
		h.minimal.report(g)
		return
	var count:="%d / %d"%[g.air.total-g.air.remaining(g),g.air.total]
	if g.recon and g.recon.alive:count="%d / 3"%g.wave_count
	place(Vector2(35.,32.)*SCALE,0.,SCALE)
	wash(129,17,244,62,Color("00132176"))
	word(2,1,"TIME",15,MINT)
	word(114,1,"%02d:%02d"%[int(g.time)/60,int(g.time)%60],20,PAPER,2,58.)
	h.box(124,-6,1,14,Color("b5ffdb86"))
	word(135,1,"SCORE",15,MINT)
	word(291,1,"%07d"%(g.score+g.bonus),21,PAPER,2,88.)
	word(2,29,"TGT",16,MINT)
	word(61,29,g.air.task(g),17,PAPER,0,178.)
	word(291,29,count,20,AMBER,2,49.)
	h.box(2,44,289,1.2,Color("8cffc979"))
	place()

func dials(g) -> void:
	var tint:=Color("ffda81") if h.host.pilot else Color("ff99a7")
	var protected:bool=g.invulnerable>0.
	var target:=Vector2(800.,450.)
	if g.target and g.target.alive and not g.cam.is_position_behind(g.aim(g.target)):
		target=g.cam.unproject_position(g.aim(g.target))
	for sign_ in [1,-1]:
		var x:=73. if sign_==1 else 1527.
		if absf(target.y-436.5)<100. and sign_*(target.x-x)<202.: continue
		var left:bool=sign_==1
		var glow:=CYAN if left and protected else tint
		h.draw_set_transform(Vector2(x,436.5),0.,Vector2(sign_*SCALE,SCALE))
		path([Vector2(-6,-29),Vector2(94,-29),Vector2(111,-12),Vector2(111,20),Vector2(102,29),Vector2(-6,29),Vector2(-26,12),Vector2(-26,-12)],Color("061931e0"),Color("b7ebff66"))
		line([Vector2(65,-29),Vector2(94,-29),Vector2(108,-15)],glow,1.8)
		h.bar(Vector2(35,2),Vector2(100,2),Color("c7e0f547"))
		h.bar(Vector2(96,-24),Vector2(104,-16),glow)
		place(Vector2(x,436.5),0.,SCALE)
		h.draw_circle(Vector2.ZERO,26.,Color("051226d9"),true,-1.,true)
		h.draw_arc(Vector2.ZERO,26.,0.,TAU,64,Color("accbe55e"),1.3,true)
		if left:
			var speed:=roundi(g.speed*3.6)
			word(35,-13,str(speed),18 if speed>999 else 22,PAPER,0,36.)
			word(101,-11,"km/h",11 if speed>999 else 13,FAINT,2,28.)
			_movement(g,tint)
			if protected and not h.minimal.active(g):
				path([Vector2(-12,33),Vector2(111,33),Vector2(111,49),Vector2(104,56),Vector2(-12,56)],Color("052038ee"),Color("90f9ff77"))
				line([Vector2(-3,39),Vector2(3,37),Vector2(9,39),Vector2(8,46),Vector2(3,51),Vector2(-2,46),Vector2(-3,39)],CYAN,1.5)
				word(18,44,"护身",13,CYAN)
				word(99,44,clock(g.invulnerable),15,PAPER,2)
		else:
			word(-48,-13,str(roundi(g.pos.y)),22,PAPER,2,48.)
			word(-33,-11,"m",13,FAINT,2)
			_altitude(g,tint)
	place()

func _movement(g,tint:Color) -> void:
	var yaw:float=g.rider.yaw
	var v:Vector3=g.velocity
	var vec:=Vector2(v.x*cos(yaw)+v.z*sin(yaw),v.x*sin(yaw)-v.z*cos(yaw))
	var course:=atan2(vec.x,vec.y)
	var moving:=smoothstep(1.,16.,vec.length())
	var charge:float=g.rider.fuel/g.rider.CAPACITY
	var color:=AMBER if g.rider.spent else CYAN if charge<1. else tint
	for i in 8:
		var d:=Vector2.UP.rotated(TAU*i/8.)
		h.bar(d*20.,d*(22. if i%2 else 24.),Color("98c1e479") if i%2 else FAINT,1.1)
	for i in 4:
		var start:float=-PI*.5+.066+i*TAU*.25
		var amount:=clampf(4.*charge-i,0.,1.)
		if amount>0.: h.draw_arc(Vector2.ZERO,26.,start,start+amount*(PI*.5-.132),20,color,2.7,true)
	var r:=3.+(1.-moving)*2.6
	h.draw_arc(Vector2.ZERO,r,0.,TAU,20,Color("c1eef580") if moving>.25 else color,1.35,true)
	if moving>.01:
		path([Vector2(0,-18).rotated(course),Vector2(8,-3).rotated(course),Vector2(0,-6).rotated(course),Vector2(-8,-3).rotated(course)],Color(color,moving))
		line([Vector2(-5,3).rotated(course),Vector2(0,1).rotated(course),Vector2(5,3).rotated(course)],Color(PAPER,moving),1.56)
	else: h.draw_circle(Vector2.ZERO,1.88,PAPER)
	if g.rider.spent:
		word(35,15,"冷却" if g.rider.cooling>0. else "回充",13,FAINT)
		word(101,15,clock(g.rider.cooling) if g.rider.cooling>0. else "%d%%"%floori(charge*100.),15,AMBER,2)
	elif g.rider.powered or charge<1.:
		word(35,15,"推进" if g.rider.powered else "恢复",13,FAINT)
		word(101,15,clock(g.rider.fuel),15,CYAN,2)
	elif not h.host.simple_ui:
		h.box(35,7,33,16,tint)
		word(51.5,15,"RT" if h.host.pad else "Shift",13,INK,1,32.,false)
		word(101,15,"推进",14,PAPER,2)

func _altitude(g,tint:Color) -> void:
	var climb:=roundi(g.velocity.y)
	var y:=clampf(-climb/102.,-1.,1.)*16.
	var color:=FAINT if climb==0 else CYAN if climb>0 else Color("ffda81")
	for a in [0.,PI]: h.draw_arc(Vector2.ZERO,26.,a-.66,a+.66,16,tint,2.4,true)
	h.bar(Vector2(0,-18),Vector2(0,18),Color("93bfdd62"))
	for n in range(-2,3):
		var r:=2. if n else 11.
		h.bar(Vector2(-r,n*8),Vector2(r,n*8),Color("abd4eb9c"),1.24)
	var arrow:=signi(climb)
	if arrow:
		h.bar(Vector2.ZERO,Vector2(0,y),color,2.)
		line([Vector2(-5,y),Vector2(0,y-5*arrow),Vector2(5,y)],color,1.8)
	h.bar(Vector2(-13,y),Vector2(13,y),color,2.4)
	h.draw_circle(Vector2(0,y),3.3,INK)
	h.draw_circle(Vector2(0,y),2.1,PAPER)
	word(-35,15,("+" if climb>0 else "")+str(climb)+" m/s",15,color,2)

func rendezvous(g) -> void:
	var r:Dictionary=g.duo.recall
	var follow:=smoothstep(0.,r.duration,r.age)
	place(Vector2(148.5,436.5),0.,SCALE)
	h.box(-45,-33,90,50,Color("04182bd4"))
	word(0,-20,"战机接应",13,ICE,1)
	word(0,1,distance(g.hero.position.distance_to(g.pilot.position)),18,PAPER,1,84.)
	h.box(-45,15,90.*follow,2,ICE)
	place()

func _ticks(x:float,y:float,count:int,pitch:float,amount:float,color:Color) -> void:
	var end:=pitch-3.
	for i in count:
		var fraction:=clampf(amount-i,0.,1.)
		path([Vector2(x-1,y+4),Vector2(x+1,y-4),Vector2(x+end+1,y-4),Vector2(x+end-1,y+4)],Color("041e25db"),Color("99c3c8ae"),.8)
		if fraction>0.:
			path([Vector2(x-1,y+3),Vector2(x+.5,y-3),Vector2(x+.5+fraction*end,y-3),Vector2(x-1+fraction*end,y+3)],color)
		x+=pitch

func _ribbon(y:float,c:Color,progress:float,hot:=false) -> void:
	var left:=Color("051625a1")
	var middle:=Color("031625d6")
	var band:=Color("452e16cf") if hot else Color("0d3240ad")
	var tail:=Color("453018e6") if hot else Color("041929b0")
	h.draw_polygon([Vector2(-6,y-4),Vector2(0,y-11),Vector2(34,y-11),Vector2(34,y+11),Vector2(-6,y+11)],[left,left,middle,middle,left])
	h.draw_polygon([Vector2(34,y-11),Vector2(182,y-11),Vector2(182,y+11),Vector2(34,y+11)],[middle,band,band,middle])
	h.draw_polygon([Vector2(182,y-11),Vector2(242,y-11),Vector2(242,y+5),Vector2(236,y+11),Vector2(182,y+11)],[band,tail,tail,tail,band])
	line([Vector2(-6,y+5),Vector2(-6,y-5),Vector2(0,y-11),Vector2(17,y-11)],c,1.7)
	if progress>0.:
		var stop:=31.+clampf(progress,0.,1.)*205.
		h.bar(Vector2(31,y+11),Vector2(236,y+11),Color(c,.29),1.3)
		h.bar(Vector2(31,y+11),Vector2(stop,y+11),c,1.5)
		if stop<233.: h.bar(Vector2(stop-1,y+11),Vector2(stop+1,y+8),PAPER,1.8)

const Cadence=preload("res://magic/cadence.gd")

func _sync(g,ready:bool) -> void:
	var active:bool=g.double>0.
	var fill:=clampf(g.double/Cadence.DURATION if active else g.duo.sync*.01,0.,1.)
	var armed:=active or ready
	var cx:=138.
	for s in [-1.,1.]:
		var ink:=DIM if not armed and g.duo.sync>=100. else AMBER if s<0. else ICE
		for j in 5:
			var f:=clampf(fill*5.-j,0.,1.)
			var x:float=cx+s*(6.+j*5.8)
			var top:float=77.73-.36*j
			var foot:float=85.06-.44*j
			var sweep:float=2.29*s
			var d:float=4.05*s
			path([Vector2(x,foot),Vector2(x+sweep,top),Vector2(x+sweep+d,top-.42),Vector2(x+d,foot-.42)],Color("04212e"),Color("a0dce491"),.74)
			if f>0.: path([Vector2(x,foot-.43),Vector2(x+sweep,top+.46),Vector2(x+sweep+d*f,top+.46-.42*f),Vector2(x+d*f,foot-.43-.42*f)],ink)
	var note:=Cadence.phase(Cadence.DURATION-g.double) if active else 0.
	var shimmer:=pow(sin(PI*note),2.) if active and h.host.hud_shake else 0.
	var r:=5.19+shimmer if armed else .5+3.22*fill
	path([Vector2(cx-5.63,81),Vector2(cx,74.6),Vector2(cx+5.63,81),Vector2(cx,87.4)],INK,AMBER if armed else Color("8fbcc899"))
	path([Vector2(cx-r,81),Vector2(cx,81.-1.08*r),Vector2(cx+r,81),Vector2(cx,81.+1.08*r)],PAPER if armed else ICE)

func _row(key:String,name_:String,y:float,value:String,tint:Color) -> void:
	word(10,y,key,14,DIM if tint==DIM else FAINT,1,27.)
	word(31,y,name_,17,tint)
	word(236,y,value,17,tint,2,70.)

func _recovery(y:float,remaining:float,total:float,length:=68.) -> void:
	if remaining<=0.: return
	line([Vector2(177.-length,y),Vector2(177,y)],Color("385565"),3.2,true)
	h.bar(Vector2(177.-length,y),Vector2(177.-length*clampf(remaining/total,0.,1.),y),ICE,2.5)

# Fit all three values as one row. The aircraft and time are still readable
# on the longer Super Hornet line and when the pilot earns a full 15%.
func _trio(y:float,first:String,fs:int,fc:Color,middle:String,ms:int,mc:Color,last:String,ls:int,lc:Color) -> void:
	var a:=_digits.get_string_size(first,0,-1,fs).x
	var m:=_digits.get_string_size(middle,0,-1,ms).x
	var z:=_digits.get_string_size(last,0,-1,ls).x
	var em:=a/fs+m/ms+z/ls
	var low:=minf(12.,190./em)
	var k:=clampf((190.-low*em)/maxf(.001,a+m+z-low*em),0.,1.)
	var p:=floori(lerpf(low,fs,k)+.33)
	var q:=floori(lerpf(low,ms,k)+.33)
	var r:=floori(lerpf(low,ls,k)+.33)
	var x:=31.+_digits.get_string_size(first,0,-1,p).x
	var end:=236.-_digits.get_string_size(last,0,-1,r).x
	word(31,y,first,p,fc)
	word((x+end)*.5,y,middle,q,mc,1,maxf(10.,end-x-10.))
	word(236,y,last,r,lc,2)

func _machine(g,partner:String,key:String,extension:float) -> void:
	var pad:bool=h.host.pad
	var forced:bool=g.return_t>0. and g.duo.last_forced
	var wait:float=maxf(g.return_t,g.recovery)
	var switching:=wait>0.
	var track:bool=g.target and g.target.alive and not g.phase_done
	var scan:float=g.duo.scan
	var ready:bool=not switching and track and g.duo.ready and scan>=1.
	var range_hint:bool=track and scan>=1. and not ready
	var status:=clock(wait) if switching else "LINK" if ready else "脱离" if not track else "≤ "+distance(g.duo.RANGE[h.host.pilot]) if range_hint else "%d%%"%floori(scan*100.)
	var tone:=RED if forced else DIM if switching else AMBER if ready else ICE
	var duration:float=g.duo.rescue_duration+2.8 if g.duo.last_forced else g.duo.pickup_pose.get("window",2.8)
	_ribbon(56,tone,1.-clampf(wait/maxf(.01,duration),0.,1.) if switching else scan if track and not range_hint else 0.,ready)
	word(10,56,key,14,DIM if switching else AMBER if ready else FAINT,1,27.)
	word(31,56,partner,17,PAPER if ready else tone)
	word(236,56,status,19 if ready else 17,tone,2,80.)
	if g.return_t>0.:
		word(124,56,"紧急回收" if forced else "已归位",14,RED if forced else MINT,0,60.)
		var gain:String=h.relay_hud.bank_line(g)
		if gain and extension>.3:word(236,181,gain,14,RED if forced else MINT,2,203.)
	elif not switching and track:
		if ready:
			var edge:=218.-_digits.get_string_size(status,0,-1,19).x
			for i in [edge-8.,edge]:line([Vector2(i-4,51),Vector2(i+1,56),Vector2(i-4,61)],AMBER,2.)
		elif not range_hint:word(126,56,"SCAN",14,DIM)
	var total:int=g.rack.count(0.)
	var color:=MINT if total else DIM
	_row("[B]" if pad else "[F]","MSL",83,"%d / 2"%total,color)
	var reload_time:float=g.RELOAD[h.host.plane]*.38
	var next:float=g.rack.min() if total==0 else g.rack.max()
	_ticks(92,83,2,29.,total+(1.-next/reload_time if total<2 else 0.),color)
	_row("[A]" if pad else "[J]","GUN",107,"∞",AMBER if Input.is_action_pressed("primary") else MINT)
	var n:int=g.ready_sp.size()
	_row("[→]" if pad else "[G]","SP",131,g.sp_readout() if g.sp_readout() else clock(g.special) if g.special>0. else "LOCK ×%d"%n if n else "RDY" if g.extra_sp.self_cast(g) else "待锁定",DIM if g.special>0. else AMBER if n else MINT)
	word(76,131,h.host.sp_name(),14,DIM if g.special>0. else MINT,0,62. if g.special>0. else 87.)
	if h.host.sp_mode==1:_ticks(135.,131.,6,7.,g.familiar_sp.energy,ICE)
	else:_recovery(131,g.special,h.host.sp_cooldown(),34.)
	_row("[↑]" if pad else "[R]","ECM",156,clock(g.recharge) if g.recharge>0. else "RDY",DIM if g.recharge>0. else MINT)
	_recovery(156,g.recharge,6.7 if h.host.plane==1 else 8.2)

func systems(g) -> void:
	var r:Dictionary=g.duo.recall
	var extension:=smoothstep(0.,.32,1.14-g.detach if g.human else g.return_t)
	var height:=156.+25.*extension
	var depth:=94. if r else height
	var partner:="MARISA" if h.host.pilot else "REIMU"
	var jet:String=h.host.PLANES[h.host.plane].to_upper()
	var key:="[X]" if h.host.pad else "[V]"
	var health:=RED if g.health<28. else ICE if g.invulnerable>.04 else MINT
	place(Vector2(1600.-270.*SCALE,900.-(height+35.)*SCALE),0.,SCALE)
	wash(139.,depth*.49,215.,depth*.94,Color("011627c1"))
	h.draw_texture_rect(h.chant.PATCH[h.host.pilot],Rect2(-13,-12.8,42,25.9),false)
	var units:=clampi(floori(g.spirit),0,3)
	if g.human:
		var shield:="护身 "+clock(g.invulnerable) if g.invulnerable>0. else "一击归机"
		var color:=ICE if g.invulnerable>0. else AMBER
		if units:_trio(0.,partner,22,PAPER,"+%d%%"%(units*5),14,AMBER,shield,14,color)
		else:
			word(31,0,partner,22,PAPER)
			word(236,0,shield,14,color,2)
	elif not r and (g.duo.burst>0. or g.overdrive>0.):
		var title:="RUSH "+clock(g.overdrive) if g.overdrive>0. else "突进 "+clock(g.duo.burst)
		_trio(0.,"DUET 07",22,PAPER,jet,14,MINT,title,15,AMBER if h.host.pilot else Color("ffb7b5"))
	else:
		word(31,0,"DUET 07",22,PAPER)
		word(236,0,jet,17,MINT,2)
	h.bar(Vector2(31,14),Vector2(236,14),Color(ICE if g.human else MINT,.68),1.3)
	h.bar(Vector2(0,14),Vector2(18,14),AMBER if h.host.pilot else Color("ff737c"),2.3)
	word(31,30,"HP",17,health)
	_ticks(76,30,10,10.5,g.health*.1,health)
	word(236,30,"%d%%"%ceili(g.health),18,health,2)
	if r:
		var meters:float=g.hero.position.distance_to(g.pilot.position)
		var elapsed:float=r.age
		_ribbon(56,DIM,elapsed/maxf(.01,g.return_t+elapsed))
		_row(key,partner,56,clock(g.return_t),DIM)
		word(124,56,"接应中",14,AMBER)
		word(31,83,"AI",16,ICE)
		_ticks(76,83,10,10.5,10.*smoothstep(0.,r.duration,r.age),ICE)
		word(236,83,distance(meters),15,ICE,2)
		place()
		return
	if not g.human:
		_machine(g,partner,key,extension)
		place()
		return
	var refund:=PackedStringArray()
	var heal:=minf(100.-g.health,units*2.)
	var shave:=minf(g.special,units*1.5)
	if heal>0.: refund.append("HP +"+h.relay_hud.gain(heal))
	if shave>0.: refund.append("SP −"+clock(shave))
	word(31,55,"灵力",14,ICE)
	_ticks(70,55,3,12.,g.spirit,AMBER if units==3 else ICE)
	word(236,55,"  ".join(refund) if refund else "%d / 3"%units,14 if refund else 16,AMBER if refund else ICE,2,124.)
	var target:bool=g.target and g.target.alive
	var valid:bool=target and g.terrain_seen and g.pos.distance_to(g.aim(g.target))<=g.lock_range and not g.phase_done
	var full:bool=g.duo.sync>=100.
	var active:bool=g.double>0.
	var state:=clock(g.double) if active else ("RDY" if valid else "靠近" if target else "选敌") if full else "%d%%"%floori(g.duo.sync)
	if active or (full and valid): _ribbon(81,ICE if active else AMBER,0.,true)
	_row("[↓]" if h.host.pad else "[X]","BURST" if active else "SYNC",81,state,AMBER if active or full and valid else DIM if full else ICE)
	_sync(g,full and valid)
	var skill:=clock(g.spell) if g.spell>0. else "RDY" if valid else "待锁定"
	_row("[B]" if h.host.pad else "[F]","极限火花" if h.host.pilot else "梦想封印",106,skill,DIM if g.spell>0. or not valid else ICE)
	_row("[↑]" if h.host.pad else "[R]","COVER",131,clock(g.recharge) if g.recharge>0. else "RDY",DIM if g.recharge>0. else ICE)
	_recovery(106,g.spell,7.9 if h.host.pilot else 6.2)
	_recovery(131,g.recharge,6.7 if h.host.plane==1 else 8.2)
	var hint:=clock(g.detach) if g.detach>0. else "突进 "+clock(.7+.4*units) if units else "归机"
	var tint:=DIM if g.detach>0. else AMBER if units else MINT
	_ribbon(156,tint,1.-g.detach/1.14 if g.detach>0. else 0.,units>0 and g.detach<=0.)
	word(10,156,key,14,DIM if tint==DIM else AMBER if units else FAINT,1,27.)
	_trio(156.,"DUET 07",17,tint,jet,15,PAPER,hint,17,tint)
	if extension>.3:
		var delta:Vector3=g.hero.position-g.pos
		word(31,181,"AI",16,MINT)
		word(77,181,"正在脱离" if g.detach>0. else "近身" if delta.length()<2. else bearing(g,delta),14,AMBER if g.detach>0. else MINT)
		word(236,181,distance(delta.length()),16,MINT,2)
	place()
func compass(g) -> void:
	var angle:=fposmod(rad_to_deg(atan2(g.front.x,-g.front.z)),360.)
	if h.minimal.active(g):
		h.flight_strip._heading(angle,g.boss!=null and g.boss.alive and not g.boss.offline)
		return
	place(Vector2(800.,31.8),0.,SCALE)
	for i in range(floori(angle/5.)-9,floori(angle/5.)+11):
		var x:float=(i*5.-angle)*4.7
		if absf(x)<29.: continue
		var major:bool=posmod(i,3)==0
		line([Vector2(x,-2),Vector2(x,9 if major else 3)],Color(MINT,.86),1.2,true)
		if major:
			var n:=posmod(i*5,360)
			word(x,21,["N","E","S","W"][n/90] if n%90==0 else "%03d"%n,13,MINT,1)
	path([Vector2(-24,-10),Vector2(24,-10),Vector2(24,11),Vector2(6,11),Vector2(0,16),Vector2(-6,11),Vector2(-24,11)],Color("04192fce"),Color("cbfff3cf"),1.12)
	word(0,0,"%03d"%posmod(roundi(angle),360),17,MINT,1)
	place()

func target(g,u,p:Vector2,d:float,selected:bool) -> void:
	var elite:bool=u.important
	var far:bool=g.human and (d>g.lock_range or not g.terrain_seen)
	var c:=Color("edc3ff") if elite else AMBER if far else ICE if g.human and selected else MINT
	var fp:=450./tan(deg_to_rad(g.cam.fov*.5))
	var r:=clampf(fp*u.radius/maxf(10.,-g.cam.to_local(g.aim(u)).z)*(1.22 if selected else 1.),24.4 if selected else 11.,72. if selected else 39.)
	var size:=18 if selected else 15
	var title:String=h.short_call(u)
	if g.human and g.duo.window>0. and u==g.duo.mark:
		title="破界 "+clock(g.duo.window)
		c=AMBER
	elif selected: title=("ACE  " if elite else "TGT  " if g.objective(u) else "OPT  ")+title
	var y:=p.y-r-(31. if elite else 23. if selected else 21.)
	var box:=Rect2(p.x-73.,y-13.,146.,30.)
	if selected or not h.tags.any(func(t):return t.intersects(box)):
		h.tags.append(box)
		wash(p.x,y,86.,22.,Color("04142979"))
		word(p.x,y,title,size,c,1,144.)
		if selected:
			var width:=126. if elite else 75.
			var x:=p.x-width*.5
			if u.armor>0.:
				h.box(x-1,y+10,width+2,5,INK)
				h.box(x,y+11,width*clampf(u.guard/u.armor,0.,1.),2.5,ICE)
			var a:=y+(17. if u.armor>0. else 12.)
			h.box(x-1,a-1,width+2,5,INK)
			h.box(x,a,width*clampf(u.hp/u.health,0.,1.),2.5,RED if u.hp<.3*u.health else c)
	var arm:=clampf(r*.5,10. if selected else 6.,20.)
	for x in [-1.,1.]:
		for b in [-1.,1.]:
			var q:=p+Vector2(x,b)*r
			line([q-Vector2(x*arm,0),q,q-Vector2(0,b*arm)],c,2.2 if selected else 1.55,true)
			if elite:
				q+=Vector2(x,b)*5.
				line([q-Vector2(x*8.,0),q,q-Vector2(0,b*8.)],c,1.4,true)
	if selected:
		var base:=p.y+r+20.
		var label_color:=AMBER if far else MINT
		wash(p.x,base,78.,20.,Color("00152554"))
		word(p.x-(20. if far else 0.),base,"%d m"%roundi(d),17,label_color,1,63.)
		if far: word(p.x+37.,base,"射程外" if g.terrain_seen else "遮挡",14,AMBER,1)
		h.tags.append(Rect2(p-Vector2(r+9.,r+8.),Vector2(2.*r+18.,2.*r+42.)))

func _label(p:Vector2,name_:String,c:Color,speaking:=false) -> bool:
	var width:=57. if speaking else 46.
	var area:=Rect2(p.x-width,p.y-11.,2.*width,22.)
	if p.y<101. or p.y>830. or p.x<width+10. or p.x>1590.-width: return false
	if h.tags.any(func(t):return t.intersects(area)): return false
	if p.y<146. and (p.x>1035. or absf(p.x-800.)<170.): return false
	if p.y>618. and (p.x<295. or p.x>1260.): return false
	if absf(p.y-436.)<124. and (p.x<247. or p.x>1353.): return false
	wash(p.x,p.y,width*1.45,19.,Color("02122576"))
	if speaking:
		for i in 4:
			var a:float=1.5+3.*(1.+sin(h.host.clock*21.+i*1.6))*.55
			h.box(p.x-width+5.+i*3.5,p.y-a,1.9,2.*a,c)
	word(p.x+(10. if speaking else 0.),p.y,name_,17 if speaking else 16,c,1,width*2.-(20. if speaking else 3.))
	h.tags.append(area)
	return true

func formation(g) -> void:
	h.escort_hud.formation(g)

func radar_caption(g,limit:float) -> void:
	if g.target and g.target.alive:
		h.box(40,614,29,21,MINT)
		word(54,624,"TGT",12,INK,1,27.,false)
		var label:String=h.short_call(g.target)
		var w:=clampf(_digits.get_string_size(label,0,-1,15).x+14.,83.,138.)
		h.box(69,614,w,21,Color("041529df"))
		word(75,624,label,15,PAPER,0,w-8.)
	word(214,624,("自动追踪" if g.pilot_auto else "手动飞行") if g.human else ("专家模式" if g.expert else "标准模式"),14,MINT)
	if not g.human and not g.duo.recall and not h.finale.active and g.mission==0:
		h.box(69,856,170,29,Color("051529de"))
		h.box(69,856,2,23,MINT)
		h.box(238,856,2,23,MINT)
		word(81,869,"%.1f KM"%(limit/1000.),14,MINT)
		word(227,869,"按住 View" if h.host.pad else "按住 1 展开",14,PAPER,2)
		return
	h.box(117,861,72,22,Color("051421d9"))
	h.box(117,861,2,22,MINT)
	h.box(188,861,2,22,MINT)
	word(154,872,"%.1f KM"%(limit/1000.),14,MINT,1)
