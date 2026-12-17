extends "res://hud/ink.gd"
## Boss health and guard are independent. Only the selected target issues
## a swap prompt. A secondary target moves its instructions beside the task.
const CREST:=preload("res://cinema/crest.res")
const PINK:=Color("ff95cd")
const VIOLET:=Color("c698ff")
const COLORS:=[Color("ffc95c"),Color("ff6855"),Color("82ddfb")]
const PLUM:=Color("e6d7ff")
const PALE:=Color("c0d0df")
const GOLD:=Color("ffd571")
var _leader:Dictionary={}
var _secondary:Dictionary={}
var _game_id:=0
var _shade:GradientTexture2D

func _panel(x:float,y:float,w:float,height:float) -> void:
	if not _shade:
		_shade=GradientTexture2D.new()
		_shade.width=8
		_shade.height=96
		_shade.fill_to=Vector2.DOWN
		var gradient:=Gradient.new()
		gradient.colors=PackedColorArray([Color("031326e0"),Color("0519318c")])
		_shade.gradient=gradient
	h.draw_texture_rect(_shade,Rect2(x,y,w,height),false)

static func callsign(u,compact:=false) -> String:
	match u.kind:
		"FORTRESS": return "CORE" if compact else "FORTRESS CORE"
		"CROWN": return ("CROWN " if compact else "BLACK CROWN ")+"%02d"%(u.site+1)
		"SEAL": return u.name_ if u.socket>=2 else "PORT NODE" if u.site<0 else "STBD NODE"
		"AA","CIWS":
			if compact: return u.kind+(" L" if u.site<0 else " R")
			return ("PORT " if u.site<0 else "STBD ")+u.kind
	return u.name_

static func physical(u) -> bool:
	return not (u.kind=="SEAL" and u.site>0)

static func _sample(old:Dictionary,level:float,t:float,quiet:bool) -> Dictionary:
	var live:=clampf(level,0.,1.)
	if not old or quiet or t<old.t: return {"live":live,"t":t,"tail":live,"impact":0.,"gain":0.}
	var loss:bool=live<old.live
	var rise:bool=live>old.live
	var edge:float=old.tail if loss else live if rise else old.get("edge",live)
	var changed:float=t if loss or rise else old.get("changed",t)
	var restore:float=t if rise else -1. if loss else old.get("restore",-1.)
	var cut:float=old.live-live if loss else 0. if rise else old.get("cut",0.)
	var impact:float=(1.-smoothstep(0.,.23,t-changed))*(.36+.64*smoothstep(.003,.055,cut)) if cut else 0.
	return {"live":live,"t":t,"tail":lerpf(edge,live,smoothstep(.10,.48,t-changed)),
		"edge":edge,"changed":changed,"restore":restore,"cut":cut,"impact":impact,"gain":1.-smoothstep(0.,.64,t-restore)}

func _state(g,u,prev:Dictionary) -> Dictionary:
	if prev.get("slot",-1)!=u.slot: prev={}
	var quiet:bool=not h.host.hud_shake
	var hp:=_sample(prev.get("hp",{}),u.hp/maxf(.01,u.health),g.time,quiet)
	var shield:=_sample(prev.get("shield",{}),u.guard/maxf(.01,u.armor),g.time,quiet)
	var opened:bool=u.armor_time>0.
	var jet:=physical(u)!=opened
	var mode:="战机" if jet else "角色"
	var status:="有效攻击"
	if u!=g.target: status=""
	elif g.return_t>0. or g.detach>0.: status="交接中"
	elif not jet and g.pos.distance_to(g.aim(u))>g.duo.RANGE[h.host.pilot]: status="接近 %dm"%g.duo.RANGE[h.host.pilot]
	elif g.human==jet:
		status="切换"+mode if g.recovery<=0. else mode+"  "+clock(g.recovery)
	var window:float=g.squad.OPENING if u==g.boss and u.kind=="CROWN" and g.squad.directive=="金翼断裂" else 9.
	return {"slot":u.slot,"hp":hp,"shield":shield,"open":opened,"remaining":u.armor_time,"window":window,
		"status":status,"jet":jet,"hue":ICE if jet else PINK,"guard_jet":physical(u)}

func badge(p:Vector2,scale:float,crown:bool) -> void:
	if crown:
		var size:=48.*scale
		h.draw_texture_rect(CREST,Rect2(p-Vector2.ONE*size*.5,Vector2.ONE*size),false)
		return
	h.draw_circle(p,19.*scale,Color("120d28"))
	h.draw_arc(p,19.*scale,0.,TAU,52,VIOLET,1.,true)
	for i in 8:
		h.draw_arc(p,22.*scale,i*PI/4.+.075,(i+1)*PI/4.-.075,14,VIOLET if i%2 else PLUM,2.3*scale,true)
	for s in [-scale,scale]:
		path([p+Vector2(4*s,-scale),p+Vector2(24*s,-6*scale),p+Vector2(14*s,4*scale),p+Vector2(6*s,5*scale)],PLUM,Color("14152c"),1.4)
		h.bar(p+Vector2(7*s,-.5*scale),p+Vector2(19*s,-4*scale),Color("654893"),1.5)
	for i in 3:
		var r:float=[8.,5.,3.][i]*scale
		path([p+Vector2(0,-r*2),p+Vector2(r,0),p+Vector2(0,r*2),p+Vector2(-r,0)],[VIOLET,PAPER,Color("7041be")][i],INK if i==0 else Color.TRANSPARENT,2.)

func _meter(x:float,y:float,width:float,m:Dictionary,shield:bool,active:bool,c:Color) -> void:
	var w:float=width*m.live
	var tail:float=width*m.tail
	h.box(x,y,width,8,Color("49627c88"))
	if tail>w: h.box(x+w,y,tail-w,8,Color("ffb46c"))
	if w>0.:
		h.box(x,y,w,8,Color(c,1. if active else .71))
		h.box(x,y,w,1,Color("ffffff70"))
		h.box(x,y+6,w,2,Color("08163151"))
		if m.gain>0.: h.box(x,y,w,8,Color(PAPER,m.gain*.63))
	for i in range(1,10 if shield else 4):
		h.box(x+roundf(width*i/(10. if shield else 4.))-1.,y+(0. if shield else 5.),2,8 if shield else 3,Color("0a1a31"))
	if active and w>0.: h.box(x+maxf(0.,w-2.),y-1,2,10,PAPER)
	if m.impact>0.:
		h.box(x+maxf(0.,w-8.),y,minf(width-w,8.)+minf(w,8.),8,Color(PAPER,.56*m.impact))
		h.box(x+clampf(w-1.,0.,width-2.),y-1,2,10,Color(PAPER,m.impact))

func _prompt(s:Dictionary,right:float,mid:float,top:bool) -> void:
	var label:String=s.status
	var valid:=label=="有效攻击"
	var swap:=label.begins_with("切换")
	var col:Color=s.hue if valid or swap or label.begins_with("接近") else DIM
	var x:=right-98.
	path([Vector2(x+6,mid-10),Vector2(right,mid-10),Vector2(right,mid+10),Vector2(x,mid+10),Vector2(x,mid-4)],col if valid else Color(col,.14))
	if not valid: h.box(right-2,mid-10,2,20,col)
	if valid:
		line([Vector2(x+9,mid),Vector2(x+13,mid+4),Vector2(x+20,mid-4)],INK,2.)
	elif swap:
		if h.host.pad: h.draw_circle(Vector2(x+16,mid),8,col)
		else: h.box(x+8,mid-8,16,16,col)
		word(x+16,mid,"X" if h.host.pad else "V",13,INK,1,0.,false)
	word(right-7,mid,label,14,INK if valid else col,2,67. if valid or swap else 88.,not valid)
	if top and s.open:
		var tint:=Color("ff9970") if s.remaining<=2. else GOLD
		word(x-10,13,"破防  "+clock(s.remaining),14,tint,2,76.)
		h.box(x-86,22,76,2,Color(tint,.22))
		h.box(x-86,22,76.*clampf(s.remaining/s.window,0.,1.),2,tint)

func _layer(x:float,y:float,w:float,s:Dictionary,shield:bool,top:bool) -> void:
	var active:bool=shield!=s.open
	var jet:bool=shield==s.guard_jet
	var tint:=ICE if jet else PINK
	var m:Dictionary=s.shield if shield else s.hp
	var label:=("机械" if jet else "魔法")+("架势" if shield else "本体")
	if active: path([Vector2(x,y-5),Vector2(x+6,y),Vector2(x,y+5)],tint)
	var indent:=10. if active or not top else 0.
	word(x+indent,y,label,14,tint if active and top else PAPER if active else PALE)
	if active:
		word(x+(74. if top else 96.),y,("·  弱点  " if top else "弱点  ")+("战机" if jet else "角色"),14,tint)
	elif shield and not top:
		h.draw_arc(Vector2(x+101,y),5.5,-PI*.5,-PI*.5+TAU*clampf(s.remaining/s.window,0.,1.),28,GOLD,2.,true)
		word(x+116,y,"破防 "+clock(s.remaining),14,GOLD)
	word(x+w,y,"%d%%"%ceili(m.live*100.),16,PAPER if active else PALE,2)
	_meter(x,y+(11. if top else 9.),w,m,shield,active,tint)

func commander(g,u) -> void:
	var crown:bool=u.kind=="CROWN"
	var tint:=GOLD if crown else VIOLET
	_leader=_state(g,u,_leader)
	var s:=_leader
	place(Vector2(581.,0.),0.,SCALE)
	if not s.status:
		_panel(-66.,0.,546.,39.)
		h.box(-66,0,60,1.5,tint)
		badge(Vector2(-34,19),.72,crown)
		word(0,19,callsign(u),16,Color("f1d9a3") if crown else PALE)
		var start:=142. if crown else 132.
		var span:=(466.-start-14.)*.5
		for i in 2:
			var x:=start+(span+14.)*i
			var fraction:float=s.hp.live if i else s.shield.live
			word(x,15,"HP" if i else "GUARD",13,PALE)
			word(x+span,15,"%d%%"%ceili(fraction*100.),14,PAPER,2)
			h.box(x,25,span,6,Color("071729d9"))
			h.box(x,26,span,4,Color("53657c92"))
			if fraction>0.: h.box(x,26,span*fraction,4,Color(PINK if i else ICE,.76))
			if i==0:
				for j in range(1,10): h.box(x+roundf(j*span*.1),26,1,4,INK)
	else:
		_panel(-66.,0.,546.,62.)
		badge(Vector2(-34,31),1.,crown)
		h.box(-66,0,59,2,tint)
		h.box(-7,7,1,47,Color("c3dcff29"))
		h.box(0,26,466,1,Color("b4daff29"))
		word(0,14,callsign(u),19,GOLD if crown else PAPER)
		if crown: word(157,14,"/   SU-57",14,PALE)
		_prompt(s,466.,14.,true)
		_layer(0.,36.,223.5,s,true,true)
		_layer(242.5,36.,223.5,s,false,true)
	place()
	h.tags.append(Rect2(511,0,578,43 if not s.status else 66))

func _selected(g,u,y:float) -> void:
	_secondary=_state(g,u,_secondary)
	var s:=_secondary
	_panel(0.,y,294.,86.)
	h.box(0,y+3.,2,78,s.hue)
	h.box(5,y+4.,32,17,AMBER)
	word(21,y+12.5,"TGT",13,INK,1,0.,false)
	word(43,y+12.5,callsign(u),17,PAPER,0,141.)
	_prompt(s,289.,y+12.5,false)
	_layer(9.,y+35.,276.,s,true,false)
	_layer(9.,y+63.,276.,s,false,false)

func _watch(g,ship,focus,y:float) -> void:
	var label:=""
	var state:=""
	var tint:=ICE
	var amount:=1.
	var fixed:bool=focus and focus.kind in ["AA","CIWS"]
	var open:float=ship.open if ship else 0.
	if open>0. and not fixed:
		label="要塞易伤 +25%"
		state=clock(open)
		tint=GOLD
		amount=clampf(open/9.,0.,1.)
	elif fixed:
		label=("左舷" if focus.site<0 else "右舷")+("防空塔" if focus.kind=="AA" else "近防阵")
		amount=clampf(focus.hp/focus.health,0.,1.)
		tint=ICE if focus.kind=="AA" else PLUM
		state="%d%%"%ceili(amount*100.)
	else:
		var aa:=0
		var close:=0
		var linked:=0
		var deck:Array=ship.watch
		for unit in deck:
			if not unit.alive or unit.kind not in ["AA","CIWS"] or unit.offline: continue
			if unit.kind=="AA": aa+=1
			else: close+=1
			if focus and focus.socket==unit.socket: linked+=1
		if focus and focus.kind=="SEAL":
			label="击破后连爆" if linked else "同侧防空"
			state="%d 座"%linked if linked else "已清除"
			amount=1. if linked else 0.
		else:
			label="AA  %d    CIWS  %d"%[aa,close]
			state="防空 · 可选" if aa+close else "已清除"
			amount=(aa+close)*.25
		if not amount: tint=MINT
	wash(129.,y+13.,224.,23.,Color("00152b69"))
	word(5,y+13.,label,14,tint)
	word(289,y+13.,state,14,PAPER,2)
	if amount>0.: h.box(0,y+28.,294.*amount,3,tint)

func _wing(g,y:float) -> void:
	var squad=g.squad
	var linked=g.link if g.link and g.link.alive else null
	var broken:bool=squad.directive=="金翼断裂" and g.boss and g.boss.armor_time>0.
	var state:String=squad.directive if squad.directive else "交叉掩护"
	var tip:=""
	var k:="◀" if h.host.pad else "B"
	var tint:=PINK if broken else GOLD if linked else PAPER
	var period:float=squad.CROWN_PERIOD[clampi(squad.phase,0,2)]/squad.TEMPO[clampi(h.host.difficulty,0,2)]
	var remaining:float=clampf(squad.until/period,0.,1.) if squad.wings else 1.
	if broken:
		state="金翼断裂"
		tip="攻击 01" if g.target==g.boss else k+" › 01"
		remaining=clampf(g.boss.armor_time/g.squad.OPENING,0.,1.)
	elif linked:
		var donor:bool=linked==g.target
		state=("命中断线" if linked.guard<=0. else "破防断线") if donor else "金翼共鸣"
		tip=k+" › 0%d"%(linked.site+1) if g.target==g.boss else "护卫 0%d"%(linked.site+1) if donor else k+" › 01"
	else:
		if state=="金翼断裂": state="重新编队"
		if squad.wings: tip="%.1f s"%maxf(0.,squad.until)
	var lesson=h.host.intel.flight.breakwing
	if lesson:
		if lesson.cut:
			state="追击 01"
			tip=clock(lesson.left)
			remaining=lesson.left/g.squad.OPENING
			tint=PINK
		elif linked:
			state="02 架势"
			tip="%d%%"%ceili(100.*linked.guard/linked.armor)
			remaining=linked.guard/linked.armor
			tint=ICE
		else:
			state="接近编队" if not lesson.observed else "金翼脱离"
			tip=clock(squad.until)
	h.box(1,y,293,29,Color("081423be"))
	for i in 3:
		var unit=null
		for u in g.enemies:
			if u.kind=="CROWN" and u.site==i and u.alive:
				unit=u
				break
		var x:=21.+i*37.
		var col:Color=COLORS[i] if unit else Color("718191")
		var lock:bool=unit and g.target==unit
		path([Vector2(x-14,y+4),Vector2(x+18,y+4),Vector2(x+13,y+24),Vector2(x-19,y+24)],col if lock else INK)
		for j in i+1:
			h.bar(Vector2(x-13+j*3,y+7),Vector2(x-16.5+j*3,y+21),INK if lock else col,1.8 if i else 3.)
		word(x+3,y+14,"0%d"%(i+1),14,INK if lock else PAPER if unit else DIM,1,0.,not lock)
		if not unit: h.bar(Vector2(x-12,y+22),Vector2(x+13,y+6),RED,2.)
		if unit and unit==linked: h.box(x-15,y+24,27,2.5,GOLD)
	word(119,y+14,state,14,tint)
	word(288,y+14,tip,15,PAPER if linked or broken else DIM,2)
	if remaining>0.: h.box(1,y+29,293.*remaining,2,tint)

func drill(g)->float:
	# The exercise clock already owns the first 76 pixels.
	# Before a trophy is earned its optional objective sits at y=81..110.
	var trophy:bool=g.cards.duel>=0 and not g.host.cards.owns(g.cards.duel)
	var y:=114. if trophy else 78.
	place(Vector2(30.,y),0.,1.10)
	_wing(g,0.)
	place()
	h.tags.append(Rect2(30.,13.,358. if trophy else 325.,y+24.))
	return y+36.

func report(g,ship) -> float:
	if _game_id!=g.get_instance_id():
		_leader={}
		_secondary={}
		_game_id=g.get_instance_id()
	if g.boss and g.boss.alive and not g.boss.offline: commander(g,g.boss)
	var focus=g.target if g.target and g.target.alive else null
	place(Vector2(37.,34.),0.,SCALE)
	wash(129.,17.,244.,62.,Color("00132176"))
	word(2,1,"TIME",15,MINT)
	word(114,1,"%02d:%02d"%[int(g.time)/60,int(g.time)%60],20,PAPER,2)
	h.box(124,-6,1,14,Color("b5ffdb86"))
	word(135,1,"SCORE",15,MINT)
	word(291,1,"%07d"%(g.score+g.bonus),21,PAPER,2,83.)
	word(2,29,"TGT",16,MINT)
	word(61,29,"破坏四处结界枢纽" if g.training_active() and g.drill.index==2 else "摧毁要塞核心" if g.phase==6 else "击落敌方长机",17)
	word(291,29,"%d / 4"%ship.down if g.training_active() and g.drill.index==2 else "0 / 1" if g.boss and g.boss.alive else "1 / 1",18,AMBER,2)
	h.box(2,44,289,1.2,Color("8cffc979"))
	if g.phase==6: _watch(g,ship,focus,48.)
	else: _wing(g,48.)
	var y:=87.
	if focus and focus!=g.boss and focus.armor>0.:
		_selected(g,focus,y)
		y+=96.
	else: _secondary={}
	place()
	h.tags.append(Rect2(27.,14.,333.,y*SCALE+25.))
	return y*SCALE+34.
