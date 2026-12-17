extends RefCounted
const SKY:=Color("829db4")
const NIGHT:=Color("07111f")
const PAPER:=Color("fff8e6")
const SUN:=Color("ffc66b")
const RED:=Color("ff654d")
const AQUA:=Color("84ffe6")
const PANEL:=Color("061325dc")
const LINE:=Color("2e4358")
const HUNT=preload("res://solstice/hunt.gd")
const PATROL=preload("res://solstice/mirage/patrol.gd")
const Locator=preload("res://ferry/chart.gd")
var locator:=Locator.new()

func gem(h,p:Vector2,r:float,c:Color,filled:bool=true):
	var pts:=PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.69,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.69])
	if filled:h.draw_colored_polygon(pts,c)
	else:
		pts.append(pts[0])
		h.draw_polyline(pts,c,2.,true)

func sun(h,p:Vector2,r:float,t:float):
	for j in range(18,0,-1):
		h.draw_circle(p,r*(1.+j*.057),Color(1.,.38,.07,.022))
	for j in 96:
		var a:=j*TAU/96.
		var extent:=1.08+.11*cos(a*3.+t)+.05*sin(a*5.)+.12*sin(a*26.+t*.7)
		var v:=Vector2.from_angle(a)
		h.bar(p+r*.98*v,p+r*extent*v,Color(SUN,.39),1.+(j%3))
	h.draw_circle(p,r,SUN)
	h.draw_circle(p+Vector2(sin(t*.3)*.024,-.017)*r,r*.945,Color("050915"))
	h.draw_arc(p,r*1.42,-.52,2.91,64,Color(SUN,.27),1.,true)

func crest(h,p:Vector2,t:float):
	h.draw_circle(p,89.,Color("091324f0"))
	for r in [83.,88.]:h.draw_arc(p,r,0.,TAU,96,SUN,1.6,true)
	sun(h,p-Vector2(0.,19.),34.,t)
	for s in [-1.,1.]:
		for j in 4:
			var w:float=64.-j*8.
			var y:float=j*10.
			h.draw_colored_polygon([p+Vector2(s*4,y+11),p+Vector2(s*w,y-14),p+Vector2(s*(w-9),y+1),p+Vector2(s*4,y+20)],SUN if j<2 else RED)
	gem(h,p+Vector2.DOWN*32.,29.,PAPER)

func map_point(at:Vector3)->Vector2:
	return Vector2(1162,397)+Vector2(at.x,at.z)*.0224

func _map(h,t:float):
	h.box(812,49,718,734,Color("0e1e30"))
	for i in 25:
		var y:=180.+i*24.
		var path:=PackedVector2Array()
		for j in 73:
			var a:=sin(j*.114+i*.14)+cos(j*.17-i*.1)
			var k:=cos(j*.4+i*.16)*sin(j*.142-.73)
			path.append(Vector2(820.+j*9.72,y+12.*a+7.5*k))
		h.draw_polyline(path,Color("ffbe7425"),1.3,true)
	for i in 11:
		h.bar(Vector2(860.+60.*i,141),Vector2(860.+60.*i,686),Color("5692aa22"))
	h.accent(851,96,"CALDERA     /     赤岩沙海",SUN)
	h.txt(1480,96,"N    ↑",16,PAPER,true,2)
	sun(h,Vector2(1162,396),65.,t)
	for i in 2:
		var mirror:=map_point(PATROL.MIRRORS[i])
		h.draw_arc(mirror,15.,0.,TAU,48,AQUA,2.,true)
		for j in 8:
			var v:=Vector2.from_angle(j*TAU/8.+t*.32)
			h.bar(mirror+v*9.,mirror+v*20.,AQUA,1.8)
		h.txt(mirror.x,mirror.y+39.,"日镜 0%d"%(i+1),15,AQUA,true,1)
	var points=HUNT.ORIGINS
	for i in 4:
		var p:=map_point(HUNT.TRACKS[i])
		var q:=map_point(points[i])
		var n:=q.direction_to(p)
		var v:=n.orthogonal()
		h.draw_dashed_line(q,p-n*19.,Color(RED,.71),1.9,7.)
		h.draw_arc(p,19.,t*.56,t*.56+5.5,54,RED,2.6,true)
		h.draw_arc(p,13.,0.,TAU,48,Color(RED,.57),1.5,true)
		h.txt(p.x,p.y+46,"GATE  0%d"%(i+1),15,PAPER,true,1)
		var a:=q.lerp(p-n*31.,fposmod(t*.094+.17*i,1.))
		h.draw_colored_polygon([a+n*12.,a-n*8.+v*7.,a-n*4.,a-n*8.-v*7.],RED)
		gem(h,q,10.,SUN)
	var start:=map_point(Vector3(0,0,9000))
	h.draw_dashed_line(start,map_point(points[0])+Vector2.DOWN*17.,AQUA,2.,6.)
	h.draw_colored_polygon([start+Vector2.UP*17.,start+Vector2(10.,9.),start+Vector2(0.,6.),start+Vector2(-10.,9.)],AQUA)
	h.txt(start.x,start.y+37,"FALCON",15,AQUA,true,1)
	h.box(814,704,714,77,Color("081828"))
	for i in 3:
		h.txt(932+226*i,752,["出击位置","碎片信号","日鸟逃逸航线"][i],17,[AQUA,SUN,RED][i],true,1)
	h.draw_rect(Rect2(812,49,718,734),LINE,false,1.)

func brief(h,a):
	h.box(0,0,1600,900,NIGHT)
	_map(h,a.clock)
	h.accent(86,82,"04    /    ECLIPSE RUN",SUN)
	h.txt(81,181,"日蚀追猎",58,PAPER,true)
	h.txt(88,236,"日鸟携四枚太阳碎片，分批逃往日轮门。",21,SKY)
	h.bar(Vector2(86,266),Vector2(758,266),LINE)
	var lines=["击落日鸟回收碎片，或由搭档在 900 米内夺取。","穿镜破阵，夺光羽断链，借棱翼尾镜抄近路。","集齐三枚，穿过任意日轮门，击落日冕。"]
	for i in 3:
		h.txt(88,314+i*62,"0%d"%(i+1),18,SUN,true)
		h.txt(142,314+i*62,lines[i],22,PAPER,true)
	h.txt(88,482,"高空门补充特武，低空门修复机体。",17,SUN,true)
	h.txt(88,513,"集齐四枚，日冕的机械架势立即崩解。",17,AQUA,true)
	var secs:int=HUNT.LIMITS[a.difficulty]
	h.option(0,86,541,672,"编队起飞","时限  %d:%02d"%[secs/60,secs%60],"A" if a.pad else "ENTER")
	h.option(1,86,604,672,"战机",a.PLANES[a.plane],"‹  ›")
	h.option(2,86,667,672,"搭档",a.PARTNERS[a.pilot],"‹  ›")
	h.option(3,86,730,672,"任务难度",a.RANKS[a.difficulty],"‹  ›")
	h.bar(Vector2(86,820),Vector2(1518,820),LINE)
	h.txt(86,867,"↑ ↓  选择     ← →  调整      A  确认      Menu  直接出击" if a.pad else "↑ ↓  选择     ← →  调整      Enter  确认      X  直接出击",18,SKY)
	h.button_(1360,837,158,"B    返回" if a.pad else "Esc    返回",a.back)

func scene(h,g)->bool:
	if g.cut not in ["sunbird","corona","final"]:return false
	for y in [0,810]:h.box(0,y,1600,90,NIGHT)
	h.accent(73,57,"MISSION  04    /    ECLIPSE RUN",SUN)
	h.txt(1528,57,"A    跳过" if g.host.pad else "ENTER    跳过",16,PAPER,true,2)
	if g.cut=="corona":
		crest(h,Vector2(238,532),g.cut_left)
		h.txt(126,687,"CORONA  01",42,PAPER,true)
		h.txt(128,731,"日冕一号     /     赤焰光轮",22,SUN,true)
	elif g.cut=="sunbird":
		h.txt(96,680,"SUNBIRD    /    03   +   04",36,PAPER,true)
		h.txt(97,729,"日鸟分头逃逸     /     追击西南低空或东北高空目标",21,SUN,true)
	else:
		h.txt(88,710,"碎片已回收" if g.victory else "追猎中止",38,PAPER,true)
		h.txt(90,760,g.epilogue,21,AQUA if g.victory else SUN,true)
	h.radio(873)
	return true

func _campaign(h,s,seat:bool):
	var x:=1242.
	var y:float=h.below_radio(Rect2(x,99. if seat else 48.,301.,78.))
	var t:=ceili(s.left)
	h.box(x,y,301,78,PANEL)
	h.box(x,y,3,78,SUN if not s.lost else RED)
	h.txt(x+16,y+28,"SUN    %d / 4"%s.taken,17,PAPER,true)
	h.txt(x+285,y+28,"%02d:%02d"%[t/60,t%60],18,RED if t<=45 else PAPER,true,2)
	for j in 4:
		var a:=Vector2(x+22.+21.*j,y+53.)
		gem(h,a,10.,RED if j>=4-s.lost else SUN if j<s.taken else SKY,j<s.taken or j>=4-s.lost)
	var urgent:bool=is_finite(s.best_run)
	var eta:String="距撤离  %d s"%ceili(s.best_run) if urgent else "回收中" if s.drops else "SP × 2" if s.free_cast else "日蚀" if s.released else "穿越日轮门" if s.prelude else "搜索中"
	if s.taken>=3 and (urgent or s.drops):
		eta="额外碎片  %d s"%ceili(s.best_run) if urgent else "额外碎片"
	if s.patrol.kind:eta=s.patrol.name_for(s.patrol.chosen) if s.patrol.chosen else "重新定位"
	h.txt(x+284,y+59,eta,17,RED if s.best_run<12. and s.taken<3 else SUN,true,2)

func play(h,g,seat:bool):
	var s=g.solstice
	if not s:return
	var flight=g.host.intel.flight
	var trial:String=flight.key if flight.active else ""
	if not trial:_campaign(h,s,seat)
	if g.map_open:return
	var hint:String=s.halo.hint
	var tone:=SUN
	if not trial and s.open_gates() and (s.route.has("heat") or not s.route and not g.target in s.runs):
		var gate:Dictionary=s.route if s.route else s.nearest_gates(g)[0]
		var q:=locator._locate(g,gate.pos)
		var dye:=AQUA if gate.id%2 else SUN
		h.draw_arc(q,17.,0.,TAU,42,NIGHT,5.,true)
		h.draw_arc(q,17.,0.,TAU,42,dye,2.5,true)
		h.draw_circle(q,3.,dye)
		var title:String=s.gate_label(gate)+"   %d m"%roundi(g.pos.distance_to(gate.pos))
		h.txt(clampf(q.x,160.,1440.),q.y+42.,title,17,dye,true,1)
	for d in s.drops:
		if trial=="MANTIS":continue
		var a:=locator._locate(g,d.pos)
		var active:bool=d==s.route
		var paint:Color=RED if d.left<12. else AQUA if active else SUN
		gem(h,a,16.,NIGHT)
		gem(h,a,15.,paint,false)
		gem(h,a,8.,paint)
		var title:="碎片   %d m   %.0f s"%[roundi(g.pos.distance_to(d.pos)),d.left]
		h.txt(clampf(a.x,136.,1464.),a.y+38,title,17,paint,true,1)
	for u in s.runs:
		var r=s.runs[u]
		var a:=locator._locate(g,u.pos)
		var d:float=g.pos.distance_to(u.pos)
		var color:Color=RED if r.eta<13. and s.taken<3 else SUN
		var close:bool=trial!="MANTIS" and g.human and d<=900.
		var caption:="夺取   %d%%"%int(100.*r.steal/.72) if close else ("保护" if r.towing and d>1850. else "牵引" if r.towing and r.burn>.01 else "日鸟")+"  0%d"%(1+r.id)
		if trial and not close and r.eta>0. and r.eta<13.:caption+="   %d s 撤离"%ceili(r.eta)
		h.txt(clampf(a.x,116.,1484.),a.y-47,caption,16,AQUA if close else color,true,1)
		if close:h.draw_arc(a,35.,-PI*.5,-PI*.5+TAU*r.steal/.72,52,AQUA,3.,true)
		if trial!="MANTIS" and not hint and r.towing and d<=1480. and g.recharge<=0. and not g.human:
			hint=("↑" if g.host.pad else "R")+"   干扰牵引    /    让日鸟减速"
	var guidance:=_guide(h,g,s,flight.active)
	if s.refraction.live:
		var key:="←" if g.host.pad else "B"
		_loc(h,g,s.refraction.core,"反射镜",AQUA)
		hint="聚光   %.1f s    /    %s  追踪青镜反击，或避开交线"%[s.refraction.left,key]
		if s.route.has("reverse"):hint="反射    %.1f s    /    加速穿过青镜"%s.refraction.left
		tone=AQUA
	elif s.patrol.relay.folds or s.patrol.relay.vane:
		hint=guidance
		tone=AQUA if s.patrol.relay.folds else SUN
	if s.patrol.shutter.hint:
		var pane=s.patrol.shutter
		hint=pane.hint
		tone=SUN if pane.state==pane.State.TRACK else AQUA if g.human else RED
		if g.human:_loc(h,g,pane.at,"镜核",AQUA)
	if s.patrol.reflex.emitter:
		var counter=s.patrol.reflex
		var command:="搭档 1240 m 内反射" if g.human else ("↑" if g.host.pad else "R")+"  2360 m 内反射"
		hint="翼镜聚光   %.1f s    /    %s"%[counter.left,command]
		if trial=="GLASS" and counter.emitter!=g.target:
			_loc(h,g,counter.emitter.pos,"聚光源",SUN)
		if counter.left<=counter.COMMIT:hint+="  ·  转向可躲避"
		tone=RED if counter.left<=counter.COMMIT else SUN
	if s.patrol.flare:
		hint="聚光   %.1f s    /    转向避开或按 %s 干扰"%[s.patrol.flare.left,"↑" if g.host.pad else "R"]
		tone=RED
	if trial=="MANTIS":
		hint="" if g.target in s.wing else ("Y" if g.host.pad else "Tab")+"    切换至螳螂"
	elif not hint and s.linger>0.:hint=s.hint
	if not hint:hint=guidance
	if not trial and not hint and s.open_gates():hint=("←" if g.host.pad else "B")+"    切换日轮门或追击目标    /    穿门迎战日冕"
	if trial!="MANTIS" and not hint and s.route.has("left"):hint="飞向金色碎片    /    战机 600 m    搭档 1300 m"
	if trial!="MANTIS" and not hint and s.runs and g.target and not g.objective(g.target):
		hint=("←" if g.host.pad else "B")+"    切到日鸟"
	if trial!="MANTIS" and not hint and not g.human and not g.boost and g.target in s.runs and not s.route and s.taken<3:
		if g.pos.distance_squared_to(g.target.pos)>3200.*3200.:
			hint=("RT" if g.host.pad else "Shift")+"    加速追上日鸟"
	if hint:
		var top:=212. if g.message_time>0. else 182.
		var w:float=h.heavy.get_string_size(hint,0,-1,18).x+40.
		top=h.below_radio(Rect2(800.-w*.5,top-25.,w,35.))+25.
		h.box(800.-w*.5,top-25.,w,35.,PANEL)
		h.center(top,hint,18,tone,true)

func _loc(h,g,at:Vector3,label_:String,dye:Color):
	var a:=locator._locate(g,at)
	h.draw_arc(a,15.,0.,TAU,32,NIGHT,5.,true)
	h.draw_arc(a,15.,0.,TAU,32,dye,2.5,true)
	h.draw_circle(a,2.,dye)
	h.txt(clampf(a.x,256.,1344.),a.y+40.,label_+"   %d m"%roundi(g.pos.distance_to(at)),16,dye,true,1)

func _guide(h,g,s,trial:bool=false)->String:
	var patrol=s.patrol
	for item in patrol.rescue:
		var distance:float=g.pos.distance_to(item.pos)
		if distance>4250.:continue
		var at:=locator._locate(g,item.pos)
		h.draw_circle(at,12.,PANEL)
		h.bar(at-Vector2.UP*7.,at+Vector2.UP*7.,AQUA,3.)
		h.bar(at-Vector2.RIGHT*7.,at+Vector2.RIGHT*7.,AQUA,3.)
		h.txt(clampf(at.x,136.,1464.),at.y+34,"修复   %d m"%roundi(distance),16,AQUA,true,1)
	var priority:="←" if g.host.pad else "B"
	var pulse:="↑" if g.host.pad else "R"
	var relay=patrol.relay
	if not trial and relay.vane:
		_loc(h,g,relay.vane.pos,"光羽",SUN)
		if s.route.has("vane"):return "飞近光羽    %.1f s    /    战机 590 m    搭档 1300 m"%relay.vane.life
		return "光羽   %.1f s    /    %s  追踪光羽，瓦解远端光链"%[relay.vane.life,priority]
	if relay.folds:
		var ring:Dictionary=relay.folds.back()
		_loc(h,g,ring.pos,"尾镜",AQUA)
		if s.route.has("slip"):return "穿过青色尾镜    %.1f s"%ring.left
		return "抄近路   %.1f s    /    %s  追踪尾镜"%[ring.left,priority]
	if not trial and relay.carrier and g.target==relay.carrier:
		return "搭档 1150 m 夺羽    /    %s  1550 m 内干扰中继"%pulse
	if not trial and patrol.kind==4 and patrol.rescue and g.pos.distance_to(patrol.rescue.back().pos)<3600.:
		return "%s  追踪余光，直奔日鸟    /    剩余棱翼将回防"%priority
	if not patrol.chosen:return ""
	var site:Dictionary=patrol.chosen
	if site.open:
		var at:=locator._locate(g,site.pos)
		h.draw_arc(at,18.,0.,TAU,42,NIGHT,5.,true)
		h.draw_arc(at,18.,0.,TAU,42,AQUA,2.5,true)
		h.draw_circle(at,2.7,AQUA)
		h.txt(clampf(at.x,148.,1452.),at.y+43.,"镜心   %d m"%roundi(g.pos.distance_to(site.pos)),17,AQUA,true,1)
		return "飞入镜心    /    战机 392 m    搭档 1150 m"
	if not g.target in patrol.actors:return priority+"    定位下一处目标"
	site=patrol.actors[g.target].site
	var dist:float=g.pos.distance_to(g.target.pos)
	if patrol.current.busy:return patrol.current.hint
	if dist>6400.:
		if trial:
			for other in patrol.sites:
				if not other.clear and g.pos.distance_to(other.pos)<5000.:return priority+"    切回附近目标"
			return ""
		return priority+"    切换追击方向" if patrol.sites.size()-patrol.cleared>=2 else ""
	if patrol.kind==1:return "清除镜旁守卫，解锁蓝色镜心"
	if patrol.kind==3 and site.pair.size()==2:
		if site.shock>0.:return "光链失效    %.1f s"%site.shock
		if dist<1580.:return "搭档靠近至 960 m 可解除光链" if g.human else pulse+"    干扰光链"
		return "亮翼是光源，接近至 2630 米追击" if site.first==g.target else "僚机受保护，优先追击亮蓝翼"
	if patrol.kind==4 and not site.jumped and site.alarm>0.:
		return "折跃    %.1f s    /    靠近至 1690 m，按 %s 封锁"%[site.alarm,pulse]
	return ""
