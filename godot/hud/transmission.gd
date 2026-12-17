extends "res://hud/ink.gd"
## Resolve the voice lane before placing contacts. The same reservation is
## used by the escort, the radio, the two auxiliary cameras and the radar.
const Catalog=preload("res://airwaves/catalog.gd")
const K:=900./850.
const W:=433.
const LABEL:=17
const LINE:=23
const CHANNEL:=19
const EXTRA:=28.
const SKY:=Color("a5eeff")
var lane:=Rect2()
var layout:Dictionary={}
var panel:=false
var _side:=false
var _call:=""
var _age:=-1.
var _sortie:=-1
var _shade:GradientTexture2D
var _demo:Dictionary={}
var uses_face:=false
var short_lead:=false
var overlap:=false
var reply:Dictionary={}
var _brief:=""

static func wrap_caption(text:String,cols:int)->PackedStringArray:
	var rows:=PackedStringArray()
	for input:String in text.split("\n",false):
		var rest:=input
		while rest.length()>cols:
			var split:=cols
			if rest.length()-cols<4:
				split=ceili(rest.length()*.5)
				for i in range(3,cols-3):
					if rest[i] in "，。？！":
						split=i+1
						break
			var limit:=maxi(rest.length()-cols if rest.length()<=cols*2 else 0,split-4)
			while split>limit and (rest[split] in "，。、？！：；”」』）…" or rest[split-1] in "（「『“"):
				split-=1
			rows.append(rest.left(split))
			rest=rest.substr(split)
		if rest:rows.append(rest)
	return rows

func compose(key:String,text:String,fallback:String,station:String="",cabin:=false)->Dictionary:
	var actor:String=Catalog.VOICE.get(key,station)
	var data:Dictionary=Catalog.CREW.get(actor,{})
	var name_:String=data.get("call",fallback.replace("  /  "," "))
	var ink:=Color(data.get("ink","#89f5ff"))
	var rows:=wrap_caption(text,floori((W-59.)/LABEL))
	var lines:=PackedStringArray()
	var height:=36.+rows.size()*LINE
	var pixels:=0.
	for i in rows.size():
		var row:=rows[i] if cabin else ("«  " if i==0 else "")+rows[i]+("  »" if i==rows.size()-1 else "")
		lines.append(row)
		pixels=maxf(pixels,h.heavy.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,LABEL).x)
	var span:=_digits.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,CHANNEL).x
	var side:=minf(89.,height+17.)
	var room:=W-side-22.
	var stretch:=minf(1.,room/maxf(1.,pixels))
	var fit:bool=not cabin and not data.is_empty() and height<=94. and stretch>=.9 and span+44.<=room
	var body:=minf(room,maxf(183.,maxf(pixels*stretch,span+59.)))
	return {"key":key,"text":text,"station":actor,"title":name_,"ink":ink,"data":data,
		"lines":lines,"height":height,"side":side,"fit":fit,"span":span,
		"body":body,"size":roundi(stretch*LABEL),"left":(W-side-body-22.)*.5}

func _brief_key(sound)->String:
	if sound.shout_time<=0. or not sound.shout_key or not sound.lines.has(sound.shout_key):return ""
	return sound.shout_key

# Measure only when the short clip changes. Keep the entire sentence on
# one line, allowing the longest recorded calls to use the full lane.
func _compact(key:String,record:Array)->Dictionary:
	var actor:String=Catalog.VOICE.get(key,record[0])
	var data:Dictionary=Catalog.CREW.get(actor,{})
	var title:String=data.get("call",actor.to_upper())
	var text:String=record[1].replace("\n"," ")
	var span:=minf(106.,_digits.get_string_size(title,0,-1,16).x)
	var font:=16
	var pixels:float=h.heavy.get_string_size(text,0,-1,font).x
	while pixels+span+36.>W and font>12:
		font-=1
		pixels=h.heavy.get_string_size(text,0,-1,font).x
	var width:=minf(W,pixels+span+36.)
	return {"key":key,"station":actor,"title":title,"text":text,"size":font,
		"ink":Color(data.get("ink","#89f5ff")),"width":width,"span":span}

func _paint_reply(sound):
	var left:float=sound.shout_time
	var age:float=sound.lines[_brief][3]-left
	var fade:=smoothstep(0.,.06,age)*smoothstep(0.,.10,left)
	var x:float=(W-reply.width)*.5
	var y:float=layout.height+EXTRA*.5
	var ink:Color=reply.ink*Color(1,1,1,fade)
	h.box(x,y-12.,reply.width,24.,Color("021429bf")*Color(1,1,1,fade))
	word(x+10.,y,reply.title,16,ink,0,reply.span)
	var divider:float=x+reply.span+18.
	h.box(divider,y-7.,1.6,14.,ink)
	_text(divider+8.,y,reply.text,reply.size,Color(PAPER,fade),reply.width-reply.span-32.,false)

func reset():
	lane=Rect2()
	uses_face=false
	overlap=false
	h.radio_bounds=lane

func prepare(g,seat:bool,regroup:=false):
	reset()
	var sound=h.host.audio
	# A short call borrows the full panel unless scheduled speech is using
	# it. Both clocks remain owned by Sound, even during a handoff.
	if g.mission==2:return
	var brief:=_brief_key(sound)
	if not sound.words and not brief:
		short_lead=false
		_brief=""
		_call=""
		return
	var solo:bool=not sound.words
	var key:String=brief if solo else sound.current
	var record:Array=sound.lines.get(key,[])
	var text:String=record[1] if solo else sound.words
	var left:float=sound.shout_time if solo else sound.talk_time
	var age:float=record[3]-left if record else 1.
	var fresh:bool=g.get_instance_id()!=_sortie or key!=_call or solo!=short_lead or age<_age-.003
	if fresh or seat!=panel or layout.get("text","")!=text:
		_call=key
		_sortie=g.get_instance_id()
		panel=seat
		if fresh:_side=false
		var station:String=record[0] if record else ""
		var speaker:String=sound.CALLS.get(station,"") if solo else sound.speaker
		layout=compose(key,text,speaker,station,seat)
	_age=age
	short_lead=solo
	_brief=brief
	if not solo and brief:
		if brief!=reply.get("key",""):reply=_compact(brief,sound.lines[brief])
		overlap=reply.station!=layout.station
	var size:=Vector2(W,layout.height+(EXTRA if overlap else .0))*K
	var start:float=(26. if seat and g.seat.glance.length()<.04 else 70. if g.boss and g.boss.alive else 64.)*K
	var center:=Vector2(800.-size.x*.5,start)
	var obstacle:=Rect2()
	var conflict:=false
	if not regroup and g.target and g.target.alive:
		var guide=h.edge_guide
		var pos:Vector2=guide.point if guide.active else guide.projected
		var r:float=34.*K if guide.active else guide.radius
		conflict=absf(pos.x-800.)<size.x*.5+maxf(116.*K,r+16.*K) and pos.y-r-58.*K<start+size.y+16.*K
		var half:=Vector2(maxf(97.*K,r)+7.*K,r+46.*K)
		obstacle=Rect2(pos-half,half*2.)
	# Once a target pushes a transmission aside it stays there until
	# another recording begins. The subtitle never alternates every frame.
	var headline:bool=g.message_time>0. and (not seat or not "ENGAGE" in g.message)
	var busy:bool=regroup or g.bastion.regroup or g.health<=25. or g.sigil.active or g.recovery>0. or headline
	if g.mission==1:busy=busy or g.ridge.pulse
	if g.mission in [3,4] and g.boss and g.boss.alive:busy=true
	if g.mission==0:busy=busy or g.air.rivals.live or g.phase==6 or g.boss and g.boss.alive
	if seat and g.seat.glance.length()>.04:busy=true
	if busy or conflict:_side=true
	lane=Rect2(center,size)
	if seat and g.seat.panel>.88:
		lane.position.y=900.-24.*K-size.y
	elif _side:
		lane.position.x=1600.-size.x-30.*K
		if h.host.hud_shake:lane.position.x+=17.*K*(1.-smoothstep(0.,.22,age))
		lane.position.y=maxf(start,70.)
		if lane.intersects(obstacle):
			var above:=obstacle.position.y-size.y
			lane.position.y=above if above>=maxf(start,70.) else obstacle.end.y
			if not seat and lane.end.y>900.*.485-95.*K and lane.position.y<900.*.485+91.*K:
				lane.position.x=1600.-clampf(1600.*.093,91.*K,143.*K)-68.*K-size.x
				if lane.intersects(obstacle):
					lane.position=Vector2(197.,631.-size.y)
	h.radio_bounds=lane
	reserve()

func reserve():
	if lane.has_area() and not h.tags.has(lane):h.tags.append(lane)

func _plate():
	if _shade:return
	_shade=GradientTexture2D.new()
	_shade.width=256
	_shade.height=4
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.41,.86,1.])
	ramp.colors=PackedColorArray([Color("021126d9"),Color("031427a2"),Color("03142772"),Color("06162800")])
	_shade.gradient=ramp

func _text(x:float,y:float,caption:String,height:int,normal:Color,room:float,middle:bool):
	var at:=Vector2(x,y+height*.351)
	var span:float=h.heavy.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	var scale:=minf(1.,room/maxf(1.,span))
	var pixels:=maxi(12,floori(height*scale+.001))
	if middle:at.x-=.5*h.heavy.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	h.draw_string_outline(h.heavy,at,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,3,Color("001429c4")*Color(1,1,1,normal.a))
	h.draw_string(h.heavy,at,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,normal)

func _paint(p:Dictionary,tile:Texture2D,cabin:bool,fade:float,read:float,signal_:bool,secondary:=false):
	var alpha:=Color(1,1,1,fade)
	var tint:Color=p.ink*alpha
	var height:float=p.height
	if not tile or cabin:
		var color:Color=Color("ff9586") if p.data.get("group","")=="enemy" else p.ink if p.data.get("group","")=="pilot" and not cabin else SKY
		color*=alpha
		if not cabin:
			wash(W*.5,height*.5,W*.72,height*.86,Color("0012248c")*alpha)
			for s in [-1.,1.]:
				var start:=Vector2(W*.5+s*(p.span*.545+9.),16.)
				var width:=minf(51.,W*.5-p.span*.545-10.)
				if width>9.:
					h.bar(start,start+Vector2(s*width,0),Color(color,fade*.52),1.18)
					h.bar(start,start+Vector2(s*width*read,0),color,1.9)
		word(W*.5,16,p.title,15 if cabin else 21,color,1,W-28.)
		for i in p.lines.size():
			_text(W*.5,16.+(1+i)*LINE+(0. if cabin else 3.),p.lines[i],LABEL,PAPER*alpha,W-8.,true)
		return
	_plate()
	var left:float=p.left
	var side:float=p.side
	var dx:=left+side+11.
	var width:float=side+p.body+22.
	var box:=PackedVector2Array([Vector2(left+4,0),Vector2(left+width,0),Vector2(left+width-8,height),Vector2(left,height)])
	h.draw_polygon(box,PackedColorArray([alpha]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),_shade)
	var border:=[Vector2(9,1),Vector2(side,1),Vector2(side-9,height-1),Vector2(0,height-1)]
	var coords:=PackedVector2Array()
	for i in border.size():
		var uv:Vector2=(border[i]+Vector2(0,(side-height)*.46))/side
		if "tile" in p.data:
			var n:int=p.data.tile
			uv=(Vector2(n%2,n>>1)+Vector2(.019,.019)+uv*.962)*.5
		coords.append(uv)
		border[i].x+=left
	h.draw_polygon(border,PackedColorArray([alpha]),coords,tile)
	line(border+[border[0]],Color(tint,fade*.64),1.1)
	line([Vector2(left+26,1),border[0],Vector2(left+7,14)],tint,2.1)
	h.bar(Vector2(left+side+4,1),Vector2(left+side-5,height-1),tint,1.7)
	var start:float=dx+p.span+9.
	var span:=maxf(19.,p.body-p.span-10.)
	h.box(start,15,span,1.3,Color(tint,fade*.31))
	h.box(start,15,span*read,1.3,Color(tint,fade*.68))
	if signal_:
		var w:=minf(55.,span)/12.
		for i in 12:
			var energy:=clampf(h.host.audio.signal_bin(i,secondary)*9.1,.75,7.5)
			h.box(start+i*w,16.-energy,maxf(1.4,w*.55),energy*2.,tint)
	word(dx,16,p.title,CHANNEL,tint)
	for i in p.lines.size():
		_text(dx-3.,19.+(1+i)*LINE,p.lines[i],p.size,PAPER*alpha,p.body+2.,false)

func show(g,owner_,regroup:bool):
	var a=h.host.audio
	var brief:=_brief_key(a)
	if not a.words and not brief:return
	if not lane.has_area() or _sortie!=g.get_instance_id() or _brief!=brief or _call!=(a.current if a.words else brief):
		prepare(g,false,regroup)
	if not lane.has_area():return
	reserve()
	var tile:Texture2D
	if not panel and h.host.radio_face!=2 and layout.fit:
		if layout.data.has("pilot"):tile=owner_.portrait(g,layout.data.pilot)
		elif not layout.data.has("tile"):tile=h.host.waves.portrait(layout.station)
		else:tile=h.FACES
	uses_face=tile!=null
	var clip:Array=a.lines.get(_call,[])
	var progress:=clampf(_age/maxf(.001,clip[3]),0.,1.) if clip else 1.
	var remaining:float=a.shout_time if short_lead else a.caption_time
	var fade:=smoothstep(0.,.1,_age)*smoothstep(0.,.17,remaining) if clip else 1.
	place(lane.position,0.,K)
	_paint(layout,tile,panel,fade,progress,not panel and h.host.hud_shake and (short_lead or a.talk_time>0.),short_lead)
	if overlap:_paint_reply(a)
	place()

# Settings only samples the archived voice data. Leave the paused game
# and its radio playhead untouched, including when previewing another mode.
func example(a):
	var key:="echoM" if a.pilot else "echoR"
	var line_:Array=a.audio.lines[key]
	if _demo.get("key")!=key:_demo=compose(key,line_[1],"",line_[0])
	var entry:={"key":key,"info":_demo.data,"duration":line_[3],"start":line_[2]}
	var t:=.13+fposmod(a.page_time,entry.duration-.07) if a.radio_face==0 else .92
	var camera=a.waves.camera
	var tile:Texture2D
	if a.radio_face==0:
		camera.pose(a,entry,t,true)
		tile=camera.view.get_texture()
	elif a.radio_face==1:tile=a.waves.portrait(key)
	h.box(754,320,713,220,Color("03162abd"))
	h.box(754,320,713,2,MINT)
	h.txt(781,364,"无线电头像     /     "+["动态特写","静态立绘","仅字幕"][a.radio_face],22,PAPER,true)
	place(Vector2(780,392),0.,1.52)
	_paint(_demo,tile,false,1.,clampf(t/entry.duration,0.,1.),false)
	place()
	h.txt(765,584,["通话时拉近搭档立绘。","显示说话人的固定头像。","隐藏头像，保留呼号、字幕和配音。"][a.radio_face],21,PAPER,true)
	h.txt(765,628,"静音预览     ·     "+("十字键左右切换" if a.pad else "按 ← / → 切换"),17,FAINT,true)
