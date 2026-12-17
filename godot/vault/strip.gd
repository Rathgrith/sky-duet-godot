extends RefCounted
const INK:=Color("051225e3")
const AMBER:=Color("ffd283")
const SKY:=Color("a2eaff")
const GREEN:=Color("94ffcc")
const NAMES:=["日轮    /    入口守卫","月轮    /    出口守卫"]
const HINTS:=["沿金色尾流跟飞，借风破门","闪光时留在青色影子里，反射月光"]

static func intro(h,g):
	var v=g.air.vault
	var k:int=v.side
	var color:Color=(GREEN if v.perfect else SKY if k else AMBER)
	var t:=clampf(1.-g.cut_left/g.cut_duration,.0,1.)
	var shift:=32.*pow(1.-minf(1.,t*6.),3.)
	h.box(0,0,1600,74,Color("030a15"))
	h.box(0,814,1600,86,Color("030a15"))
	h.box(0,812,1600*t,2,color)
	h.txt(68,45,"01    /    T W I N    S E A L S",17,color,true)
	h.txt(1528,45,"A    跳过" if g.host.pad else "ENTER    跳过",17,Color.WHITE,true,2)
	var x:=68.-shift
	if v.shattered:
		h.box(x,657,405,107,INK)
		h.box(x,657,4,107,color)
		h.txt(x+23,689,"GATE OUT    /    出口开放" if k else "GATE IN    /    入口开放",18,color,true)
		var result:="运输通道已开放" if k else "突破封锁"
		if v.perfect:result=("月光反射" if k else "金羽破阵")+"    +%d"%v.bonus
		h.txt(x+22,739,result,32,Color.WHITE,true)
	else:
		h.box(x,618,452,150,INK)
		h.box(x,618,4,150,color)
		h.draw_texture_rect(g.host.waves.portrait(v.IDS[k].to_lower()),Rect2(x+21,637,110,110),false)
		h.txt(x+151,657,NAMES[k],17,color,true)
		h.txt(x+150,706,v.IDS[k]+"    "+v.NAMES[k],36,Color.WHITE,true)
		h.txt(x+151,743,HINTS[k],16,color,true)
	h.radio(871)

static func hud(h,g):
	var v=g.air.vault
	if not v or g.hide_hud or g.map_open or g.cut or g.pass_cam.active or g.down or v.shattered:return
	var color:Color=SKY if v.side else AMBER
	var label:="UNKNOWN"
	var hint:="月面机影" if v.side else "金色尾迹"
	var x:=36.
	var y:=211.
	var width:=367.
	var progress:=-1.
	if not v.sent:
		hint+="    %.1f"%v.remaining
		if g.seat.active:return
	elif not v.actor:return
	else:
		var p=v.pattern
		var pin:bool=not v.route.is_empty() if v.side else g.target==v.actor
		label=v.IDS[v.side]
		hint=p.hint(g,v.actor)
		if p.inside:color=GREEN
		if v.side and p.casting:
			progress=clampf(p.time_left/p.PERIOD,0.,1.)
			if not p.inside and p.time_left<2.:color=Color("ff8176")
		elif not v.side:progress=p.charge
		if not p.inside and (not v.side or p.casting):
			var nav:="青影" if v.side else "跟飞"
			if pin:nav="结界"
			if not v.solo or v.side:
				hint+="    "+nav+" [ "+("←" if g.host.pad else "B")+" ]"
			if v.side or pin:
				preload("res://express/ribbon.gd")._pointer(h,g,p.point,"青影" if v.side else "金流",color)
	if g.seat.active:
		if not v.actor:return
		x=616.
		y=136.
	h.box(x,y,width,35.,INK)
	h.box(x,y,3.,35.,color)
	h.txt(x+12,y+24,label,16,color,true)
	h.txt(x+width-12.,y+24,hint,16,Color.WHITE,true,2)
	if progress>=.0:h.box(x,y+35,width*progress,2.,color)
