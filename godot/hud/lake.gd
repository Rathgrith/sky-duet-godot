extends RefCounted
const MINT:=Color("92ffe0")
const MUTED:=Color("cae8ee")
const GOLD:=Color("ffe29a")

static func show(ui,g,compact:=false):
	var a=g.host
	var tint:Color=(GOLD if a.pilot else Color("ff9baa")) if g.human else MINT
	var y:=44. if compact else 106.
	var spacing:=72.5 if compact else 106.5
	if not compact:
		ui.draw_colored_polygon(PackedVector2Array([Vector2(32,42),Vector2(41,33),Vector2(50,42),Vector2(43,40),Vector2(41,45),Vector2(39,40)]),tint)
		ui.txt(58,45,"FREE FLIGHT",15,tint,true)
		ui.bar(Vector2(165,39),Vector2(223,39),Color("ccfbea85"))
		ui.txt(314,45,"%02d:%02d"%[int(g.time)/60,int(g.time)%60],18,Color.WHITE,true,2)
		ui.txt(36,74,"穿铃飞行" if a.bells else a.SPACES[a.airspace],21,Color.WHITE,true)
		ui.bar(Vector2(135,61),Vector2(135,73),Color("c8f8f6ac"))
		ui.txt(142,74,a.PARTNERS[a.pilot] if g.human or g.duo.recall else a.PLANES[a.plane],16,MUTED,true)
		if g.detach>0 or g.return_t>0 or g.duo.recall:
			ui.txt(314,74,"脱离中" if g.human else "接应中" if g.duo.recall else "归位中",14,tint,true,2)
		else:
			ui.txt(276,74,"LS" if a.pad else "K",14,tint,true,2)
			ui.txt(314,74,"摄影",14,Color.WHITE,true,2)
	if not g.gates:return
	for i in 3:
		var x:=42.+i*spacing
		var on:bool=(g.gates.lit&(1<<i))!=0
		var color:=GOLD if on else MUTED
		if i:ui.bar(Vector2(x-spacing+48,y),Vector2(x-16,y),Color("ffe09ac9") if on else Color("cde9f679"))
		var dt:float=g.time-g.gates.times[i]
		if a.hud_shake and dt>=0 and dt<1.2:
			for k in 6:ui.draw_circle(Vector2(x,y),23.-k*3.,Color(1.,.69,.34,.09*(1.-dt/1.2)))
		ui.draw_polyline(PackedVector2Array([Vector2(x-8,y-6),Vector2(x,y-4.7),Vector2(x+8,y-6)]),color,2.,true)
		ui.bar(Vector2(x-6.4,y-1.8),Vector2(x+6.4,y-1.8),color,1.5)
		for s in [-1,1]:ui.bar(Vector2(x+s*3.8,y-4.5),Vector2(x+s*4.3,y+6.),color,1.9)
		ui.txt(x+14,y+5,g.gates.NAMES[i],14,color,true)

static func trace(ui,log,center,scale_:float):
	if scale_<.022 or scale_>1.5:return
	var sections:=[[Vector2(-259,185),Vector2(259,185)]]
	for s in [-1,1]:
		sections.append_array([[Vector2(0,257),Vector2(s*318,292)],[Vector2(s*202,266),Vector2(s*226,-237)],[Vector2(s*183,-237),Vector2(s*265,-237)]])
	for i in 3:
		var pos:Vector3=log.game.gates.CENTERS[i]
		var p:Vector2=center+log._project(pos)*scale_
		if p.x<70 or p.x>1530 or p.y<148 or p.y>546:continue
		var on:bool=log.events.any(func(e):return e.size()==4 and e[3].index==i and e[0]<=log.cursor+.0001)
		for pair in sections:
			var a:Vector2=p+scale_*log._project(Vector3(pair[0].x,pair[0].y,0))
			var b:Vector2=p+scale_*log._project(Vector3(pair[1].x,pair[1].y,0))
			if minf(a.y,b.y)>=148 and maxf(a.y,b.y)<=546:
				ui.bar(a,b,GOLD if on else Color("f09fa981"),maxf(1.1,scale_*18.))
