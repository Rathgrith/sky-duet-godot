extends "res://hud/ink.gd"
## Catch-up notices are presentation-only. Expiry, slow motion and pause
## follow the same simulation clock as the wing partner.
const GRAZE_LIFE:=1.15
const SLIP_LEAD:=.72
const SLIP_NOW:=.36
const SLIP_LIFE:=2.4
const SLIP_WINDUP:=.29
const SLIP_AFTER:=.47
const SLIP_INK:=Color("061a2b")
const SLIP_ICE:=Color("90fcff")
const SLIP_WHITE:=Color("fcffff")
const LEAF:=Color("9dffc2")
const GOLD:=Color("ffde8a")
const ROSE:=Color("ffb5bd")

var _scene:=0
var _phase:=-1
var _last:=-1.
var _full:=false
var _full_at:=-10.
var _rush:=false
var _swept:=0
var _reward:=false
var _after_at:=-10.
var _after_text:=""
var _lost:=0
var _units:=0
var _run:Dictionary={}
var _shown:=false

func observe(g) -> void:
	var t:float=g.duo.simulation_time
	var id:int=g.get_instance_id()
	if id!=_scene or t<_last or _phase!=g.phase:
		_scene=id
		_phase=g.phase
		_full=false
		_rush=false
		_lost=0
		_units=0
		_after_at=-10.
		_after_text=""
	_last=t
	if g.human:
		_lost=0
		_units=floori(g.spirit)
	elif g.return_t>0. and g.recovery>0. and _units:
		_lost=_units
		_units=0
	else:
		_units=0
		if g.return_t<=0.:_lost=0
	var charged:bool=g.human and g.spirit>=3.
	if charged and not _full:_full_at=t
	_full=charged
	if g.overdrive>0.:
		_rush=true
		_swept=g.duo.cleared
		_reward=g.duo.reloaded
		_after_text=""
	elif _rush:
		_rush=false
		_swept=maxi(_swept,g.duo.cleared)
		if _swept:
			_after_at=t
			_after_text="穿越弹幕   ×%d"%_swept+("     MSL +1" if _reward or g.duo.reloaded else "")
	_shown=false
	_run=recent(g)

static func recent(g) -> Dictionary:
	var r:Dictionary=g.duo.graze_run
	if r.is_empty() or r.human!=g.human or r.phase!=g.phase or r.pilot!=g.host.pilot:return {}
	if g.detach>0. or g.return_t>0. or g.duo.recall or g.phase_done or g.health<=0.:return {}
	var age:float=g.duo.simulation_time-r.at
	return r if age>=0. and age<GRAZE_LIFE else {}

static func amount(n:float) -> String:
	return "<0.01" if n<.01-1.e-8 else "+"+str(roundf(n*100.)*.01).trim_suffix(".0")

static func gain(hp:float) -> String:
	var value:=roundf(hp*10.)*.1
	return str(value).trim_suffix(".0") if value>0. else "<0.1"

func bank_line(g) -> String:
	if g.recovery>0.:
		return "灵力 −%d"%_lost if _lost else ""
	var r:Dictionary=g.duo.bank_result
	if not r or not r.units or g.duo.simulation_time-r.at>=4.8:return ""
	var items:=PackedStringArray()
	if r.hp>0.:items.append("耐久 +"+gain(r.hp))
	if r.sp>0.:items.append("SP −"+clock(r.sp))
	return "   ".join(items) if items else "灵力回收 ×%d"%r.units

func _ramp(x:float,y:float,width:float,height:float,start:Color,end:Color) -> void:
	h.draw_polygon([Vector2(x,y),Vector2(x+width,y),Vector2(x+width,y+height),Vector2(x,y+height)],[start,end,end,start])

func graze_row(g) -> void:
	if not _run:return
	var top:=83.*SCALE
	if g.mission==1:
		top=153. if g.calls.combo>1 or g.ridge.chain_log else 130.
	elif h.finale.active:
		top=maxf(top,h.finale._report_bottom+8.)
		var rows:=0
		for event in g.bastion.chain_log:
			if g.time-event.at>3.5:break
			rows+=1
		if rows:top+=34.+25.*mini(rows,3)
	elif g.recon and g.recon.alive:top+=39.*SCALE
	var area:=Rect2(31.*SCALE,top,278.*SCALE,28.*SCALE)
	if area.end.y>436.5-105.*SCALE:return
	# Keep the current target's bracket ahead of the score, even if this
	# means sending the graze total to the footer for that frame.
	for block in h.chant.reserved:
		if area.position.y<block.y and area.end.y>block.x:return
	for box:Rect2 in h.tags:
		if g.mission==1 and box==Rect2(26,13,336,130):continue
		if box.intersects(area):return
	h.tags.append(area)
	h.chant.reserve(area)
	_shown=true
	var r:=_run
	var age:float=g.duo.simulation_time-r.at
	var alpha:=1.-smoothstep(.91,GRAZE_LIFE,age)
	var pop:=1.-smoothstep(0.,.23,age) if h.host.hud_shake else 0.
	var tone:=Color(Color("ffe08b") if r.pilot else Color("ff9eaa"),alpha) if r.human else Color("80f9ea",alpha)
	var origin:=Vector2(35.*SCALE,top+14.*SCALE)
	place(origin,0.,SCALE)
	_ramp(-4.,-14.,217.,28.,Color("051625",.88*alpha),Color("011526",.66*alpha))
	_ramp(213.,-14.,61.,28.,Color("011526",.66*alpha),Color("01142600"))
	h.box(-3,-14,2,28,tone)
	place(origin+Vector2(13.*SCALE,0),0.,SCALE*(1.+pop*.36))
	path([Vector2(-8,0),Vector2(-2,-2),Vector2(0,-10),Vector2(2,-2),Vector2(8,0),Vector2(2,2),Vector2(0,10),Vector2(-2,2)],tone)
	path([Vector2(-3,0),Vector2(0,-4),Vector2(3,0),Vector2(0,4)],Color(Color.WHITE,alpha))
	place(origin,0.,SCALE)
	var count:="GRAZE  ×%d"%r.streak
	var points:="+%d"%r.points
	var left:=28.+_digits.get_string_size(count,0,-1,16).x
	var right:=269.-_digits.get_string_size(points,0,-1,16).x
	word(28,.5,count,16,Color("f5ffff",alpha))
	word(269,.5,points,16,Color("ffdf86",alpha),2)
	var detail:="灵力 "+amount(r.spirit) if r.spirit>0. else "SYNC "+amount(r.sync) if r.sync>0. else ""
	if detail and _digits.get_string_size(detail,0,-1,13).x+11.<right-left:
		word((right+left)*.5,.5,detail,13,tone,1)
	var length:=(left-1.)*(1.-age/GRAZE_LIFE if h.host.hud_shake else 1.)
	_ramp(-1.,12.5,length,1.5,tone,Color(tone,.33*alpha))
	place()

static func slip_info(g,warning:Dictionary) -> Dictionary:
	if not g.human or g.detach>0. or g.return_t>0. or g.phase_done or g.mission==2 or g.clearance.alert:return {}
	var r:Dictionary=g.rider.slip
	if warning:
		var phase:=clampf((warning.eta-SLIP_NOW)/(SLIP_LEAD-SLIP_NOW),0.,1.)
		return {"arc":true,"button":warning.now,"key":("RT" if g.host.pad else "Shift") if warning.now else "",
			"vertical":warning.vertical,"phase":phase,"value":clock(warning.eta),"fraction":warning.eta/SLIP_NOW,
			"color":Color("ffdc78") if warning.now else Color("ff9d7b"),"alpha":1.-smoothstep(SLIP_LEAD-.062,SLIP_LEAD,warning.eta)}
	if r.is_empty() or r.age>=SLIP_LIFE:return {}
	var elapsed:float=r.age-r.fired if not r.ready else 0.
	if elapsed>SLIP_AFTER:return {}
	var wind:bool=r.ready and r.age<SLIP_WINDUP
	var can:bool=g.target and g.target.alive and g.terrain_seen and g.pos.distance_to(g.aim(g.target))<=g.lock_range
	var label:="擦过  +70" if wind else "COUNTER  ×%d"%(4 if g.host.pilot else 3) if not r.ready else "反击" if can else "接近"
	var alpha:=smoothstep(0.,.09,r.age)*smoothstep(0.,.21,SLIP_LIFE-r.age) if r.ready else 1.-smoothstep(.263,SLIP_AFTER,elapsed)
	return {"arc":false,"button":true,"key":("A" if g.host.pad else "J") if r.ready and not wind else "",
		"label":label,"value":clock(SLIP_LIFE-r.age),"fraction":1.-(r.age/SLIP_LIFE if r.ready else elapsed/SLIP_AFTER),
		"color":SLIP_ICE,"alpha":alpha}

func _slot(g,center:Vector2,radius:float) -> Vector2:
	var y:=clampf(center.y+radius*.31,100.,900.*.734)
	var left:bool=h.host.pilot==1
	for sign_ in ([-1.,1.] if left else [1.,-1.]):
		var x:float=center.x+sign_*(radius+84.*SCALE)
		if x<77.*SCALE or x>1600.-77.*SCALE:continue
		if x<197.*SCALE and y>900.-236.*SCALE or x>1600.-274.*SCALE and y>900.-215.*SCALE:continue
		if g.target and g.target.alive:
			var point:Vector3=g.aim(g.target)
			if not g.cam.is_position_behind(point):
				var p:Vector2=g.cam.unproject_position(point)
				if absf(p.x-x)<147. and absf(p.y-y)<111.:continue
		var size:=Vector2(68,14)*SCALE
		var test:=Rect2(Vector2(x,y)-size,2.*size)
		if not h.tags.any(func(t):return t.intersects(test)):return Vector2(x,y)
	return Vector2.ZERO

func slip_readout(g) -> void:
	if not g.human or g.detach>0. or g.phase_done or g.clearance.alert:return
	var warning:Dictionary=g.duo.slip_cue(g)
	var info:=slip_info(g,warning)
	if not info or info.alpha<=0.:return
	var pos:Vector3=g.pilot.position
	var depth:float=-g.cam.to_local(pos).z
	if depth<=0.:return
	var center:Vector2=g.cam.unproject_position(pos)
	if not Rect2(56,80,1488,760).has_point(center):return
	var fp:=450./tan(deg_to_rad(g.cam.fov*.5))
	var radius:=clampf(fp/depth*.91,48.*SCALE,134.*SCALE)
	var alpha:float=info.alpha
	var shade:=Color(info.color,alpha)
	var white:=Color(SLIP_WHITE,alpha)
	var ink:=Color(SLIP_INK,alpha)
	if info.arc:
		var angle:float=h.alerts._ray(g,warning.point,center,fp)
		place(center,angle,SCALE)
		var d:float=radius/SCALE+info.phase*26.
		var arc:float=.47+info.phase*.32
		h.draw_arc(Vector2.ZERO,d,-arc,arc,44,ink,4.4,true)
		h.draw_arc(Vector2.ZERO,d,-arc,arc,44,shade,2.4,true)
		for side in [-1.,1.]:
			var gap:float=side*(.06+.42*info.phase)
			h.draw_arc(Vector2.ZERO,d-5.,gap-.05,gap+.05,7,white,2.1,true)
		path([Vector2(d-7,0),Vector2(d+6,-7),Vector2(d+4,0),Vector2(d+6,7)],shade,ink,1.35)
		place()
	if not info.button:return
	var slot:=_slot(g,center,radius)
	if slot==Vector2.ZERO:return
	h.tags.append(Rect2(slot-Vector2(68,14)*SCALE,Vector2(136,28)*SCALE))
	place(slot,0.,SCALE)
	wash(0,0,90,26,Color("00142a",alpha*.85))
	path([Vector2(-64,12),Vector2(-56,-13),Vector2(64,-13),Vector2(56,12)],Color("031424",alpha*.71))
	if info.key:
		path([Vector2(-56,8),Vector2(-51,-9),Vector2(-13,-9),Vector2(-18,8)],shade)
		word(-35,.7,info.key,13,ink,1,35.,false)
		if info.arc:
			place(slot+Vector2(2.*SCALE,0.),PI*.5 if info.vertical else 0.,SCALE)
			for s in [-1.,1.]:line([Vector2(4*s,-4),Vector2(9*s,0),Vector2(4*s,4)],shade,2.)
			h.bar(Vector2(-8,0),Vector2(8,0),white,1.4)
			place(slot,0.,SCALE)
		else:word(1,0,info.label,14,white,1,28.,false)
		word(52,.5,info.value,14,shade,2,34.,false)
	else:word(0,0,info.label,15,shade,1,114.,false)
	h.bar(Vector2(-61,12),Vector2(56,12),Color("6893a9",.54*alpha),2.)
	h.bar(Vector2(-61,12),Vector2(-61.+117.*clampf(info.fraction,0.,1.),12),shade,2.5)
	place()

func footer(g) -> Dictionary:
	if not g.duo.active_scene(g) or g.duo.recall or g.health<=0.:return {}
	# A wingman distress call, the blast warning or a louder mission
	# announcement owns this line. The instrument stack remains available.
	if g.time<g.wing_until or g.clearance.alert:return {}
	if (g.rescue.active or g.time<g.rescue.notice_end) and g.overdrive<=0. and g.duo.burst<=0. and (not _after_text or g.duo.simulation_time-_after_at>=1.64):return {}
	if g.mission==1 and (g.ridge.pulse or (not g.human and g.time<6.5 and not h.host.route and not g.ridge.chain_log)):return {}
	if h.finale.active and g.bastion.open>0. and g.bastion.chain_log.size()>1 and g.time-g.bastion.chain_log.front().at<2.4:return {}
	if not g.human and g.pilot.seal>=.5 and (g.duo.burst>0. or g.overdrive>0.):
		var wide:bool=h.host.pilot==0
		var label:=("[RT]" if h.host.pad else "[Shift]")+"  按住突进    "+clock(g.duo.burst)
		if g.overdrive>0.:
			label="灵梦  ·  广域突进" if wide else "魔理沙  ·  高速突进"
			if g.duo.cleared:label="消弹  ×%d"%g.duo.cleared+("    MSL +1" if g.duo.reloaded else "")
		return {"label":label,"color":ROSE if wide else GOLD,"age":1.,"life":5.}
	var t:float=g.duo.simulation_time
	if _after_text and t-_after_at<1.64:
		return {"label":_after_text,"color":LEAF,"age":t-_after_at,"life":1.64}
	if _full and t-_full_at<2.15:
		var key:=" [X]" if h.host.pad else " [V]"
		return {"label":"灵力已满  ·  普攻 +15%   "+key+"  归机突进","color":LEAF,"age":t-_full_at,"life":2.15}
	if g.human and g.duo.window>2.8:
		return {"label":"破界接力  ·  标记目标近战伤害 +40%","color":GOLD,"age":4.5-g.duo.window,"life":1.7}
	if _run and not _shown:
		return {"label":"GRAZE  ×%d     +%d"%[_run.streak,_run.points],"color":GOLD,"age":t-_run.at,"life":GRAZE_LIFE}
	return {}

func prompt(g) -> bool:
	var data:=footer(g)
	if not data:return false
	var warning:bool=g.incoming or g.inbound or g.lock_warning or g.threat>0.
	if warning and g.lock_cam:return true
	var distress:bool=g.rescue.active or g.time<g.rescue.notice_end
	var y:=900.-(31. if warning else 114. if distress else 64.)*SCALE
	var w:=214.*SCALE
	var opacity:=smoothstep(0.,.086,data.age)*smoothstep(0.,.2,data.life-data.age)
	var clear:=Color("01173200")
	var mid:=Color("011732",.78*opacity)
	_ramp(800.-w,y-17.,w,34.,clear,mid)
	_ramp(800.,y-17.,w,34.,mid,clear)
	word(800.,y,data.label,17,Color(data.color,opacity),1,w*1.9)
	return true
