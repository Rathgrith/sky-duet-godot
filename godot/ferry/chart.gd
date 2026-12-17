extends RefCounted
const INK:=Color("06101e")
const PAPER:=Color("ebf7ff")
const ICE:=Color("6cf3df")
const PEARL:=Color("a3c5de")
const WARM:=Color("ffd17b")
const RED:=Color("ff657b")
const PANEL:=Color("03101fcd")
const RULE:=Color("b5e6ff3b")
const ORIGIN:=Vector2(1188,416)
const WHITE:=Color.WHITE
const Night=preload("res://ferry/director.gd")
const Voyage=preload("res://ferry/voyage.gd")

func _path(h,p:Vector2,col:Color,size:float):
	var x:=Vector2.RIGHT*size
	var y:=Vector2.DOWN*size
	h.draw_colored_polygon([p-y,p+x*.62+y*.8,p+y*.48,p-x*.62+y*.8],col)

func _tower(h,p:Vector2,f:float,col:Color,r:=14.):
	h.draw_circle(p,r+2.,Color("061c30ce"))
	h.draw_arc(p,r,0.,TAU,40,Color(col,.55),1.35,true)
	h.draw_arc(p,r,-PI*.5,TAU*maxf(.002,f)-PI*.5,44,col,3.8,true)
	h.draw_colored_polygon([p+Vector2(0,-8),p+Vector2(5,6),p+Vector2(-5,6)],col)

func _sea(h,a):
	h.box(821,50,698,722,Color("071e32"))
	for i in 14:
		h.box(838+i*51,60,1,691,Color("a0ecff0e"))
		h.box(831,69+i*52,675,1,Color("a0ecff0e"))
	for side in [-1,1]:
		for n in 5:
			var track:=PackedVector2Array()
			for i in 106:
				var y:=65.+i*6.5
				var shape:=sin(y*.016+side*1.3)*31.+cos(y*.027+side*2.1)*19.+cos(y*.081+side)*13.+11.*sin(y*.74+n*.2)
				var x:float=1169.+side*(151.+shape+27.*n)
				track.append(Vector2(x,y))
			h.draw_polyline(track,Color("459fba66") if n==0 else Color("447d975a"),2.,true)
			if n==0:
				track.append(Vector2(1169+side*330.,747.5))
				track.append(Vector2(1169+side*330.,65.))
				h.draw_colored_polygon(track,Color("285c735e"))
	for i in 7:
		h.txt(842,139+i*91,"%02d"%(i+1),12,Color("9fd7eb8a"),true)
	h.box(858,164,622,2,Color("5bfed649"))
	var route:=[Vector2(1182,661),Vector2(1163,572),Vector2(1185,489),Vector2(1156,411),Vector2(1181,323),Vector2(1164,239),Vector2(1174,164)]
	for i in 6:h.draw_dashed_line(route[i],route[i+1],Color(ICE,.82),2.3,7.)
	var u:=fposmod(a.page_time*.54,6.)
	var ship:Vector2=route[floori(u)].lerp(route[floori(u)+1],u-floorf(u))
	for p in [Vector2.ZERO,Vector2(-17,24),Vector2(16,27)]:_path(h,ship+p,ICE,10.)
	for i in 2:
		var p:Vector2=[Vector2(1097,476),Vector2(1241,300)][i]
		h.draw_arc(p,52.,0.,TAU,80,Color(WARM,.36),1.6,true)
		h.draw_arc(p,15.+fposmod(a.clock*22.,37.),0.,TAU,55,Color(WARM,.24),1.2,true)
		_tower(h,p,1.,WARM)
		h.txt(p.x+(-72 if i==0 else 72),p.y+6,["01    西灯塔","02    东灯塔"][i],18,WARM,true,2 if i==0 else 0)
	for i in 2:
		var p:Vector2=[Vector2(934,317),Vector2(1406,555)][i]
		var d:Vector2=p.direction_to(Vector2(1169,p.y+54))
		h.draw_dashed_line(p,p+d*181.,Color(RED,.66),2.,8.)
		h.draw_colored_polygon([p+d*181.,p+d*163.+d.orthogonal()*6.,p+d*163.-d.orthogonal()*6.],RED)
		h.txt(p.x,p.y-12,"SKUA",15,RED,true,1)
	for j in 3:
		var p:Vector2=[Vector2(915,638),Vector2(1421,649),Vector2(913,197)][j]
		h.draw_dashed_line(p,Vector2(1169.,468.),Color(WARM,.49),1.3,7.)
		h.draw_arc(p,14.,.0,TAU,24,WARM,2.,true)
		h.draw_circle(p,4.,WARM)
		h.txt(p.x,p.y+36.,"SOS  0%d"%(j+1),14,WARM,true,1)
	for i in 3:
		var p:=Vector2(1110.+57.*i,265.)
		h.draw_colored_polygon([p+Vector2(-27,9),p+Vector2(-14,-7),p+Vector2(-7,0),p+Vector2(15,-16),p+Vector2(26,8)],ICE)
	h.txt(1250,264,"冰墙",17,ICE,true)
	h.txt(852,101,"航线图     /     POLAR SOUND",17,PEARL,true)
	h.txt(1481,100,"N    ↑",18,PAPER,true,2)
	h.txt(1174,146,"撤离线",17,ICE,true,1)
	h.txt(1182,702,"船队出发",16,PAPER,true,1)
	h.txt(1481,739,"12.1   KM",16,PEARL,true,2)
	h.draw_rect(Rect2(821,50,698,722),RULE,false,1.)

func brief(h,a):
	h.box(0,0,1600,900,INK)
	_sea(h,a)
	h.accent(85,82,"03    /    NIGHT FERRY",ICE)
	h.txt(81,181,"极夜渡航",58,PAPER,true)
	h.txt(89,235,"护送三艘撤离船，至少两艘越线。",21,PEARL)
	h.bar(Vector2(86,266),Vector2(758,266),RULE)
	var orders:=["在西塔 1120 米内充能，截击红线标出的敌机。","前往橙灯救人。夺下鱼鹰钩索可拉近气球。","点亮东塔。反制、干扰或施法断索，击落霜鸦后俯冲破冰。","打断极光一号的光轮，穿青环领航。"]
	for i in 4:
		var y:=309+i*49
		h.txt(88,y,"0%d"%(i+1),18,ICE,true)
		h.txt(142,y,orders[i],22,PAPER,true)
	h.txt(88,510,"十字左  换目标 / 僚机代送      ↑  干扰      搭档可隔空救援" if a.pad else "B  换目标 / 僚机代送      R  干扰      搭档可隔空救援",17,WARM,true)
	var sec:int=Night.LIMITS[a.difficulty]
	h.option(0,86,541,672,"编队起飞","时限  %d:%02d"%[sec/60,sec%60],"A" if a.pad else "ENTER")
	h.option(1,86,604,672,"战机",a.PLANES[a.plane],"‹  ›")
	h.option(2,86,667,672,"搭档",a.PARTNERS[a.pilot],"‹  ›")
	h.option(3,86,730,672,"任务难度",a.RANKS[a.difficulty],"‹  ›")
	h.bar(Vector2(86,820),Vector2(1518,820),RULE)
	h.txt(86,867,"↑ ↓  选择     ← →  调整      A  确认      Menu  直接出击" if a.pad else "↑ ↓  选择     ← →  调整      Enter  确认      X  直接出击",18,PEARL)
	h.button_(1360,837,158,"B    返回" if a.pad else "Esc    返回",a.back)

func crest(h,c:Vector2):
	h.draw_circle(c,77.,Color("05101fd6"))
	for r in [71.,77.]:h.draw_arc(c,r,.0,TAU,96,WARM,1.6,true)
	for i in 16:
		var n:=Vector2.from_angle(i*TAU/16.)
		h.bar(c+n*63.,c+n*70.,WARM,1.6)
	for i in [-1,1]:
		var d:=Vector2(i,0.)
		h.draw_colored_polygon([c+d*58.-Vector2(0,28),c+d*29.+Vector2(0,32),c+Vector2(0,45),c+d*19.+Vector2(0,14)],ICE)
		h.draw_colored_polygon([c+d*33.-Vector2(0,21),c+d*12.+Vector2(0,17),c-Vector2(0,5)],PAPER)
	h.draw_colored_polygon([c+Vector2(0,-49),c+Vector2(7,-16),c+Vector2(0,3),c+Vector2(-7,-16)],WARM)

func scene(h,g)->bool:
	if g.cut not in ["polar","final"]:return false
	for y in [0,810]:h.box(0,y,1600,90,INK)
	h.accent(73,57,"MISSION  03    /    NIGHT FERRY",ICE)
	h.txt(1528,57,"A    跳过" if g.host.pad else "ENTER    跳过",16,PEARL,true,2)
	if g.cut=="polar" and g.caption=="OSPREY":
		h.box(76,608,431,129,Color("061326dd"))
		h.bar(Vector2(76,609),Vector2(507,609),WARM,2.)
		h.draw_texture_rect(g.host.waves.portrait("osprey"),Rect2(94,619,106,106),false)
		h.txt(220,649,"03    /    气球猎手",17,WARM,true)
		h.txt(219,690,"OSPREY    鱼鹰",31,PAPER,true)
		h.txt(220,718,"双钩牵引    ·    变青时夺索",16,ICE,true)
	elif g.cut=="polar" and g.ferry.operations.active():
		var pickup:bool=g.ferry.operations.mode==Voyage.RESCUE
		h.txt(99,680,"SOS   /   01  ·  02  ·  03" if pickup else "RIME    /    01 — 03",38,PAPER,true)
		h.txt(99,729,"冰原搜救    /    认准橙灯，僚机可接驳一次救援舱" if pickup else "绯燕   ·   苍鲸   ·   白隼     /     破解三种术式，或近身断索",21,WARM if pickup else ICE,true)
	elif g.cut=="polar":
		crest(h,Vector2(229,524))
		h.txt(128,677,"AURORA  01",39,PAPER,true)
		h.txt(129,717,"极光一号     /     折光分身     ·     光轮锁船",21,WARM,true)
	else:
		h.txt(76,714,"航道已开放" if g.victory else "任务中止",38,PAPER,true)
		h.txt(78,761,g.epilogue,21,ICE if g.victory else WARM,true)
	h.radio(873)
	return true

func _locate(g,p:Vector3)->Vector2:
	var d:Vector3=g.cam.to_local(p)
	var screen:Vector2=g.cam.unproject_position(p) if d.z<-.001 else Vector2(800,450)+Vector2(d.x,-d.y).normalized()*3200.
	if d.z>=-.001 and (screen-Vector2(800,450)).length()<1.:return Vector2(800,740)
	var v:=screen-Vector2(800,450)
	var k:=maxf(1.,maxf(absf(v.x)/712.,absf(v.y)/286.))
	return Vector2(800,450)+v/k

func _beacon(h,g,p:Vector3,color:Color,title:String,progress:float,focus:bool):
	var q:=_locate(g,p)
	var radius:=19. if focus else 10.
	var c:=Color(color,1. if focus else .69)
	h.draw_arc(q,radius,.0,TAU,40,INK,5.,true)
	h.draw_arc(q,radius,.0,TAU,40,c,2.,true)
	h.draw_circle(q,3.,c)
	if focus:
		for j in 4:
			var d:=Vector2.from_angle(j*PI*.5)
			h.bar(q+d*14.,q+d*25.,c,2.)
		if progress>.0:h.draw_arc(q,radius+5.,-PI*.5,TAU*progress-PI*.5,40,WHITE,3.,true)
	var caption:=title+"   %d m"%roundi(g.pos.distance_to(p)) if focus else title
	h.txt(clampf(q.x,144.,1456.),q.y+(46. if focus else 32.),caption,16,c,true,1)

func _leg(h,g,trial:bool)->String:
	var v=g.ferry.operations
	var action:="↑" if g.host.pad else "R"
	var change:="←" if g.host.pad else "B"
	if v.mode==Voyage.RESCUE:
		var o=v.hunter
		if trial and v.masked<0 and not o.solo:return ""
		if o.phase==o.Phase.INBOUND:
			_beacon(h,g,o.point,WARM,"UNKNOWN",0.,false)
		if o.phase in [o.Phase.CAST,o.Phase.CATCH]:
			var q:=_locate(g,o.hook)
			var col:=ICE if o.phase==o.Phase.CATCH else WARM
			var k:float=(1.-o.age/o.WINDOW) if o.phase==o.Phase.CATCH else o.age/o.REEL
			h.draw_arc(q,32.,-PI*.5,TAU-PI*.5,48,INK,5.,true)
			h.draw_arc(q,32.,-PI*.5,TAU*maxf(.01,k)-PI*.5,48,col,3.4,true)
			if g.pos.distance_to(o.hook)>175.:
				h.txt(q.x,q.y-43.,"HOOK    %d m"%int(g.pos.distance_to(o.hook)),15,col,true,1)
		if v.aboard>=0:
			_beacon(h,g,v.boat(g),ICE,"交接",.0,true)
			if not v.manual and v.relay_ready(g):return change+"  僚机代送一次    /    亲自送回可延长护盾"
			return ("救援舱已接入    /    靠近任一撤离船 1160 m" if not v.manual else change+"   返回船队导航")
		for i in v.sites.size():
			var site=v.sites[i]
			if site.done or trial and not o.solo and i!=v.masked:continue
			var caption:="橙灯" if trial else "SOS  0%d"%(i+1)
			if i==v.lift_id:caption="空中接应"
			if site.progress>0.:caption="接应  %d%%"%int(site.progress*100.)
			_beacon(h,g,site.pos,WARM,caption,site.progress,i==v.selected)
		if o.hint(g):return o.hint(g)
		if v.masked>=0:
			_beacon(h,g,v.shadow,Voyage.LILAC,"SOS  ?",.0,false)
			if trial:
				if v.jam_age>=3.6 and v.jam_age<6.:return "落雷  %.1f    /    离开紫圈或按 "%(6.-v.jam_age)+action+" 干扰"
				return "击落 ECHO、靠近干扰，或飞到橙灯 610 m 内"
			if v.jam_age>0. and v.jam_age<6.:
				if v.jam_age>=3.6:return "落雷  %.1f    /    避开紫圈或按 "%(6.-v.jam_age)+action+" 干扰"
				return "ECHO 追踪中    /    击落干扰机，留意紫圈"
			return "ECHO 干扰    /    击落干扰机或贴近橙灯至 610 m"
		if v.manual:return change+"   恢复救援导航"
		if v.selected==v.lift_id:return "追上橙色气囊    /    靠近吊篮自动接应"
		return ("接近橙灯至 1550 m    /    搭档接应" if g.human else change+"   换信标    /    飞入 980 m 减速接应，搭档可隔空救援")
	if v.mode==Voyage.ICE:
		for u in v.anchors:
			if not u.alive:continue
			_beacon(h,g,u.pos,RED,"冰锚",0.,u==g.target)
		var song=v.chorus
		if song.active>=0:
			if song.active!=1 and g.pos.distance_to(song.aim)>175.:
				var q:=_locate(g,song.aim)
				var tint:=WARM if song.active==2 else ICE
				for s in [-1.,1.]:
					var nose:=q+Vector2(s*30.,0.)
					for y in [-1.,1.]:h.bar(nose,nose+Vector2(8.*s,y*6.),tint,2.)
			return song.NAMES[song.active]+"    /    "+song.hint
		if g.target in v.anchors:
			return "俯冲至 1380 m 以下攻击冰锚" if g.pos.y>Voyage.DIVE else "高度合适    /    攻击粉色冰锚"
		if g.target in v.rime:
			var r=v.rime[g.target]
			if r.tied:
				if g.human:return "瞄准霜鸦    /    魔法命中即可切断光索"
				if g.pos.distance_to(g.target.pos)<=Voyage.LOCK:
					return action+"   切断光索" if g.recharge<=0. else "干扰冷却  %.1f s    /    或切换搭档使用魔法"%g.recharge
				return "霜鸦光索    /    靠近 1570 m 按 "+action+" 干扰，或用魔法命中"
			return "光索已断    /    击落霜鸦"
		return change+"   定位霜鸦或冰锚"
	return ""

func _convoy(h,f,seat:bool,trial:bool):
	var v=f.operations
	# Signal and glacier drills have no convoy objective. Only show
	# ship integrity for the interception drills, without a second clock.
	if trial and v.active():return
	var top:=50. if not seat else 98.
	var x:=1238.
	var height:=62. if trial else 81.
	top=h.below_radio(Rect2(x,top,300.,height))
	h.box(x,top,300.,height,PANEL)
	h.box(x,top,3.,height,RED if f.moored and not trial else ICE)
	var label:String="FERRY    %d / 3"%f.survivors()
	if v.mode==Voyage.RESCUE:label="SOS   %d / 3"%v.rescued
	if v.mode==Voyage.ICE:label="索 %d    冰 %d / 3"%[v.breaks,v.cracked]
	h.txt(x+13.,top+25.,label,16,PAPER,true)
	if not trial:
		var t:=ceili(f.left)
		h.txt(x+284.,top+25.,"%02d:%02d"%[t/60,t%60],18,RED if t<46 else PAPER,true,2)
	for i in 3:
		var s=f.ships[i]
		var px:=x+14.+i*91.
		h.txt(px,top+49.,"0"+str(i+1),13,PEARL,true)
		h.meter(px+22.,top+41.,56.,s.hp*.01,ICE if s.hp>46. else RED)
	if trial:
		if f.shield>0.:h.txt(x+284.,top+25.,"护盾 %d"%ceili(f.shield),15,ICE,true,2)
		return
	var frac:=clampf((f.START-f.lane)/(f.START-f.EXIT),0.,1.)
	h.bar(Vector2(x+15.,top+65.),Vector2(x+285.,top+65.),RULE,2.)
	h.bar(Vector2(x+15.,top+65.),Vector2(x+15.+270.*frac,top+65.),ICE,2.5)
	for i in 2:
		var b=f.towers[i]
		var p:=Vector2(x+15.+270.*(f.START-b.pos.z)/(f.START-f.EXIT),top+65.)
		h.draw_circle(p,4.,ICE if b.active else WARM)
	if f.shield>0.:h.txt(x+164.,top+24.,"护盾 %d"%ceili(f.shield),15,ICE,true,1)
	elif f.sprint:h.txt(x+164.,top+24.,"冲刺 ×4.6",14,ICE,true,1)
	elif f.guiding:h.txt(x+164.,top+24.,"领航 ×1.95",14,ICE,true,1)

func play(h,g,seat:bool):
	var f=g.ferry
	if not f:return
	var v=f.operations
	var trial:bool=g.host.intel.flight.active
	_convoy(h,f,seat,trial)
	var b=f.towers[f.active]
	if not trial and not b.active and not g.map_open:
		var at:Vector3=b.pos+f.RADIO
		var d:float=g.pos.distance_to(at)
		var p:=_locate(g,at)
		var color:Color=ICE if d<=f.REACH else WARM
		_tower(h,p,b.charge,color,16.)
		var title:String=("西灯塔" if f.active==0 else "东灯塔")+"  "+("%d%%"%floori(b.charge*100) if d<=f.REACH else "%d m"%roundi(d))
		if d<=f.REACH:title+="  充能"
		h.txt(p.x,p.y+39,title,17,color,true,1)
	if f.danger and not g.map_open and f.threat_time<9.:
		var p:=_locate(g,f.danger.pos)
		var s=f.ships[f.skuas[f.danger].boat]
		var q:=_locate(g,s.pos+Vector3.UP*42.)
		h.txt(q.x,q.y+19,"船 0%d   %.1f"%[s.id+1,f.threat_time],16,RED,true,1)
		h.txt(p.x,p.y-42,"袭船机",16,RED,true,1)
	var direction:=_leg(h,g,trial) if v.active() and not g.map_open else ""
	var hint:String=f.halo.hint if f.halo.live else f.prism.hint
	if not g.map_open:
		if not trial and f.fairway:
			_beacon(h,g,f.fairway.position,ICE,"快速航路",.0,true)
		if f.halo.live:
			_beacon(h,g,f.halo.mark.pos+Vector3.UP*85.,RED,"光轮",f.halo.age/f.halo.CHARGE,false)
	var ink:=WARM
	if not hint and f.bolts and f.shield<=0.:
		var j=f.bolts[0]
		var ship=f.ships[j.boat]
		var d:float=ship.pos.distance_to(g.pos)
		hint=("船 0%d    "%(j.boat+1))+("↑   干扰" if g.host.pad else "R   干扰") if d<1280. else "船 0%d  遇袭     靠近船队干扰"%(j.boat+1)
		ink=RED
	elif not hint and v.mode==Voyage.RESCUE and (v.hunter.hint(g) or v.masked>=0 and v.jam_age<6.):hint=direction
	elif not hint and v.mode==Voyage.ICE and v.chorus.active>=0:hint=direction
	elif not hint and v.mode==Voyage.ICE and g.target in v.rime and g.pos.distance_to(g.target.pos)<1750.:hint=direction
	elif not hint and trial:
		if f.screen.hunter:
			var key:="↑" if g.host.pad else "R"
			hint="护翼连接    /    贴近任一架至 1550 m 按 "+key+" 干扰，或用搭档魔法命中"
		else:hint=direction
	elif not hint and f.remaining>0.:hint=f.line
	elif not hint and direction:hint=direction
	elif not hint and f.fairway:hint="穿越海面青环    /    船队全速进港"
	elif not hint and f.moored:hint="船队停航    /    靠近灯塔充能"
	elif not hint and not f.sprint and f.gap>2. and not f.guiding and b.active:hint="回到船队上空 960 米以下可加速领航"
	if hint and not g.map_open:
		var y:=212. if g.message_time>0. else 181.
		var w:float=h.heavy.get_string_size(hint,0,-1,18).x+40.
		y=h.below_radio(Rect2(800.-w*.5,y-25.,w,35.))+25.
		h.box(800.-w*.5,y-25.,w,35.,PANEL)
		h.center(y,hint,18,ink,true)
