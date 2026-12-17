extends "res://hud/ink.gd"
## Confirmation, scoreboard and target damage trail on the regular flight HUD.
const GOLD:=Color("ffdf82")
const CREST=preload("res://cinema/crest.res")
const FEATHERS={"bandit":Color("ffac93"),"crow":Color("ff9caf"),"raider":Color("ffcc75"),"jammer":Color("e5beff")}
var bottom:=88.
var _held:Dictionary={}

func feed(g):
	var report=g.verdict
	var top:=83.
	if g.recon and g.recon.alive:top+=39.
	if h.relay_hud._shown:top+=33.
	bottom=top*SCALE
	var streak:bool=g.calls.combo>1
	var rows:Array=report.history()
	if not streak and not rows:return
	var visible_rows:=0
	for i in rows.size()+int(streak):
		var box:=Rect2(35.*SCALE,bottom,214.*SCALE,24.*SCALE)
		if box.end.y>326.:break
		var clear:=true
		for area:Rect2 in h.tags:
			if area.intersects(box):
				clear=false
				break
		if not clear:break
		h.tags.append(box)
		h.chant.reserve(box)
		bottom=box.end.y
		visible_rows+=1
	if not visible_rows:return
	place(Vector2(35.,top)*SCALE,0.,SCALE)
	var y:=9.
	if streak:
		word(3,y,"COMBO  ×%d"%g.calls.combo,15,GOLD)
		h.box(105,y-2,72,3,INK)
		h.box(105,y-2,72.*clampf(g.calls.expire/report.window,0.,1.),3,GOLD)
		y+=24.
		visible_rows-=1
	for i in visible_rows:
		var row:Dictionary=rows[i]
		var alpha:=smoothstep(0.,.06,row.age)*smoothstep(0.,.4,row.life-row.age)*(1.-i*.14)
		word(3,y,row.who.replace("BLACK CROWN","CROWN"),15,Color(MINT,alpha),0,131.)
		word(206,y,"+%d"%row.points,15,Color(GOLD if row.major else ICE,alpha),2,66.)
		y+=24.
	place()

func trail(g,u,x:float,y:float,w:float):
	if not h.host.hud_shake:return
	var loss:Dictionary=g.verdict.focused_loss(g,u)
	if not loss:return
	var edge:float=x+loss.live*w
	var span:float=w*(loss.tail-loss.live)
	if span<.4:return
	var a:=1.-smoothstep(.18,.46,loss.age)
	h.box(edge,y,span,2.5,Color(GOLD,a))
	h.box(edge,y-.9,1.4,4.3,Color(PAPER,a))

func _safe(g,area:Rect2)->bool:
	if not h.target_hud._clear(g,area):return false
	if (g.threat>0. or g.lock_warning or g.incoming or g.inbound or g.clearance.alert) and area.intersects(Rect2(565,160,470,125)):return false
	if g.message_time>0. and area.intersects(Rect2(529,148,542,44)):return false
	return true

func _slot(g,cue:Dictionary,done:bool)->Rect2:
	var width:=141. if done else 101.
	var dim:=Vector2(width,28.)*2.*SCALE
	var keep:bool=_held and _held.scene==g.get_instance_id() and g.verdict.clock-_held.at<.17 and (_held.uid==cue.uid or done and _held.done)
	if keep:
		var pinned:=Rect2(_held.pos-dim*.5,dim)
		if _safe(g,pinned):return pinned
		if done and _held.serial==cue.serial and cue.life-cue.age<.2:
			g.verdict.cue={}
			return Rect2()
	if not g.detach>0. and not g.return_t>0. and not g.duo.recall and not g.phase_done:
		for y in [193.5,235.5,273.5,162.5]:
			var rect:=Rect2(Vector2(800,y)-dim*.5,dim)
			if _safe(g,rect):return rect
	var left:bool=g.target and not g.cam.is_position_behind(g.aim(g.target)) and g.cam.unproject_position(g.aim(g.target)).x<800.
	var near:float=550. if left else 1050.
	var far:float=1600.-near
	for span in [141.,width] if cue.type=="hit" else [width]:
		dim.x=2.*span*SCALE
		for pos in [Vector2(near,206),Vector2(near,262),Vector2(far,206),Vector2(far,262),Vector2(near,152),Vector2(far,152),Vector2(1368,206),Vector2(232,216)]:
			var rect:=Rect2(pos-dim*.5,dim)
			if _safe(g,rect):return rect
	return Rect2()

func show(g):
	var report=g.verdict
	report.sync(g)
	var item:Dictionary=report.cue
	if not item or g.cut or g.phase_done:return
	var done:bool=item.type=="kill"
	var layer:Dictionary=item.get("impact",{})
	var broken:bool=layer.get("broken",false)
	var label:="DESTROYED"+("  ×%d"%item.count if item.count>1 else "") if done else "MISSED" if item.type=="miss" else "BREAK" if broken else "HIT"
	var who:String="TOTAL" if item.get("mixed",false) else item.who
	var layer_color:=Color("ffa8d2") if layer.get("magic",false) else ICE
	var color:=MINT if done else Color("ffb566") if item.type=="miss" else GOLD if broken else Color("c8d1d9") if layer and not layer.effective else layer_color
	var detail:=""
	var tint:=GOLD if done or broken else layer_color
	if done:detail="+%d"%item.points
	elif layer:detail=("GUARD " if layer.guarded else "HP ")+str(layer.percent)+"%"
	elif item.loss:
		detail="HP %d%%"%report.percent(item.loss.remaining)
		if item.loss.remaining<.3:tint=Color("ff9a78")
	var area:=_slot(g,item,done)
	if not report.cue:return
	var fade:=smoothstep(0.,.2,item.life-item.age)
	if not area.has_area():
		var top:=maxf(170.,bottom+1.)
		for pos in [Vector2(38,top),Vector2(38,top+30),Vector2(1292,top)]:
			area=Rect2(pos,Vector2(255,23)*SCALE)
			if not _safe(g,area):continue
			h.tags.append(area)
			report.delivered()
			place(area.position,0.,SCALE)
			h.box(0,0,255,23,Color(.015,.08,.16,.75*fade))
			h.box(0,1,3,21,Color(color,fade))
			var space:=112. if done else 72.
			word(9,11,label,16,Color(color,fade),0,space-10.)
			word(space+6.,11,who.replace("BLACK CROWN","CROWN"),15,Color(PAPER,fade),0,251.-space-(65. if detail else 8.))
			word(251,11,detail,15,Color(tint,fade),2,60.)
			place()
			return
		return
	report.delivered()
	_held={"scene":g.get_instance_id(),"serial":item.serial,"uid":item.uid,"at":report.clock,"pos":area.get_center(),"done":done}
	h.tags.append(area)
	h.chant.reserve(area)
	var enter:=smoothstep(0.,.14,item.age) if h.host.hud_shake else 1.
	place(area.get_center(),0.,SCALE)
	if done:
		_stamp(item,label,who,detail,enter,fade)
	else:
		_hit(item,label,who,detail,color,tint,enter,fade)
	place()

func _ramp(x:float,y:float,w:float,height:float,start:Color,end:Color):
	h.draw_polygon([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+height),Vector2(x,y+height)],[start,end,end,start])

func _plate(edge:float,span:float,height:float,color:Color):
	_ramp(-edge,-height,edge-span,2.*height,Color(color,0.),color)
	h.box(-span,-height,2.*span,2.*height,color)
	_ramp(span,-height,edge-span,2.*height,color,Color(color,0.))

func _hit(item:Dictionary,label:String,who:String,detail:String,color:Color,tint:Color,enter:float,a:float):
	wash(0,0,115.,41.,Color(.0,.075,.16,.68*a))
	_plate(118.,66.,24.,Color(.01,.08,.16,.44*a))
	var span:=_digits.get_string_size(label,0,-1,23).x*.5+10.
	var bar:=12.+9.*enter
	for s in [-1.,1.]:
		var x:float=s*(span+12.*(1.-enter))
		line([Vector2(x+bar*s,-14),Vector2(x+6*s,-14),Vector2(x,-8),Vector2(x+6*s,-2),Vector2(x+bar*s,-2)],Color(color,a),2.)
		if item.impact and (item.impact.effective or item.impact.broken):
			line([Vector2(x+11*s,-14),Vector2(x+5*s,-8),Vector2(x+11*s,-2)],Color(GOLD,a),1.5)
	word(0,-8,label,23,Color(color,a),1)
	var name_w:=_digits.get_string_size(who,0,-1,15).x
	var detail_w:=_digits.get_string_size(detail,0,-1,15).x+11. if detail else 0.
	var fit:=minf(1.,198./maxf(1.,name_w+detail_w))
	word(-detail_w*.5*fit,13,who,15,Color(PAPER,a),1,name_w*fit)
	if detail:word((name_w+11.)*.5*fit,13,detail,15,Color(tint,a),1,(detail_w-11.)*fit)
	var end:=88.*clampf((item.life-item.age)/.26,0.,1.)
	if end>1.:
		_ramp(-end,24,end*.5,1.45,Color(color,0.),Color(color,a))
		h.box(-end*.5,24,end,1.45,Color(color,a))
		_ramp(end*.5,24,end*.5,1.45,Color(color,a),Color(color,0.))

func _stamp(item:Dictionary,label:String,who:String,detail:String,enter:float,a:float):
	var size:=22 if item.count>1 else 25
	var score:=_digits.get_string_size(detail,0,-1,17).x
	var span:=clampf(maxf(_digits.get_string_size(label,0,-1,size).x,_digits.get_string_size(who,0,-1,17).x+score+16.),145.,191.)
	var x:=29.-span*.5
	_plate(span*.5+42.,span*.5+7.,26.,Color(.016,.086,.14,.8*a))
	_ramp(x,-26.,span,1.4,Color(MINT,a),Color(MINT,0.))
	_ramp(x,24.,span*clampf((item.life-item.age)/.31,0.,1.),1.3,Color(MINT,a),Color(MINT,0.))
	if item.age<.315 and h.host.hud_shake:h.box(x+span*smoothstep(0.,.315,item.age)-11.,23.,11.,2.2,PAPER)
	_emblem(item,x-32.,enter,a)
	word(x,-9,label,size,Color(MINT,a),0,span)
	word(x,12,who,17,Color(PAPER,a),0,span-11.-score)
	word(x+span,12,detail,17,Color(GOLD,a),2,score+.1)

func _emblem(item:Dictionary,x:float,enter:float,a:float):
	var role:String=item.role
	var color:=Color(GOLD if item.mixed or item.kind=="CROWN" else FEATHERS.get(role,MINT),a)
	for s in [-1.,1.]:
		var k:float=x+s*(22.+6.*(1.-enter))
		line([Vector2(k-s*9,-15),Vector2(k,-6),Vector2(k,6),Vector2(k-s*9,15)],color,1.5)
	if item.mixed:
		for i in [-7,0,7]:line([Vector2(x-10,i-4),Vector2(x,i+1),Vector2(x+10,i-4)],color,2.6)
	elif item.kind=="CROWN":
		h.draw_texture_rect(CREST,Rect2(x-20.5,-20.5,41.,41.),false,Color(Color.WHITE,a))
	elif role=="jammer":
		h.draw_arc(Vector2(x,0),11.7,.05,4.9,26,color,4.4,true)
		path([Vector2(x+5,-13),Vector2(x+7.5,-6),Vector2(x+14,-4),Vector2(x+7.5,-2),Vector2(x+5,5),Vector2(x+2.5,-2),Vector2(x-4,-4),Vector2(x+2.5,-6)],color)
	elif role in ["bandit","raider","crow"]:
		for s in [-1.,1.]:
			if role=="raider":
				path([Vector2(x+s,-14),Vector2(x+13*s,-1),Vector2(x+6*s,-1),Vector2(x+13*s,15),Vector2(x+s,3)],color)
			else:
				var small:=role=="crow"
				path([Vector2(x+(3 if small else 2)*s,1),Vector2(x+16*s,-9 if small else -13),Vector2(x+12*s,1),Vector2(x+(3 if small else 4)*s,5)],color)
				path([Vector2(x+(3 if small else 5)*s,7 if small else 8),Vector2(x+(9 if small else 11)*s,5),Vector2(x+2*s,11 if small else 14)],color)
		if role!="raider":path([Vector2(x,-13),Vector2(x+4,-6),Vector2(x,-1),Vector2(x-4,-6)],color)
	else:
		line([Vector2(x-12,-3),Vector2(x-4,0),Vector2(x,-12),Vector2(x+4,0),Vector2(x+12,-3),Vector2(x+3,6),Vector2(x,11),Vector2(x-3,6),Vector2(x-12,-3)],color,2.3)
		h.box(x-1.25,-3,2.5,8,color)

func ticks(g,u,pos:Vector2,r:float):
	var cue:Dictionary=g.verdict.cue
	if not cue or cue.type!="hit" or cue.uid!=u.get_instance_id():return
	var age:float=g.duo.simulation_time-cue.hit_at
	if age<0. or age>=.126:return
	var fade:=smoothstep(.035,.126,age)
	var broken:bool=cue.impact.get("broken",false)
	var tint:=Color(GOLD if broken else PAPER if not cue.impact else Color("ff95cd") if cue.impact.magic else ICE,1.-fade)
	var radius:=minf(r*.65,48.)+fade*4.
	var half:=minf(.26,(5.7 if broken else 4.)/radius)
	var weight:=2.9 if broken else 2.32
	for i in 4:
		var axis:float=PI*(.25+.5*i)
		if not h.host.hud_shake:
			h.draw_line(pos+Vector2.from_angle(axis)*8.5,pos+Vector2.from_angle(axis)*15.55,tint,2.,true)
			continue
		h.draw_arc(pos,radius,axis-half,axis+half,8,Color(INK,(1.-fade)*.93),weight+2.6,true)
		h.draw_arc(pos,radius,axis-half,axis+half,8,tint,weight,true)
		if not broken and cue.impact.get("effective",false):
			h.draw_arc(pos,radius+4.,axis-half*.68,axis+half*.68,8,Color(GOLD,1.-fade),1.7,true)

func opening(g,u,d:float)->Dictionary:
	if u.armor_time<=0. or u.guard>0. or u.retreat or not u.alive or g.phase_done:return {}
	var girl:bool=u.kind!="GATE" and not (u.kind=="SEAL" and u.site>0)
	var text:="角色" if girl else "战机"
	if g.return_t>0. or g.detach>0. or g.duo.recall:text="交接"
	elif girl and d>g.duo.RANGE[g.host.pilot]:text="接近"
	elif girl!=g.human:text="冷却" if g.recovery>0. else ("X 切换" if h.host.pad else "V 切换")
	return {"text":text,"span":82. if "切换" in text else 69.,"time":u.armor_time,"magic":girl}

func opening_badge(data:Dictionary,right:float,y:float):
	var left:float=right-data.span
	var split:=right-31.
	var tone:=Color("ff95cd") if data.magic else ICE
	var urgent:=Color("ffbc58") if data.time<=2. else PAPER
	path([Vector2(left-5,y+9),Vector2(left-1,y-10),Vector2(right+2,y-10),Vector2(right+2,y+6),Vector2(right-1,y+10),Vector2(left-5,y+10)],Color("031127f2"),INK)
	path([Vector2(left-4,y+7),Vector2(left,y-9),Vector2(split+2,y-9),Vector2(split-2,y+7)],tone)
	word((left+split)*.5-1,y-.37,data.text,13,INK,1,split-left-1.,false)
	word((right+split)*.5+.6,y-.35,"%.1f"%(ceilf(data.time*10.)*.1),14,urgent,1,29.)
	h.box(left-3,y+8,data.span+3.,2.,Color("395067"))
	h.box(left-3,y+8,(data.span+3.)*clampf(data.time/9.,0.,1.),2.,urgent if data.time<=2. else tone)
