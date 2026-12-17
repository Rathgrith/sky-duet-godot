extends "res://hud/finale.gd"
## Ground contacts use the aircraft's classic symbology, with independent
## objective and sortie counters. The forecast never credits pending fuses.
const Chart:=preload("res://hud/valley.gd")
const ESTIMATE:=Color("b6efff")
var _scope
var _on_screen:=false
var _focus
var _silhouette:=Rect2()
var _chart:=Rect2()
const SPANS:=[9.4,8.5,10.6,7.4]

func _init(canvas):
	super(canvas)
	_scope=Chart.new(canvas)

func _role(u) -> String:
	match u.kind:
		"CORE": return "核心"
		"RELAY": return "独立中继"
		"HANGAR": return "增援车库"
		"CRUISER": return "巡洋舰" if "CRUISER" in u.name_ else "护卫舰" if "FRIGATE" in u.name_ else "巡逻艇"
	if u.air: return "敌机"
	if u.depot: return {"AA":"防空车","CIWS":"近防车","ARTILLERY":"重炮车","TANK":"坦克"}.get(u.kind,"车辆")
	return "单体" if u.owner_ else "炮台"

func _forecast(g,u) -> Dictionary:
	var points:int=g.points(u)
	var count:=0
	var capacity:=0
	var detail:=""
	if u.kind in ["CORE","RELAY"]:
		var list:Array=g.ridge.children_of(g,u)
		capacity=4 if u.kind=="CORE" else 3
		count=list.size()
		for post in list: points+=post.value
		detail="可连爆 %d 座"%count if count else "无可连爆设施"
	elif u.owner_: detail="隶属  "+Chart.name_of(u.owner_,true)
	elif u.depot or u.kind=="HANGAR":
		var depot=u.depot if u.depot else u
		if not Chart.live(depot): detail="增援已切断"
		elif depot.spawns<=0: detail="后备耗尽"
		elif u.depot: detail="重复增援 · 0 分" if not points else "来自  "+Chart.name_of(depot,true)
		elif g.host.assault==0: detail="断援 · 含库存 %d"%g.ridge.pool.reserve(depot)
		else: detail="摧毁断援 · 持续补充" if depot.spawns>=999 else "摧毁断援 · 余 %d 辆"%depot.spawns
	elif not u.air: detail="独立目标"
	return {"value":points,"count":count,"capacity":capacity,"detail":detail}

func _brief_ridge(g) -> bool:
	return h.host.simple_ui and not g.map_open

func _report(g) -> void:
	var ridge=g.ridge
	var u=_focus
	var stage:int=ridge.points
	var pulse:Dictionary=ridge.pulse
	var done:bool=ridge.complete or stage>=g.quota
	var estimate:=_forecast(g,u) if u and not done and not pulse else {}
	var col:=MINT if done else AMBER
	place(Vector2(37,34),0.,SCALE)
	if _brief_ridge(g):
		wash(112.,9.,201.,43.,Color("00132191"))
		word(0,0,"目标达成" if done else "山脊得分",16,MINT)
		word(238,0,"%d / %d"%[stage,g.quota],22,col,2,158.)
		h.box(0,16,238,4,INK)
		h.box(1,17,236.*clampf(float(stage)/g.quota,0.,1.),2,col)
		if estimate and u.kind=="HANGAR" and g.host.assault==0:
			word(0,34,"切断增援",14,ESTIMATE)
			word(238,34,"预计 +%d"%estimate.value,15,ESTIMATE,2)
		elif estimate and estimate.count:
			word(0,34,"可连爆 ×%d"%estimate.count,14,ESTIMATE)
			word(238,34,"预计 +%d"%estimate.value,15,ESTIMATE,2)
		place()
		return
	wash(129.,17.,244.,62.,Color("00132176"))
	word(2,1,"TIME",14,MINT)
	word(114,1,"%02d:%02d"%[int(g.time)/60,int(g.time)%60],16,DIM,2)
	h.box(124,-6,1,14,Color("b5ffdb86"))
	word(135,1,"TOTAL",14,MINT)
	word(291,1,"%07d"%(g.score+g.bonus),16,DIM,2)
	word(3,27,"TGT",15,MINT)
	word(47,27,"目标达成" if done else "山脊得分",17)
	word(290,27,"%d / %d"%[stage,g.quota],24,col,2,162.)
	h.box(2,39,289,6,INK)
	h.box(3,40,287,4,Color("80b7c856"))
	var paid:=287.*clampf(float(stage)/g.quota,0.,1.)
	h.box(3,40,paid,4,col)
	wash(132.,67.,228.,32.,Color("0018269c"))
	if estimate:
		var ceiling:bool=stage+estimate.value>=g.quota
		var span:=287.*clampf(float(stage+estimate.value)/g.quota,0.,1.)
		h.box(3+paid,40,span-paid,4,Color(ESTIMATE,.55))
		h.box(1.35+span,39,1.65,6,ESTIMATE)
		var tint:=Chart.tint(u)
		var title:=_role(u)
		var width:=title.length()*13.+9.
		var above:bool=not g.human and not u.air and g.pos.distance_to(g.aim(u))>g.lock_range
		var compact:bool=_on_screen and estimate.detail.length()<=11
		var y:=58. if compact else 77.
		h.box(4,49.5,width,17,tint)
		word(4+width*.5,58,title,13,INK,1,0.,false)
		if not compact: word(width+11,58,Chart.name_of(u),16,PAPER,0,157.-width if above else 269.-width)
		if above: word(290,77 if compact else 58,("MSL ≤ " if u in g.ready_sp else "接近至 ")+"%d m"%roundi(g.lock_range),13,AMBER,2)
		var reward:="+%d PT"%estimate.value
		var right:=282.-_digits.get_string_size(reward,0,-1,16).x
		word(290,y,reward,16,ESTIMATE,2)
		word(right,y,"预计达标" if ceiling else "预计",13,MINT if ceiling else ESTIMATE,2)
		var start:=width+11. if compact else 4.
		var room:=right-start-(60. if ceiling else 34.)
		word(start,y,estimate.detail,13,PAPER,0,room)
		var n:=_digits.get_string_size(estimate.detail,0,-1,13).x+8.
		if estimate.count and n+10.*estimate.capacity<room:
			for i in estimate.capacity:
				h.box(start+n+i*10.-1,y-4,9,8,INK)
				h.box(start+n+i*10.,y-3,7,6,tint if i<estimate.count else DIM)
	elif done:
		word(4,61,"压制据点  ×%d"%ridge.bases,14,MINT)
		word(290,61,"连锁 ×%d"%ridge.chains,14,PAPER,2)
	elif pulse:
		word(4,61,"绯色波纹",14,Color("ff9689"))
		word(290,61,"%d — %d m"%[roundi(pulse.y-112.),roundi(pulse.y+112.)],14,PAPER,2)
	place()

func _wave(g) -> void:
	var p:Dictionary=g.ridge.pulse
	if not p or not Chart.live(p.site): return
	var dy:float=g.pos.y-p.y
	var near:bool=g.planar_length(g.pos-p.site.pos)<1660.
	var risk:=near and absf(dy)<112.
	if _brief_ridge(g) and not near: return
	var down:bool=risk and p.y>1700. and dy+clampf(g.velocity.y*.22,-26.,26.)<0. and g.pos.y-g.sky.height_at(g.pos.x,g.pos.z)>maxf(37.,-g.velocity.y*2.)
	var danger:=Color("ff9689")
	var col:=danger if risk else MINT
	if near and not g.human:
		place(Vector2(1452,436.5),0.,SCALE)
		var a:=maxf(-91.,(dy-112.)*.34)
		var b:=minf(91.,(dy+112.)*.34)
		if b>a:
			h.box(-10,a,10,b-a,Color("350d20e6"))
			h.box(-2,a,2,b-a,Color("ff6759"))
			for y in range(ceili(a),floori(b)-3,7): h.bar(Vector2(-9,y),Vector2(-4,y+5),danger,1.75)
			for y in [a,b]: h.bar(Vector2(-12,y),Vector2(1,y),danger,1.85)
	place(Vector2(800,98),0.,SCALE)
	if _brief_ridge(g) and not risk:
		wash(0.,0.,114.,22.,Color("031630be"))
		word(0,0,"已避开    "+clock(p.time),16,MINT,1)
		place()
		h.tags.append(Rect2(711.,80.,178.,36.))
		return
	h.box(-145,-15,290,30,Color("280f1ede") if risk else Color("031630bc"))
	for s in [-1.,1.]: line([Vector2(s*137,-15),Vector2(s*145,-15),Vector2(s*145,15),Vector2(s*137,15)],col,1.75,true)
	word(-136,0,Chart.name_of(p.site,true),14)
	word(135,0,clock(p.time),16,col,2)
	if risk:
		var s:=1 if down else -1
		for k in [-4,2]: line([Vector2(-54,k*s),Vector2(-48,(k+4)*s),Vector2(-42,k*s)],col,2.,true)
		word(-36,0,"下降" if down else "拉起",16,col)
		word(73,0,"%d m"%ceili(112.+(dy if down else -dy)),17,PAPER,2)
	else:
		line([Vector2(-28,0),Vector2(-24,4),Vector2(-16,-5)],col,2.,true)
		word(15,0,"已避开",16,col,1)
	h.box(-145,14,290.*clampf(p.time/p.duration,0.,1.),2,col)
	place()
	h.tags.append(Rect2(645.,79.,310.,40.))

func _card(g,u,p:Vector2,r:float,d:float,progress:float) -> void:
	var tint:=Chart.tint(u)
	var in_range:bool=d<=g.lock_range
	var ready:bool=g.duo.ready and not g.human
	var status:="遮挡" if not g.terrain_seen else "射程外" if not in_range and g.human else "SP 可用" if not in_range and u in g.ready_sp else "MSL 超距" if not in_range else "LOCK" if progress>=1. else "ACQ" if progress>0. else "LINK" if ready else "TGT"
	var color:=AMBER if not in_range or progress>=1. or not g.terrain_seen else MINT
	if _brief_ridge(g):
		var extent:=Vector2(158.,64. if ready else 45.)
		# _wave is drawn after the selected contact. Keep its climb/descent cue clear.
		var avoid_wave:bool=g.ridge.pulse and g.planar_length(g.pos-g.ridge.pulse.site.pos)<1660.
		var wave_tag:int=h.tags.size()
		if avoid_wave: h.tags.append(Rect2(645.,79.,310.,40.))
		var center:=_panel(p,extent,r,extent.y*.5+13.,true)
		if avoid_wave: h.tags.remove_at(wave_tag)
		place(center-extent*.5)
		wash(79.,extent.y*.5,136.,extent.y*.8,Color("011527d6"))
		word(79,10,Chart.name_of(u),17,PAPER,1,149.)
		h.box(6,21,146,4,INK)
		h.box(7,22,144.*clampf(u.hp/maxf(1.,u.health),0.,1.),2,MINT)
		word(6,36,status,15,color,0,71.)
		word(152,36,"%d m"%roundi(d),16,ICE,2)
		if ready: word(79,55,("[X]" if h.host.pad else "[V]")+"  破界接力",14,AMBER,1)
		place()
		return
	var w:=202.
	var height:=77. if ready else 57.
	var side:=1. if p.x<950. else -1.
	var rect:Rect2
	var lead:float=lerpf(-85.,-21.,smoothstep(0.,26.,r-24.)) if u.kind=="CORE" else -85.
	for dy in [lead,-12.,92.]:
		for s in [side,-side]:
			var x:float=p.x+(r+58.)*s-(w if s<0. else 0.)
			var y:=clampf(p.y+dy-r*.62-36.,75.,780.-height)
			rect=Rect2(clampf(x,34.,1566.-w),y,w,height)
			if not h.tags.any(func(t):return t.intersects(rect)): break
		if not h.tags.any(func(t):return t.intersects(rect)): break
	var x:=rect.position.x
	var y:=rect.position.y
	var left:=x>p.x
	var edge:=Vector2(x if left else x+w,y+16.)
	var mid:=edge+Vector2(-16. if left else 16.,0)
	line([p+(mid-p).normalized()*(r+3.),mid,edge],MINT,1.35,true)
	place(rect.position)
	path([Vector2(0,0),Vector2(w-8,0),Vector2(w,8),Vector2(w,height-7),Vector2(w-8,height),Vector2(0,height)],Color("021526d8"))
	h.box(0 if left else w-2,0,2,30,MINT)
	var role:=_role(u)
	if u.kind=="CORE":
		line([Vector2(10,22),Vector2(10,13),Vector2(19,6),Vector2(28,13),Vector2(28,22),Vector2(10,22)],AMBER,1.8)
		h.draw_circle(Vector2(19,16),2.,AMBER)
	else: h.draw_circle(Vector2(19,15),6.,tint)
	word(36,14,Chart.name_of(u),18,PAPER,0,115.)
	word(w-10,14,role,14,tint,2,49.)
	h.box(10,27,w-21,4,INK)
	h.box(10,27,(w-21)*clampf(u.hp/maxf(1.,u.health),0.,1.),3,MINT)
	h.box(10,34,69,18,color)
	word(44,43,status,14,INK,1,62.,false)
	word(w-11,43,"%d m"%roundi(d),17,color,2)
	if ready: word(11,64,("[X]" if h.host.pad else "[V]")+"    破界接力",14,AMBER)
	place()
	h.tags.append(rect)

func _selected(g,u) -> void:
	var v:Vector3=g.aim(u)
	var p:Vector2=g.cam.unproject_position(v)
	var depth:float=-g.cam.to_local(v).z
	var d:float=g.pos.distance_to(v)
	var spot:=clampf(450./tan(deg_to_rad(g.cam.fov*.5))*u.radius/maxf(.25,depth)*1.22,25.,92.)
	_on_screen=not h.edge_guide.active
	if not _on_screen:return
	var progress:=0. if g.human or g.duo.recall else clampf(g.lock,0.,1.)
	var r:=spot
	if progress<1.: _lock_slot=-1
	if progress>=1. and _lock_slot!=u.slot:
		_lock_slot=u.slot
		_lock_time=g.time
	var snap:=1.-smoothstep(0.,.34,g.time-_lock_time) if progress>=1. and h.host.hud_shake else 0.
	var col:=ICE if g.human else MINT
	_frame(p,r,col,false,progress,snap,u in g.ready_sp)
	h.tags.append(Rect2(p-Vector2.ONE*(r+7.),Vector2.ONE*(r*2.+14.)))
	if u.kind=="CORE" or not g.terrain_seen or d>g.lock_range and not u.air:
		_card(g,u,p,r,d,progress)
		return
	var title:=_panel(p,Vector2(194,38),r,35.,true)
	var status:="车库" if u.kind=="HANGAR" else "中继" if u.kind=="RELAY" else ""
	var tag:=("AIR  " if u.air else "SEA  " if u.sail else "GND  ")+Chart.name_of(u)
	wash(title.x,title.y,126,23,Color("04142999"))
	word(title.x-(20. if status else 0.),title.y,tag,18,col,1,150. if status else 190.)
	if status: word(title.x+75,title.y,status,14,Chart.tint(u),1)
	h.box(title.x-40,title.y+11,80,4,INK)
	h.box(title.x-39,title.y+12,78.*clampf(u.hp/u.health,0.,1.),2.5,col)
	var at:=_panel(p,Vector2(126,24),r,20.,false)
	if progress>0.:
		h.box(at.x-57,at.y-10,49,20,AMBER if progress>=1. else col)
		word(at.x-32,at.y,"LOCK" if progress>=1. else "ACQ",15,INK,1,0.,false)
		if progress<1.: h.box(at.x-57,at.y+12,progress*112.,2,MINT)
	word(at.x+(28. if progress>0. else 0.),at.y,"%d m"%roundi(d),18,AMBER if progress>=1. else col,1)

func _contacts(g) -> void:
	if g.ridge.complete: return
	var brief:=_brief_ridge(g)
	var candidates:=[]
	var groups:={}
	var scan:float=g.duo.RANGE[h.host.pilot]*1.13 if g.human else g.LOCK_DISTANCE[h.host.plane]
	var fp:=450./tan(deg_to_rad(g.cam.fov*.5))
	for u in g.enemies:
		if not Chart.live(u) or u==_focus: continue
		var d:float=g.pos.distance_to(g.aim(u))
		var sp:bool=u in g.ready_sp
		if d>scan:continue
		var pos:Vector3=g.aim(u)
		var depth:float=-g.cam.to_local(pos).z
		if depth<=.3:continue
		var danger:bool=brief and ((u.stream and not u.stream.get("ally")) or (u.kind=="SAM" and d<1700.))
		if not sp and not danger:
			var maximum:=3000. if u.sail else 4200. if u.kind in ["HANGAR","RELAY"] else 1850. if u.depot else 3570. if Chart.same(u,_focus) else 2150.
			if not u.air and u.kind!="CORE" and depth>maximum:continue
		var p:Vector2=g.cam.unproject_position(pos)
		if not Rect2(28,90,1544,702).has_point(p): continue
		var source=u.depot if u.depot else u
		if sp and groups.has(source.slot) and groups[source.slot].p.distance_to(p)<43.:
			groups[source.slot].n+=1
			continue
		var rank:=0 if sp else 1 if u.kind=="CORE" else 2 if u.air else 3 if Chart.same(u,_focus) else 4 if u.sail else 5 if u.kind in ["RELAY","HANGAR"] else 6
		if danger: rank=mini(rank,1)
		var item:={"rank":rank*18000.+d,"d":depth,"u":u,"sp":sp,"p":p,"n":1}
		if sp: groups[source.slot]=item
		candidates.append(item)
	candidates.sort_custom(func(a,b):return a.rank<b.rank)
	var budget:=6 if brief else 12
	var posts:=3 if brief else 5
	var jets:=4
	var ships:=2
	var garages:=2
	var vehicles:=3
	var names:=0 if brief else 2
	for item in candidates:
		if budget<=0: break
		var u=item.u
		var p:Vector2=item.p
		if h.tags.any(func(t):return t.grow(23. if brief else 16.).has_point(p)): continue
		if not g.visible_contact(g.cam.position,u): continue
		if not item.sp:
			if u.sail:
				if ships<=0 or posts<=0:continue
				ships-=1
				posts-=1
			elif u.air:
				if jets<=0:continue
				jets-=1
			elif u.kind=="HANGAR":
				if garages<=0:continue
				garages-=1
			elif u.depot:
				if vehicles<=0:continue
				vehicles-=1
			elif u.kind!="CORE":
				if posts<=0:continue
				posts-=1
		var col:=Chart.tint(u)
		if u.owner_: col=ICE if u.kind=="AA" else LILAC if u.kind=="SAM" else AMBER
		if u.kind=="CORE": col=MINT
		var size:=clampf(fp*u.radius/item.d,6.,28. if u.kind=="CORE" else 14.)+(3. if u.kind=="CORE" else 1.)
		if brief and not item.sp and u.kind!="CORE": size=minf(size,8.)
		place(p,0.,size/9.)
		if u.air: _frame(p,13.,MINT,false,0.,0.,item.sp)
		elif u.sail:
			line([Vector2(-10,1),Vector2(10,1),Vector2(5,6),Vector2(-6,6),Vector2(-10,1)],col,1.6,true)
			line([Vector2(-6,0),Vector2(-6,-4),Vector2(3,-4),Vector2(6,0)],col,1.5,true)
			h.bar(Vector2(-1,-4),Vector2(-1,-9),col,1.8)
		elif u.kind in ["CORE","HANGAR","RELAY"] or u.owner_:
			line([Vector2(-8,6),Vector2(-8,-4),Vector2(-4,-8),Vector2(4,-8),Vector2(8,-4),Vector2(8,6),Vector2(-8,6)],col,1.7,true)
			line([Vector2(-11,10),Vector2(11,10)],col,1.8,true)
		else:
			h.draw_arc(Vector2(0,-1),6.,0.,TAU,22,INK,3.4,true)
			h.draw_arc(Vector2(0,-1),6.,0.,TAU,22,col,1.4,true)
			line([Vector2(-10,4),Vector2(-6,8),Vector2(6,8),Vector2(10,4)],col,1.4,true)
		place()
		if item.sp:
			for s in [-1.,1.]: line([p+Vector2(13*s,4),p+Vector2(13*s,13),p+Vector2(4*s,13)],AMBER,1.5,true)
		if item.n>1: word(p.x,p.y+18,"×%d"%item.n,13,AMBER,1)
		if names>0 and (item.d<(3100. if u.kind=="CORE" else 2400. if u.air else 1480.) or u.kind in ["RELAY","HANGAR"] or Chart.same(u,_focus)):
			if _label(p-Vector2(0,size+17),Chart.name_of(u,true),col): names-=1
		h.tags.append(Rect2(p-Vector2.ONE*14.,Vector2.ONE*28.))
		budget-=1

func _tally(g) -> void:
	var events:Array=g.ridge.chain_log
	var fresh:bool=events and g.time-events.front().at<1.25
	if not fresh and g.hit_time<=0.: return
	var name_:=Chart.name_of(_focus) if _focus else ""
	var count:=0
	var points:=0
	var toast:String=g.feedback.strip_edges()
	if fresh:
		var first=events.front().unit
		var root=first.owner_ if first.owner_ and events.front().get("chain",false) else first
		for event in events:
			if g.time-event.at>2.55: break
			if event.unit!=root and event.unit.owner_!=root: continue
			points+=event.points
			count+=1
			if event.unit==root: break
		name_=Chart.name_of(root,count>1)
		toast="DESTROYED"+("  ×%d"%count if count>1 else "")
	if g.calls.combo>1 or count>1:
		word(40,138,"COMBO  ×%d"%maxi(g.calls.combo,count),16,AMBER)
		h.box(147,136,76.*clampf(g.calls.expire/8. if g.calls.combo>1 else 1.-(g.time-events.front().at)/1.25,0.,1.),3,AMBER)
	var at:=Vector2(800,194)
	for option in [at,Vector2(540,205),Vector2(1058,205),Vector2(800,270)]:
		at=option
		if not h.tags.any(func(t):return t.intersects(Rect2(at-Vector2(125,32),Vector2(250,64)))): break
	h.tags.append(Rect2(at-Vector2(125,32),Vector2(250,64)))
	place(at)
	wash(0,0,154,35,Color("001321d4"))
	if fresh:
		for side in [-1.,1.]:
			line([Vector2(-86+side*10,-16),Vector2(-86+side*23,-6),Vector2(-86+side*23,6),Vector2(-86+side*10,16)],AMBER,1.6,true)
		line([Vector2(-98,0),Vector2(-86,-12),Vector2(-74,0),Vector2(-86,12),Vector2(-98,0)],AMBER,2.,true)
		line([Vector2(-91,-2),Vector2(-86,3),Vector2(-81,-2)],AMBER,2.,true)
		word(-52,-11,toast,23,MINT)
		word(-52,12,name_,17,PAPER,0,107.)
		word(108,12,"+%d"%points,17,AMBER,2)
		h.box(-52,26,160.*clampf(1.-(g.time-events.front().at)/1.25,0.,1.),1.5,MINT)
	else:
		word(0,-10,toast,23,ICE if toast=="HIT" else AMBER,1,212.)
		word(0,12,name_,15,PAPER,1)
	place()

func show(g) -> void:
	h.tags.clear()
	h.transmission.reserve()
	h.edge_guide.reserve()
	h.tags.append(Rect2(26,13,336,130))
	h.tags.append(Rect2(548,0,498,60))
	_chart=Rect2(18,510,493,379) if g.map_open else Rect2(27,600,248,287)
	h.tags.append(_chart)
	h.tags.append(Rect2(1294,640,280,240))
	_focus=g.target if Chart.live(g.target) else null
	_on_screen=false
	_silhouette=Rect2()
	if not g.human and not g.duo.recall and not h.host.cockpit:
		var depth:float=-g.cam.to_local(g.hero.position).z
		if depth>10.:
			var pivot:Vector2=g.cam.unproject_position(g.hero.position)
			var k:=450./tan(deg_to_rad(g.cam.fov*.5))/depth
			var span:float=k*SPANS[h.host.plane]
			_silhouette=Rect2(pivot-Vector2(span,3.*k),Vector2(span*2.,8.6*k))
	if _focus: _selected(g,_focus)
	else: _lock_slot=-1
	if not h.host.intel.flight.active:_report(g)
	if g.human or g.duo.recall:compass(g)
	flight(g)
	if not h.host.intel.flight.active:
		_wave(g)
		_tally(g)
	_cut.radio(g,true)
	if _silhouette.has_area():h.tags.append(_silhouette)
	_contacts(g)
	formation(g)
	_scope.show(g)

func kill(g) -> void:
	h.box(0,0,1600,78,Color("030a14"))
	h.box(0,838,1600,62,Color("030a14"))
	var orange:=Color("ffb988")
	h.box(0,838,1600.*clampf(1.-g.cut_left/maxf(.01,g.cut_duration),0.,1.),2,orange)
	wash(211,763,522,133,Color("000b19cf"))
	place(Vector2(118,748))
	h.draw_circle(Vector2.ZERO,46.,Color("231728"))
	h.draw_arc(Vector2.ZERO,47.,0.,TAU,64,orange,2.5,true)
	h.draw_arc(Vector2.ZERO,41.,0.,TAU,64,Color("ff8c67"),3.,true)
	for side in [-1.,1.]:
		path([Vector2(26*side,-21),Vector2(58*side,24),Vector2(22*side,24),Vector2(0,39),Vector2(0,-20)],Color("291628"),orange,2.1)
		line([Vector2(23*side,-15),Vector2(19*side,20)],orange,5.,true)
	line([Vector2(-38,-24),Vector2(-18,-20),Vector2(18,-20),Vector2(38,-24)],PAPER,4.,true)
	line([Vector2(-32,-5),Vector2(32,-5)],orange,4.,true)
	path([Vector2(0,-10),Vector2(9,8),Vector2(0,25),Vector2(-9,8)],AMBER,INK,1.7)
	place()
	word(207,705,"S U M M I T   C L E A R     /     金 核 破 坏",17,orange)
	word(207,743,"SUMMIT CORE",40,PAPER,0,246.)
	word(467,746,"+%d"%g.ridge.kill_score,33,AMBER)
	word(207,788,"山顶金核",21)
	_cut._key(1429,857,63,"A" if h.host.pad else "Enter",PAPER)
	word(1510,867,"跳过",17)
	_cut._pause()
func notice(g) -> void:
	var y:=831. if g.ridge.pulse or "+320" in g.message or "消散" in g.message else 101.
	if y>800. and (g.inbound or g.incoming): y=867.
	wash(800,y,203.,23.,Color("03162adc"))
	word(800,y,g.message,18,MINT if g.ridge.complete else AMBER,1,366.)
