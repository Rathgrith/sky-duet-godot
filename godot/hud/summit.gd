extends "res://hud/ink.gd"
## Radio and handoff between the aerial fortress and the Crown flight.
const CrewCamera=preload("res://hud/crew_camera.gd")
const PORTRAIT:=[preload("res://hud/pilot0.res"),preload("res://hud/pilot1.res")]
const VIOLET:=Color("e7c5ff")
var command

func portrait(g,id:int)->Texture2D:
	return CrewCamera.portrait(g,id,PORTRAIT[id])

func _stamp(index:int,p:Vector2,r:float) -> void:
	var tile:PackedVector2Array=[]
	var uv:PackedVector2Array=[]
	for i in 48:
		var v:=Vector2.from_angle(TAU*i/48.)
		tile.append(p+r*v)
		uv.append((Vector2.ONE+v)*.5)
	h.draw_circle(p,r,Color("574757") if index else Color("592844"))
	h.draw_polygon(tile,PackedColorArray([Color.WHITE]),uv,PORTRAIT[index])
	h.draw_arc(p,r,0.,TAU,48,Color("dff8ff99"),1.1,true)
	h.draw_arc(p,r+3.,0.,TAU,48,Color("d2ecff42"),1.5,true)
	h.draw_arc(p,r+3.,-PI*.5,PI*.48,28,AMBER if index else Color("ff4648"),2.5,true)

func radio(g,regroup:=false) -> void:
	h.transmission.show(g,self,regroup)

func _pause() -> void:
	h.box(1544,20,35,34,Color("071c31ad"))
	h.draw_rect(Rect2(1544,20,35,34),Color("acd7f880"),false,1.)
	for i in 2: h.box(1555+9*i,30,4,15,PAPER)

func _key(x:float,y:float,width:float,key:String,col:Color) -> void:
	h.box(x,y,width,21,Color("06111b98"))
	h.draw_rect(Rect2(x,y,width,21),Color(col,.78),false,1.)
	word(x+width*.5,y+10.,key,15,col,1)

func _kill(g,fortress:bool) -> void:
	var unit:String="FORTRESS CORE" if fortress else g.caption.get_slice("    /",0)
	var escort:=unit in ["SHRIKE","MAGPIE"]
	var gate_guard:=unit in ["IBIS","OWL","SUZAKU"]
	var tint:=VIOLET if fortress or g.mission==1 else AMBER
	if unit=="SUZAKU":tint=Color("ffb35c")
	if escort:tint=Color("ff8072") if unit=="SHRIKE" else Color("87ffdb")
	var elapsed:float=clampf(1.-g.cut_left/maxf(.01,g.cut_duration),0.,1.)
	h.box(0,0,1600,78,Color("030a14"))
	h.box(0,838,1600,62,Color("030a14"))
	h.box(0,838,elapsed*1600.,2,tint)
	wash(211,763,522,133,Color("000b19cf"))
	if gate_guard:
		h.draw_texture_rect(g.host.waves.portrait(unit.to_lower()),Rect2(61,691,114,114),false)
	elif fortress:
		command.badge(Vector2(118,748),2.2,false)
		for i in 4:
			var w:=10.+4*i
			var y:=719.+8.*i
			path([Vector2(118,y-6.),Vector2(118+w,y+4),Vector2(118,y+1),Vector2(118-w,y+4)],Color("e4dfff"),INK,1.6)
	elif g.mission==1:h.draw_texture_rect(g.host.waves.portrait(unit.to_lower() if escort else "raiju"),Rect2(61,691,114,114),false)
	else: command.badge(Vector2(118,748),2.6,true)
	word(207,705,"F O R T R E S S    D O W N      /     要 塞 击 沉" if fortress else "A C E    D O W N      /     王牌击坠",17,tint)
	h.bar(Vector2(503,705),Vector2(583,705),Color(tint,.57),1.1)
	word(207,743,unit,40,PAPER,0,288.)
	word(510,746,"+%d"%(g.bastion.kill_score if fortress else g.ace_fall.points),33,AMBER)
	var callsign:="要塞核心" if fortress else "雷兽一号" if g.mission==1 else "黑冠中队" if g.phase==7 else "近卫编队"
	if gate_guard:callsign={"IBIS":"朱鹮","OWL":"夜枭","SUZAKU":"朱雀"}[unit]
	if escort:callsign="伯劳" if unit=="SHRIKE" else "盗鹊"
	word(207,788,callsign,21)
	_key(1429,857,63,"A" if h.host.pad else "Enter",PAPER)
	word(1510,867,"跳过",17)
	_pause()

func _regroup(g) -> void:
	h.tags.clear()
	var elapsed:float=g.bastion.elapsed
	if elapsed<1.45:
		for side in [-1.,1.]:
			line([Vector2(800+68*side,100),Vector2(800+135*side,99)],MINT,1.8,true)
			line([Vector2(800+71*side,105),Vector2(800+111*side,103)],MINT,1.5,true)
		word(800,101,"SECTOR  CLEAR",18,MINT,1)
		word(800,129,"要塞击沉",26,PAPER,1)
	else:
		place(Vector2(32,32))
		path([Vector2(0,0),Vector2(350,0),Vector2(334,107),Vector2(0,107)],Color("041426bd"))
		h.box(0,0,3,107,AMBER)
		path([Vector2(21,25),Vector2(32,31),Vector2(38,18),Vector2(44,31),Vector2(55,25),Vector2(49,42),Vector2(27,42)],AMBER)
		h.box(28,44,20,2,AMBER)
		path([Vector2(38,28),Vector2(41,33),Vector2(38,38),Vector2(35,33)],RED)
		word(70,18,"空中整备    /    REGROUP",14,AMBER)
		word(70,45,"目视确认不明机" if g.foreshadow.sector==0 else "脱离要塞上空",20)
		word(325,44,clock(g.delay),17,PAPER,2)
		h.box(16,65,305,2,Color("7f8b9c65"))
		h.box(16,65,305.*elapsed/maxf(.01,elapsed+g.delay),2,AMBER)
		_key(16,76,22,"Y" if h.host.pad else "T",AMBER)
		word(45,86,"松开返回" if g.lock_cam else "长按追踪编队",15)
		_key(190,76,53,"A" if h.host.pad else "Enter",PAPER)
		word(251,86,"跳过整备",15)
		place()
	radio(g,true)
	if g.foreshadow.sector==0:g.foreshadow.draw(h,g)
	place(Vector2(1270,765))
	wash(147,27,249,139,Color("031722a0"))
	_stamp(h.host.pilot,Vector2(24,14),23.5)
	var partner:="MARISA" if h.host.pilot else "REIMU"
	word(61,0,partner if g.human else "DUET 07",20,MINT)
	if not g.human:
		h.box(147,-9,1,17,Color("aee1ef88"))
		word(156,0,h.host.PLANES[h.host.plane].to_upper(),16)
	word(61,26,("护身  "+clock(g.invulnerable) if g.invulnerable>0. else "一击归机") if g.human else partner+"   魔法吊舱",14,ICE)
	_key(226,-1,22,"X" if h.host.pad else "V",PAPER)
	word(265,9,"归机" if g.human else "脱离",16)
	h.box(310,-16,2.5,24,RED)
	h.box(310,11,1,24,FAINT)
	word(0,57,"共享耐久" if g.human else "HP",14 if g.human else 16,ICE)
	h.box(74,51,167,1,ICE)
	for i in 5:
		h.box(74+33.5*i,54,32,6,Color(ICE,.26))
		h.box(74+33.5*i,54,32.*clampf(g.health*.05-i,0.,1.),6,ICE)
	word(296,57,"%d%%"%ceili(g.health),16,PAPER,2)
	word(0,87,"整备中    /    武装待命",14,ICE)
	var cooldown:float=g.spell if g.human else g.special
	word(296,87,("符卡   " if g.human else "SP   ")+("已恢复" if cooldown<=0. else clock(cooldown)),15,PAPER,2)
	place()
	_pause()

func special(g) -> bool:
	if g.cut=="kill" and (g.bastion.lost or g.ace_fall.active):
		_kill(g,g.phase==6)
		return true
	if not g.cut and g.phase==6 and g.bastion.lost:
		_regroup(g)
		return true
	return false
