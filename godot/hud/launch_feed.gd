extends "res://hud/ink.gd"
## A launch owns one brief, even if the camera moves to the second plane.
## Event elapsed time is unscaled HUD time. Liftoff age is simulation time.
const LIFE:=3.15
const GOLD:=Color("ffda87")
const FRAME:=Color("041421")
var occupied:=false
var delivered:=false
var paused:=false
var lane:=0
var age:=0.
var card:=Rect2()
var caption:=""
var _scene:=-1
var _serial:=-1
var _phase:=-1
var _last:=0.
var _small:=false
var _narrow:=false

static func crop(source:Vector2,area:Vector2)->Rect2:
	if source.x<=0. or source.y<=0. or area.x<=0. or area.y<=0.:return Rect2()
	var span:=area/maxf(area.x/source.x,area.y/source.y)
	return Rect2(((source-span)*.5).max(Vector2.ZERO),span)

func _clock(g,deck)->bool:
	if deck.serial<=0 or deck.elapsed<0.:return false
	if _scene!=g.get_instance_id() or deck.serial!=_serial or deck.elapsed<_last:
		_scene=g.get_instance_id()
		_phase=g.phase
		_serial=deck.serial
		lane=0
		age=deck.elapsed
		paused=false
		delivered=false
	elif not paused:
		age+=deck.elapsed-_last
	_last=deck.elapsed
	if g.phase!=_phase or g.phase_done or g.down or g.mission==2:age=INF
	return age<=LIFE and deck.elapsed<2.*LIFE

func _priority(g)->bool:
	if g.cut or g.pass_cam.active or g.hide_hud or g.detach>0. or g.return_t>0. or g.duo.recall:return true
	if g.bastion.regroup or g.sigil.active or g.health<=25. or g.clearance.alert:return true
	if g.threat>0. or g.incoming or g.inbound or g.lock_warning:return true
	if g.time<g.wing_until or g.rescue.active or g.time<g.rescue.notice_end or h.relay_hud.footer(g):return true
	if g.mission==1 and (g.ridge.pulse or g.ridge.complete):return true
	if g.mission==0 and (g.air.pending or g.phase>=6):return true
	if g.message_time>0. and ("ENGAGE" in g.message or "AREA CLEAR" in g.message):return true
	if g.hero and g.hero.wear and g.hero.wear.marks and g.duo.simulation_time-g.hero.wear.marks[0].at<1.84:return true
	return false

func _can_watch(g,deck)->bool:
	var e=deck.flight
	if not e or not e.alive or e.retreat or e.offline:return false
	if deck.age<=0. or deck.age>=deck.duration or (not lane and deck.duration-deck.age<.45):return false
	if g.seat.active or _narrow or g.human or g.tracking or g.track_held>.26 or g.tracker.look>.1:return false
	if g.monitor.ready and g.monitor.card.has_area():return false
	if g.map_open or (h.ground_ui._scope._open if g.mission==1 else h.air_chart._open)>.05:return false
	if g.mission==0:return not g.verdict.cue
	return g.hit_time<=0. and (not g.ridge.chain_log or g.time-g.ridge.chain_log.front().at>=1.25)

func _edge(_g)->Rect2:
	if "edge_guide" in h and h.edge_guide.active:return h.edge_guide.area
	return Rect2()

func layout(g)->Rect2:
	var inset:=(17. if _small else 35.)*SCALE
	var top:float=126.*SCALE if g.mission==1 else maxf(83.*SCALE,h.verdict_hud.bottom)+4.*SCALE
	if g.mission==1 and h.relay_hud._shown:top+=33.*SCALE
	var ceiling:=900.*.485-(79. if _small else 106.)*SCALE
	var width:=(238. if _small else 292.)*SCALE
	var edge:=_edge(g)
	var radio:Rect2=h.radio_bounds if "radio_bounds" in h else Rect2()
	for side in [-1,1] if lane<0 else [1,-1]:
		var x:=inset if side==1 else 1600.-inset-width
		var y:=top if side==1 else (65. if _small else 76.)*SCALE
		# The radio can move from the centre to the right mid-transmission.
		# Follow its measured lower edge, never the size of a guessed subtitle.
		if side==-1 and radio.has_area() and radio.end.x>x-7.:
			y=maxf(y,radio.end.y+7.*SCALE)
		elif side==-1 and h.radio_bounds.has_area():
			for area:Rect2 in h.tags:
				if area.size.y==64. and area.size.x>=192. and area.end.x>x-7.:
					y=maxf(y,area.end.y+7.*SCALE)
		var height:=minf(ceiling-y,width*.5+26.*SCALE)
		if height<width*.34+22.*SCALE:continue
		var bounds:=Rect2(x,y,width,height)
		if edge.has_area() and edge.grow(6.).intersects(bounds):continue
		if radio.has_area() and radio.grow(6.).intersects(bounds):continue
		var taken:=false
		for rect:Rect2 in h.tags:
			# The ridge report reserves a deep margin for contact labels.
			# Its last painted text baseline is y=116, above the inset.
			if g.mission==1 and rect==Rect2(26,13,336,130):continue
			if bounds.grow(6.).intersects(rect):
				taken=true
				break
		if taken:continue
		if h.chant.visible and side==1 and bounds.end.y>900.*.485-238.*SCALE:continue
		return bounds
	return Rect2()

func _task(g)->bool:
	if g.message_time>0.:return true
	# The initial ridge planner instruction also occupies the footer.
	return g.mission==1 and g.time<6.5 and not h.host.route and not g.ridge.chain_log

func plan(g,deck)->Dictionary:
	occupied=false
	card=Rect2()
	caption=""
	if not deck or not _clock(g,deck):return {}
	occupied=true
	var busy:=_priority(g)
	paused=busy and not delivered
	if busy:return {}
	if _can_watch(g,deck):
		var box:=layout(g)
		if box.has_area():
			var image:Texture2D=deck.display(g,box)
			if image:
				card=box
				lane=1 if card.position.x<800. else -1
				if age>=.8:delivered=true
				var flight_name:String=deck.flight.name_ if deck.flight.name_ else deck.name_
				caption="CORSAIR  ×2" if not deck.port and deck.pair else flight_name
				var alpha:=smoothstep(0.,.16,deck.age)*smoothstep(0.,.23,deck.duration-deck.age)
				return {"image":image,"alpha":alpha,"progress":clampf(deck.age/deck.duration,0.,1.),"port":deck.port}
	if delivered or (deck.flight and age<.10):return {}
	if _task(g):
		paused=true
		return {}
	if age<=0.:return {}
	caption=deck.name_+"   ·   东港航母起飞" if deck.port else "CORSAIR   × 2    ·    外港航母起飞"
	return {"alpha":smoothstep(0.,.086,age)*smoothstep(0.,.2,LIFE-age)}

func _draw_card(state:Dictionary):
	var a:float=state.alpha
	var texture:Texture2D=state.image
	var w:=card.size.x/SCALE
	var height:=card.size.y/SCALE
	var picture:=Rect2(0.,26.,w,height-26.)
	place(card.position,0.,SCALE)
	h.box(0,0,w,height,Color(FRAME,.957*a))
	h.draw_texture_rect_region(texture,picture,crop(texture.get_size(),picture.size),Color(1.,1.,1.,a))
	h.box(0,0,3,26,Color(GOLD,a))
	word(11,13,"CV 07",14,Color(GOLD,a))
	h.box(61,7,1,12,Color("8ab7c7",.5*a))
	word(70,13,"东港起飞" if state.port else "外港起飞",13,Color(Color("ecfaff"),a),0,58.,false)
	word(w-10,13,caption,14,Color(GOLD,a),2,w-142.)
	for x in [7.,w-8.]:
		h.box(x,33,1,9,Color("edfcff",.69*a))
		h.box(x if x==7. else x-9.,32,10,1,Color("edfcff",.69*a))
	h.box(0,height-2,w,2,Color(FRAME,.69*a))
	h.box(0,height-2,w*state.progress,2,Color(GOLD,a))
	place()
	h.tags.append(card)
	h.chant.reserve(card)

func _draw_text(g,a:float):
	var y:=657. if g.seat.active else 900.-(46. if _small else 64.)*SCALE
	var w:=214.*SCALE
	var clear:=Color("01173200")
	var shade:=Color("011732",.78*a)
	for side in [-1.,1.]:
		var dx:float=w*side
		h.draw_polygon([Vector2(800,y-17),Vector2(800+dx,y-17),Vector2(800+dx,y+17),Vector2(800,y+17)],[shade,clear,clear,shade])
	word(800,y,caption,15 if _small else 17,Color("ffcb88",a),1,w*1.9)

func show(g):
	var viewport:=Vector2(h.get_window().size)
	var factor:=clampf(minf(viewport.x/1410.,viewport.y/850.),.58,1.74)
	_narrow=viewport.x/factor<760.
	_small=viewport.x/factor<1060. or viewport.y/factor<690.
	var state:=plan(g,g.deck_view)
	if state.has("image"):_draw_card(state)
	elif state:_draw_text(g,state.alpha)
