extends "res://hud/formation.gd"
const Command:=preload("res://hud/command.gd")
const Cut:=preload("res://hud/summit.gd")
const Curtain:=preload("res://hud/curtain.gd")
const LILAC:=Color("e9c1ff")
var active:=false
var _command
var _cut
var _curtain
var _report_bottom:=0.
var _lock_slot:=-1
var _lock_time:=0.

func _init(canvas):
	super(canvas)
	_command=Command.new(canvas)
	_cut=Cut.new(canvas)
	_cut.command=_command
	_curtain=Curtain.new(canvas)

func special(g) -> bool:
	return _cut.special(g)

func label(u) -> String:
	return Command.callsign(u,true)

func begin(g) -> void:
	if h.host.intel.flight.active:
		_report_bottom=_command.drill(g) if g.phase==7 and not g.cards.sample else 76.
	else:_report_bottom=_command.report(g,g.bastion)
	if not g.target or g.lock<1. or g.human: _lock_slot=-1

func _frame(p:Vector2,r:float,col:Color,elite:bool,progress:float,snap:float,extra:bool) -> void:
	var locked:=progress>=1.
	var seg:=clampf(r*.46,8.,18.)+(3. if locked else 0.)
	if not locked and progress>0.:
		h.draw_arc(p,r-4,-PI*.5,TAU*progress-PI*.5,64,INK,4.,true)
		h.draw_arc(p,r-4,-PI*.5,TAU*progress-PI*.5,64,col,2.,true)
	for i in 4:
		place(p,PI*.5*i)
		if locked:
			var sweep:=.135+snap*.65
			h.draw_arc(Vector2.ZERO,r-4,-PI*.5-sweep,-PI*.5+sweep,16,INK,4.,true)
			h.draw_arc(Vector2.ZERO,r-4,-PI*.5-sweep,-PI*.5+sweep,16,PAPER,2.25,true)
			line([Vector2(-r,seg-r),Vector2(-r,4-r),Vector2(4-r,-r),Vector2(seg-r,-r)],AMBER,2.65,true)
		else: line([Vector2(-r,seg-r),Vector2(-r,-r),Vector2(seg-r,-r)],col,2.12,true)
		if elite or extra and i<2:
			var a:=r+5.
			line([Vector2(-a,8.-a),Vector2(-a,-a),Vector2(8.-a,-a)],LILAC if elite else AMBER,1.55,true)
	place()
	if snap>0.: h.draw_arc(p,r+20.*(1.-snap),0.,TAU,64,Color(PAPER,snap*.9),2.25,true)

func _panel(p:Vector2,size:Vector2,r:float,offset:float,above:bool) -> Vector2:
	var s:float=-1. if above else 1.
	var anchor:=p+Vector2(0.,s*(r+offset))
	for option in [anchor,p+Vector2(r+size.x*.5+13.,s*r*.6),p+Vector2(-r-size.x*.5-13.,s*r*.6)]:
		var area:=Rect2(option-size*.5,size)
		if Rect2(14.,61.,1572.,782.).encloses(area) and not h.tags.any(func(t):return t.intersects(area)):
			h.tags.append(area)
			return option
	anchor.x=clampf(anchor.x,15.+size.x*.5,1585.-size.x*.5)
	anchor.y=clampf(anchor.y,85.,807.)
	h.tags.append(Rect2(anchor-size*.5,size))
	return anchor

func _other(g,u,p:Vector2,r:float) -> void:
	if h.tags.any(func(t):return t.has_point(p)): return
	var cannon:bool=u.kind in ["AA","CIWS"]
	var boss:bool=u==g.boss
	var crown:bool=u.kind=="CROWN"
	var col:=Color("ffc296") if crown and u.site==1 else ICE if crown and u.site==2 else AMBER if crown else MINT
	if cannon:
		if g.target and g.target.alive and g.cam.unproject_position(g.aim(g.target)).distance_to(p)<54.: return
		var mark:=[]
		for i in 6: mark.append(p+Vector2.from_angle(i*PI/3.-PI*.5)*11.)
		var tint:=ICE if u.kind=="AA" else LILAC
		path(mark,Color("01172980"),INK,3.)
		line(mark+[mark[0]],tint,1.7)
		line([p+Vector2(-6,0),p+Vector2(0,-4),p+Vector2(6,0),p+Vector2(0,4),p+Vector2(-6,0)],tint,1.2)
		return
	if boss:
		r=clampf(r*.8,21.,72.)
		h.draw_rect(Rect2(p-Vector2.ONE*r,Vector2.ONE*2.*r),Color(INK,.81),false,3.)
		h.draw_rect(Rect2(p-Vector2.ONE*r,Vector2.ONE*2.*r),Color(ICE,.85),false,1.4)
		if not crown: return
	else:
		r=clampf(r*.69,13.,31.)
		_frame(p,r,LILAC if crown else col,false,0.,0.,false)
		if crown: line([p+Vector2(-4,-r-3),p+Vector2(0,-r-7),p+Vector2(4,-r-3)],PAPER,1.5,true)
	var delta:=Vector2(0,-r-22.)
	var side:float=-1. if u.site<0 else 1.
	for at in [p+delta,p+Vector2(side*(r+59.),0),p-delta]:
		if _label(at,label(u),col): break

func contact(g,u,p:Vector2,d:float,selected:bool) -> void:
	var depth:float=maxf(1.,-g.cam.to_local(g.aim(u)).z)
	var fp:=450./tan(deg_to_rad(g.cam.fov*.5))
	var r:=clampf(fp*u.radius/depth*1.22,24.,92.)
	if not selected:
		_other(g,u,p,r)
		return
	var progress:=0. if g.human or g.duo.recall else clampf(g.lock,0.,1.)
	var locked:=progress>=1.
	if locked and (_lock_slot!=u.slot or _lock_time>g.time):
		_lock_slot=u.slot
		_lock_time=g.time
	var snap:=1.-smoothstep(0.,.34,g.time-_lock_time) if locked and h.host.hud_shake else 0.
	var crown:bool=u.kind=="CROWN"
	var elite:bool=crown or u.kind=="FORTRESS"
	var far:bool=d>g.lock_range
	var col:=LILAC if g.human and elite else AMBER if locked or crown or far and g.human else LILAC if elite else ICE if g.human else MINT
	var top:bool=u==g.boss
	var guard:bool=u.armor>0.
	var hue:=ICE if Command.physical(u) else Command.PINK
	var body:=Command.PINK if Command.physical(u) else ICE
	var tag:String=("ACE   " if crown else "TGT   " if top else "OPT   ")+Command.callsign(u)
	r+=16.*(1.-smoothstep(0.,1.,progress) if progress>0. else 1.-smoothstep(0.,.32,g.duo.dwell))
	_frame(p,r,col,elite,progress,snap,u in g.ready_sp)
	h.tags.append(Rect2(p-Vector2.ONE*(r+6.),Vector2.ONE*(2.*r+12.)))
	var tint:=AMBER if crown else col
	var title:=_panel(p,Vector2(244. if crown else 186.,26. if top else 42.),r,24. if top else 34.,true)
	wash(title.x,title.y,146. if crown else 118.,23.,Color("04142995"))
	word(title.x-(21. if crown else 0.),title.y,tag,19,tint,1,191.)
	if crown: word(title.x+98.,title.y,["星环","绯扇","冰镜"][clampi(u.site,0,2)],14,MINT,1)
	if not top:
		var span:=136. if guard else 76.
		for i in (2 if guard else 1):
			var shield:bool=guard and not i
			var fraction:float=u.guard/u.armor if shield else u.hp/u.health
			var y:=title.y+12.+i*5.
			h.box(title.x-span*.5-1.,y-1.,span+2.,4.5,INK)
			if fraction>0.: h.box(title.x-span*.5,y,span*clampf(fraction,0.,1.),2.5,hue if shield else body if guard else tint)
	var base:=_panel(p,Vector2(129.,25.),r,20.,false)
	wash(base.x,base.y,87.,21.,Color("0015257d"))
	if progress>0.:
		h.box(base.x-57,base.y-11,51,22,INK)
		h.box(base.x-56,base.y-10,49,20,PAPER if snap>.55 else col)
		word(base.x-32,base.y,"LOCK" if locked else "ACQ",15,INK,1,0.,false)
		word(base.x+28,base.y,"%d m"%roundi(d),18,col,1,60.)
		if not locked:
			h.box(base.x-57,base.y+12,114,3,INK)
			h.box(base.x-56,base.y+13,112.*progress,1.8,col)
	else:
		word(base.x-(20. if far else 0.),base.y,"%d m"%roundi(d),18,AMBER if far else col,1,67.)
		if far: word(base.x+43.,base.y,"射程外",14,AMBER,1)

func jets(g) -> void:
	var pad:bool=h.host.pad
	var hp:=RED if g.health<28. else ICE if g.invulnerable>.04 else MINT
	var link:bool=g.duo.ready
	var scan:float=g.duo.scan
	var wait:float=maxf(g.recovery,g.return_t)
	var status:=clock(wait) if wait>0. else "LINK" if link else "≤ "+distance(g.duo.RANGE[h.host.pilot]) if scan>=1. else "%d%%"%floori(scan*100.)
	var plate:=DIM if wait>0. else AMBER if link else ICE
	place(Vector2(1600.-270.*SCALE,900.-191.*SCALE),0.,SCALE)
	wash(139.,77.,215.,148.,Color("011627c1"))
	h.emblem(-13,0,42)
	word(31,0,"DUET 07",22)
	word(236,0,h.host.PLANES[h.host.plane].to_upper(),17,MINT,2)
	h.bar(Vector2(31,14),Vector2(236,14),Color(MINT,.68),1.3)
	h.bar(Vector2(0,14),Vector2(18,14),AMBER if h.host.pilot else Color("ff737c"),2.3)
	word(31,30,"HP",17,hp)
	_ticks(76,30,10,10.5,g.health*.1,hp)
	word(236,30,"%d%%"%ceili(g.health),18,hp,2)
	_ribbon(56,plate,scan if scan<1. and wait<=0. else 0.,link)
	_row("[X]" if pad else "[V]","MARISA" if h.host.pilot else "REIMU",56,status,plate)
	if wait>0. or scan<1.: word(126,56,"紧急回收" if wait>0. else "SCAN",14,RED if wait>0. else DIM)
	_row("[B]" if pad else "[F]","MSL",83,"%d / 2"%g.rack.count(0.0),MINT)
	for i in 2: _ticks(92.+29.*i,83.,1,29.,1.-g.rack[i]/(g.RELOAD[h.host.plane]*.38),MINT)
	_row("[A]" if pad else "[J]","GUN",107,"∞",MINT)
	_row("[→]" if pad else "[G]","SP",131,g.sp_readout() if g.sp_readout() else clock(g.special) if g.special>0. else "LOCK ×%d"%g.ready_sp.size() if g.ready_sp else "RDY",AMBER if g.ready_sp else DIM if g.special>0. else MINT)
	word(76,131,h.host.sp_name(),14,MINT,0,88.)
	_row("[↑]" if pad else "[R]","ECM",156,clock(g.recharge) if g.recharge>0. else "RDY",DIM if g.recharge>0. else MINT)
	_recovery(156,g.recharge,6.7 if h.host.plane==1 else 8.2)
	place()
func flight(g) -> void:
	if g.human: dials(g)
	elif g.duo.recall:
		rendezvous(g)
		h.air_data.tape(g,1.)

func _receipt(g) -> void:
	var tally:=0
	var rows:=0
	var y:float=_report_bottom+14.
	var now:float=g.time
	for event in g.bastion.chain_log:
		if now-event.at>3.5: break
		tally+=event.points
		if rows<3:
			var key:String=event.label.replace("SEAL","NODE")
			for name_ in ["AA","CIWS"]:
				if name_ in key: key=name_+(" L" if "PORT" in key else " R")
			var row:float=y+25.+rows*25.
			word(40,row,key,16,Color(MINT,1.-rows*.11))
			word(254,row,"+%d"%event.points,16,AMBER,2)
		rows+=1
	if rows<=0: return
	var event=g.bastion.chain_log.front()
	var age:float=now-event.at
	var stack:=age<1.25
	if rows>=2:
		word(40,y,"COMBO  ×%d"%rows,16,AMBER)
		h.box(147,y-1,76,3,INK)
		h.box(147,y-1,76.*clampf(1.-age/3.5,0.,1.),3,AMBER)
	h.tags.append(Rect2(34.,y-14.,224.,34.+25.*mini(rows,3)))
	if stack:
		var anchor:=Vector2(432,205)
		for point in [Vector2(432,205),Vector2(955,205),Vector2(432,308),Vector2(955,308)]:
			if not h.tags.any(func(t):return t.intersects(Rect2(point-Vector2(0,28),Vector2(222,56)))):
				anchor=point
				break
		h.tags.append(Rect2(anchor-Vector2(0,28),Vector2(222,56)))
		place(anchor)
		wash(117,0,155,44,Color("011122dd"))
		line([Vector2(11,-16),Vector2(0,-6),Vector2(0,6),Vector2(11,16)],AMBER,1.5)
		line([Vector2(36,-16),Vector2(47,-6),Vector2(47,6),Vector2(36,16)],AMBER,1.5)
		for i in mini(3,rows):
			line([Vector2(12,6*i-10),Vector2(23,6*i-4),Vector2(34,6*i-10)],AMBER,2.5)
		word(56,-10,"DESTROYED"+("  ×%d"%rows if rows>1 else ""),22,MINT)
		word(56,12,"TOTAL" if rows>1 else "SCORE",17)
		word(211,12,"+%d"%tally,17,AMBER,2)
		place()
	if rows>1 and g.bastion.open>0. and now-event.at<2.4 and not g.incoming and not g.inbound and not g.lock_warning:
		wash(800.,831.,191.,23.,Color("03152dce"))
		word(800,831,"左舷停火  ·  核心易伤 9 秒" if "PORT" in event.label else "右舷停火  ·  核心易伤 9 秒",18,AMBER,1)

func transmit(g) -> void:
	_cut.radio(g)

func extras(g) -> void:
	_cut.radio(g)
	if g.phase==6:
		_curtain.show(g,g.storm_pattern,_report_bottom)
		_receipt(g)
	formation(g)
	if g.hit_time>0. and (g.phase!=6 or not g.bastion.chain_log or g.time-g.bastion.chain_log.front().at>=1.25):
		var left:=Vector2(800,307)
		for p in [Vector2(800,307),Vector2(555,305),Vector2(1045,305)]:
			if not h.tags.any(func(t):return t.intersects(Rect2(p-Vector2(100,23),Vector2(200,46)))):
				left=p
				break
		wash(left.x,left.y,121.,27.,Color("001321a9"))
		word(left.x,left.y,g.feedback,23,AMBER if "DESTROYED" in g.feedback else PAPER,1)

func cabin(g) -> void:
	_curtain.show(g,g.storm_pattern,156.)
