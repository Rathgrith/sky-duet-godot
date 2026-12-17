extends "res://hud/ink.gd"
## The debrief is read-only. Both the graph and the stills refer to the
## retained sortie, so jumping back uses the same clock as album playback.
const GRAPH:=Rect2(894,322,550,84)
const PRINT:=Rect2(149,143,655,445)
const RULE:=Color("96c1db47")
const SKY:=Color("81e6ff")
const METAL:=Color("ffda88")
const RED_INK:=Color("f33c54")
const WHITE:=Color("f3faff")
const PALE:=Color("b0cbdf")
const NIGHT:=Color("091624")
const LILAC:=Color("efb3ff")
var _run:=0
var _first:=0.
var _span:=0.
var _high:=0.
var _low:=0.
var _time:=0.
var _event:=""
var _album_index:=-1
var _tape
var _blue:GradientTexture2D
var _loss:GradientTexture2D
var _hot:GradientTexture2D
var _cuts:PackedByteArray
var _expired:=false
var _report:=[]
const TASKS:={"short":"短程演练","rush":"群山总攻 · 速攻","assault":"群山总攻 · 标准","total":"群山总攻",
	"ship":"空中堡垒","ridge":"山脊突袭","siege":"群山总攻","crown":"黑冠中队"}
var _samples:PackedVector2Array
var _pilot:PackedByteArray
var _fill:PackedVector2Array
var _jet_used:=false
var _magic_used:=false
var _back:GradientTexture2D
var _band:GradientTexture2D
var _gold:GradientTexture2D
var _cursor_time:=0.

func _gradient(start:Color,finish:Color,vertical:bool) -> GradientTexture2D:
	var tex:=GradientTexture2D.new()
	tex.width=4 if vertical else 512
	tex.height=256 if vertical else 4
	tex.gradient=Gradient.new()
	tex.gradient.colors=PackedColorArray([start,finish])
	tex.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	return tex

func _init(canvas):
	super(canvas)
	_tape=preload("res://hud/recorder.gd").new(canvas)
	_blue=_gradient(Color("29567966"),Color("376e912b"),false)
	_loss=_gradient(Color("70253955"),Color("70253900"),false)
	_hot=_gradient(Color("d72038"),Color("f44152"),false)
	_back=_gradient(Color("102a41"),Color("081323"),false)
	_band=_gradient(Color("04112300"),Color("041123f9"),true)
	_gold=_gradient(Color("b381326f"),Color("c38d2810"),false)

func _text(x:float,y:float,s:String,size:int,col:=WHITE,right:=false) -> void:
	h.txt(x,y+size*.36,s,size,col,true,2 if right else 0)

func _number(x:float,y:float,value:String,size:int,col:=WHITE,align:=0,width:=0.) -> void:
	word(x,y,value,size,col,align,width,false)

static func _clock(time:float)->String:
	return "%02d:%02d"%[floori(time/60.),floori(time)%60]

static func _caption(s:String)->String:
	if "SUMMIT CORE" in s: return "山顶金核  击破"
	if "全队返航" in s or "战果达标" in s: return "编队返航"
	return s

func _key(x:float,y:float,width:float,key:String,col:=WHITE) -> void:
	h.draw_rect(Rect2(x,y-11,width,22),Color("152a3c"))
	h.draw_rect(Rect2(x,y-11,width,22),Color(col,.66),false,1.)
	_number(x+width*.5,y,key,14,col,1,width-4.)

func _rank(letter:String) -> void:
	var tint:=Color("ff918c") if letter=="D" else METAL if letter=="S" else SKY if letter=="A" else PALE
	wash(898,191,66,48,Color(tint,.12))
	place(Vector2(845,152),0.,.535)
	line([Vector2(100,4),Vector2(158,31),Vector2(158,84),Vector2(100,145),Vector2(42,84),Vector2(42,31),Vector2(100,4)],Color(tint,.39),2.)
	path([Vector2(100,14),Vector2(150,37),Vector2(150,81),Vector2(100,133),Vector2(50,81),Vector2(50,37)],Color(tint,.12),tint,2.)
	for s in [-1.,1.]:
		for i in 2:
			var y:=52.+17.*i
			var x:=97.-16.*i
			path([Vector2(100+s*54,y),Vector2(100+s*x,y),Vector2(100+s*(x-13),y+10),Vector2(100+s*54,y+10)],tint)
	path([Vector2(82,103),Vector2(100,111),Vector2(118,103),Vector2(100,122)],tint)
	place()
	h.draw_set_transform_matrix(Transform2D(Vector2(1.,0.),Vector2(-.19,1.),Vector2(898,187)))
	_number(0,0,letter,43,tint,1)
	place()

func _summary(a,g) -> void:
	var total:int=g.score+g.bonus
	_rank(g.grade())
	_text(965,171,"总得分",14,PALE)
	var raw:=str(total)
	var digits:=raw.lpad(7,"0")
	var span:=_digits.get_string_size(raw,0,-1,39).x
	_number(1110-span,203,digits.left(digits.length()-raw.length()),39,Color("7694a9"),2)
	_number(1110,203,raw,39,WHITE,2,156.)
	for i in 3:
		var x:float=[1144.,1263.,1363.][i]
		h.box(x,162,1,63,RULE)
		_text(x+16,171,["作战用时","个人击破","最大连击"][i],14,PALE)
		_number(x+16,204,[_clock(g.time),str(g.kills),str(g.calls.peak)][i],31,WHITE)
	if not _report: return
	var data:Dictionary=a.book.report
	var tint:=METAL if data.improved else Color("b1d6ea")
	var rect:=Rect2(845,240,606,31)
	h.draw_texture_rect(_gold if data.improved else _blue,rect,false)
	h.box(845,240,2,31,tint)
	_text(858,255,_report[0],15,tint)
	_number(953,255,_report[1],16,tint,0,453.)
	_number(1437,255,"›",24,tint,2)
	if rect.has_point(h.get_local_mouse_position()): h.draw_rect(rect,PALE,false,1.)
	a.clicks.append([rect,func():a.open_archive("records")])

static func _jump(before,after) -> bool:
	var dt:float=after.t-before.t
	return dt>.55 or before.position.distance_to(after.position)>maxf(110.,maxf(before.velocity.length(),after.velocity.length())*dt*2.+26.)

func _prepare(album) -> void:
	_samples.clear()
	_fill.clear()
	_pilot.clear()
	_jet_used=false
	_magic_used=false
	_album_index=-1
	_expired=false
	_cuts.clear()
	_event=""
	_time=0.
	var history:Array=album.history
	if not history: return
	_first=history[0].t
	_span=maxf(.001,history.back().t-_first)
	var lo:=INF
	var hi:=-INF
	var speed:=-INF
	for point in history:
		lo=minf(lo,point.position.y)
		hi=maxf(hi,point.position.y)
		if point.stats[1]>speed:
			speed=point.stats[1]
			_time=point.t
		if point.human: _magic_used=true
		else: _jet_used=true
	_event="最高速度    %d km/h"%roundi(speed)
	for e in album.events:
		if e[2] and e[0]>=_first and e[0]<=_first+_span+.2:
			_time=e[0]
			_event=_caption(e[1])
	_low=maxf(0.,floorf((lo-40.)/250.)*250.)
	_high=ceilf((hi+40.)/250.)*250.
	var stride:=maxi(1,history.size()/320)
	var i:=0
	while i<history.size():
		var j:=i+1
		var bottom:=i
		var top:=i
		while j<mini(history.size(),i+stride) and history[j].human==history[i].human and not _jump(history[j-1],history[j]):
			if history[j].position.y<history[bottom].position.y: bottom=j
			if history[j].position.y>history[top].position.y: top=j
			j+=1
		var last:=-1
		for index in [i,mini(top,bottom),maxi(top,bottom),j-1]:
			if index==last: continue
			last=index
			var pt:=_project(history[index])
			_cuts.append(int(index>0 and _jump(history[index-1],history[index])))
			_samples.append(pt)
			_pilot.append(int(history[index].human))
		i=j
	for x in 551:
		var ix:int=album._index(_first+_span*x/550.)
		if ix+1<history.size() and _jump(history[ix],history[ix+1]): continue
		var pt:=_project(history[ix])
		_fill.append(Vector2(GRAPH.position.x+x,pt.y))
		_fill.append(Vector2(GRAPH.position.x+x,GRAPH.end.y))

func _project(sample) -> Vector2:
	return GRAPH.position+GRAPH.size*Vector2(clampf((sample.t-_first)/_span,0.,1.),clampf((_high-sample.position.y)/maxf(1.,_high-_low),0.,1.))

func _replay(t:float) -> void:
	var book=h.host.album
	if not book.history: return
	book.open("trace")
	if book.mode=="trace":
		book._seek(t)
		book.detail=true

func _wings(a):
	var book=a.album
	if not book.history: return
	if not a.game.initial_wings:return
	book.open("trace")
	if book.mode=="trace":book._formation()

func _graph(a) -> void:
	var book=a.album
	_text(845,297,"飞行高度",19)
	_number(933,297,"m",16,PALE)
	h.box(845,471,606,1,RULE)
	if not book.history:
		_number(1150,364,"尚无航迹记录",18,PALE,1)
		return
	var side:=1451.
	if _magic_used:
		_text(side,297,"魔理沙" if a.pilot else "灵梦",14,LILAC,true)
		side-=56.
		h.box(side-17,296,17,2,LILAC)
		side-=38.
	if _jet_used:
		_text(side,297,"战机",14,PALE,true)
		h.box(side-58,296,20,2,SKY)
	h.draw_rect(GRAPH,Color("16324964"))
	if _fill: h.draw_multiline(_fill,Color("4fc8ee2c"),1.)
	for y in [322.,405.]: h.box(894,y,550,1,RULE)
	h.draw_dashed_line(Vector2(894,364),Vector2(1444,364),RULE,1.,4.)
	for i in range(1,4):
		var x:=894.+137.5*i
		h.draw_dashed_line(Vector2(x,322),Vector2(x,406),RULE,1.,4.)
	var start:=0
	for i in range(1,_samples.size()):
		if not _cuts[i] and _pilot[i]==_pilot[start] and i!=_samples.size()-1: continue
		var stop:=i+1-_cuts[i]
		if stop-start>1: h.draw_polyline(_samples.slice(start,stop),LILAC if _pilot[start] else SKY,1.95,true)
		start=i
	_number(882,322,str(int(_high)),14,PALE,2)
	_number(882,405,str(int(_low)),14,PALE,2)
	_number(894,423,_clock(_first),14,PALE)
	_number(1450,423,_clock(_first+_span),14,PALE,2)
	_text(1090,423,"点图回放",14,PALE)
	_key(1165,423,21,"Y" if a.pad else "R",PALE)
	_text(1193,423,"关键时刻",14,PALE)
	var mouse:Vector2=h.get_local_mouse_position()
	var over:bool=GRAPH.has_point(mouse) and not a.pad
	var point=book.history[book._index(_first+_span*(mouse.x-894.)/550. if over else _time)]
	var p:=_project(point)
	var col:=WHITE if over else METAL
	if over or not _expired:
		h.bar(Vector2(p.x,322),Vector2(p.x,405),Color(col,.67),1.35)
		path([p+Vector2(0,-6),p+Vector2(6,0),p+Vector2(0,6),p+Vector2(-6,0)],col,INK,1.1)
	var roll:=roundi(-point.stats[2])
	var attitude:String=a.PARTNERS[a.pilot] if point.human else "坡度 "+("右 " if roll>0 else "左 " if roll<0 else "")+"%d°"%absi(roll)
	var label:="%d m       "%roundi(point.position.y)+attitude if over else _event
	_cursor_time=_time if _expired and not over else point.t
	_number(849,450,"◆    "+_clock(_cursor_time),16,col)
	_number(925,450,label,16,WHITE,0,524.)
	a.clicks.append([GRAPH,func():_replay(_first+_span*(h.get_local_mouse_position().x-894.)/550.)])
	if not _expired: a.clicks.append([Rect2(1084,409,201,28),func():_replay(_time)])

func _details(a,g) -> void:
	var r=g.ridge
	_text(845,499,"战斗记录",19)
	h.box(943,490,1,20,RULE)
	_text(961,499,"✦ 擦弹" if g.duo.grazes else "擦弹",16,METAL if g.duo.grazes else PALE)
	_number(1022 if g.duo.grazes else 1008,499,"%d 次"%g.duo.grazes,17,METAL if g.duo.grazes else PALE)
	_text(1176,499,"任务难度     "+a.RANKS[a.difficulty],15,PALE)
	var alive:int=g.friends.filter(func(u):return u.kind=="FALCON" and u.alive).size()
	if g.initial_wings and a.album.history:
		var rect:=Rect2(1304,483,147,34)
		h.draw_rect(rect,Color("113345aa"))
		h.draw_rect(rect,Color(SKY,.55),false,1.)
		_key(1315,500,23,"L3" if a.pad else "F",SKY)
		_number(1390,499,"编队  %d / %d  ›"%[alive,g.initial_wings],17,SKY,1)
		a.clicks.append([rect,func():_wings(a)])
	var results:Array
	if g.mission==4:
		var s=g.solstice
		results=[["碎片回收","%d / 4"%s.taken],["直接夺取","%d 枚"%s.thefts],
			["牵引中断","%d 次"%s.broken_tows],["碎片丢失","%d 枚"%s.lost],
			["打断日冕","%d 次"%s.halo.breaks],["日冕一号","击落" if s.leader and not s.leader.alive else "未击落"]]
	elif g.mission==3:
		var f=g.ferry
		results=[["撤离抵港","%d / 3"%f.escaped()],["灯塔重启","%d / 2"%f.lit],
			["阻止投射","%d 次"%f.stopped],["净化光弹","%d 次"%f.cleansed],
			["船队遇袭","%d 次"%f.dropped],["极光一号","击落" if f._ace_down() else "未击落"]]
	elif g.mission==1:
		results=[["山脊得分",str(r.points)],["目标分数",str(g.quota)],
			["核心击破","%d / %d"%[r.bases,r.sites.size()]],["拦截机击落","%d 架"%r.air_kills],
			["设施击破","%d / 16"%r.ground_kills if a.assault==2 else "%d 座"%r.ground_kills],["其中连爆","%d 座"%r.chains]]
	else:
		results=[["精英击破",str(g.ace_kills)],["破界接力","%d 次"%g.duo.links],
			["友军击破",str(g.friend_kills)],["回收灵力","%d 格"%g.duo.total_banked],
			["破防次数",str(g.guard_breaks)],["归机修复",String.num(g.duo.healed,1).trim_suffix(".0")+"%"]]
	results.append(["完成护送","%d 次"%g.escorted if g.record_mode=="air" else "—"] if g.record_mode in ["air","short"] else ["交接次数","%d 次"%g.duo.swaps])
	results.append(["剩余耐久","%d%%"%maxi(0,ceili(g.health))])
	for i in 8:
		var x:=845.+317.*(i%2)
		var y:=539.+36.*int(i/2.)
		h.box(x,y+17,288,1,RULE)
		_text(x,y,results[i][0],16,PALE)
		_number(x+288,y,results[i][1],20,WHITE,2)

func _step(delta:int) -> void:
	if not h.host.album.photos: return
	_tape.photos()
	h.host.album._pick_print(delta)
	_album_index=-2
	h.host.audio.play("move")

func _film(a,g) -> void:
	var book=a.album
	var photos:Array=book.photos
	if _tape.visible:
		_expired=false
		_tape.show(self,a)
	elif not photos:
		var scene:String="ridge" if g.mission==1 else g.record_mode if g.record_mode in ["ship","crown"] else "gold"
		h.picture(("airspace/" if scene=="gold" else "drills/")+("moon-" if a.night else "")+scene,149,143,655,369)
		h.box(149,510,655,78,NIGHT)
		h.draw_texture_rect(_band,Rect2(149,370,655,144),false)
		_text(171,542,"未保留纪念照" if a.highlights else "已关闭自动拍照",18,PALE)
		_text(784,542,"日蚀追猎" if g.mission==4 else "极夜渡航" if g.mission==3 else "群山总攻" if g.mission==1 else "云上截击",15,SKY,true)
	else:
		var idx:=clampi(book.current_print,0,photos.size()-1)
		var item:Array=photos[idx]
		var caption:=_caption(item[1])
		if _album_index!=idx:
			if _album_index!=-1 and book.history:
				_time=item[2]
				_expired=_time<(_first-.2) or _time>_first+_span+.2
				_event="该时刻已超出航迹记录" if _expired else caption
			_album_index=idx
		book._cover(h,item[0],PRINT)
		h.draw_texture_rect(_band,Rect2(149,403,655,185),false)
		h.draw_rect(PRINT,RULE,false,1.)
		h.box(161,155,131,38,Color("020c18bf"))
		h.draw_rect(Rect2(173,169,18,13),WHITE,false,1.6)
		h.draw_arc(Vector2(182,175),4.,0.,TAU,24,WHITE,1.3,true)
		h.box(178,165,8,4,WHITE)
		_number(206,174,"%02d  /  %02d"%[idx+1,photos.size()],17)
		_number(171,548,_clock(item[2]),19,METAL)
		_number(229,548,caption,21,WHITE,0,392.)
		h.draw_rect(Rect2(646,526,137,44),Color("071928bd"))
		h.draw_rect(Rect2(646,526,137,44),RULE,false,1.4)
		_key(659,548,26,"↓" if a.pad else "X")
		_text(695,548,"纪念照",16)
		h.draw_rect(Rect2(753,541,14,14),PALE,false,1.2)
		if not a.outcome and book.history:
			var back:=Rect2(644,159,144,43)
			h.draw_rect(back,Color("031427d9"))
			h.draw_rect(back,RULE,false,1.)
			_key(652,180,45 if a.pad else 30,"View" if a.pad else "P")
			_text(777,181,"回看失利",16,SKY,true)
			a.clicks.append([back,_tape.toggle])
		a.clicks.append([PRINT,func():book.open("prints")])
		var n:=mini(4,photos.size())
		var start:=clampi(idx-n/2,0,photos.size()-n)
		var width:float=(553.-(n-1)*10.)/n
		for i in n:
			var at:=i+start
			var rect:=Rect2(204.+i*(width+10.),603.,width,62.)
			book._cover(h,photos[at][0],rect)
			if at!=idx: h.draw_rect(rect,Color("020e2350"))
			h.draw_rect(rect,METAL if at==idx else RULE,false,2.4 if at==idx else 1.)
			a.clicks.append([rect,func():_step(at-idx)])
		for side in [-1,1]:
			var x:=164. if side<0 else 789.
			h.box(x-15,603,30,62,Color("162f477b"))
			line([Vector2(x-4*side,627),Vector2(x+3*side,634),Vector2(x-4*side,641)],PALE,2.)
			a.clicks.append([Rect2(x-15,603,30,62),func():_step(side)])
	if not photos and not _tape.visible:
		h.box(149,604,655,60,Color("102a41"))
		_number(476,634,"航迹已保留    ·    点此回放" if book.history else "无航迹记录",17,SKY,1)
		if book.history: a.clicks.append([Rect2(149,604,655,60),func():book.open("trace")])
	h.box(149,678,1302,1,RULE)
	var epilogue:String=g.epilogue
	if not epilogue:
		if g.mission==1 and a.outcome: epilogue=("山脊突袭" if a.assault==2 else "群山总攻")+"达标  ·  本段 %d 分"%g.ridge.points
		else: epilogue=g.reason
	if epilogue:
		_speaker(151,703,SKY)
		_number(182,703,"SKYLINE",19,SKY)
		_number(287,703,epilogue,19,PALE,0,1116.)
		a.clicks.append([Rect2(149,680,1302,44),func():a.open_archive("airwaves")])

func _speaker(x:float,y:float,tint:Color) -> void:
	place(Vector2(x,y))
	path([Vector2(0,-3),Vector2(4,-3),Vector2(10,-8),Vector2(10,8),Vector2(4,3),Vector2(0,3)],tint)
	for r in [6.,10.]: h.draw_arc(Vector2(10,0),r,-.89,.89,16,tint,1.65,true)
	place()


static func has_cp(a) -> bool:
	return not a.outcome and a.game and (a.legs.ready(a.mission) or a.game.record_mode=="air" and not a.checkpoint.is_empty())


static func has_lead(a) -> bool:
	return has_cp(a) or a.campaign.result_slot(a)>=0

static func _checkpoint(a) -> String:
	if a.legs.ready(a.mission):return a.legs.label(a.mission)
	return "01-%02d"%(a.checkpoint.get("section",a.game.phase)+1)

static func _title(a) -> String:
	var id:String=a.game.record_mode
	if id=="solstice":return "任务 04    /    日蚀追猎"
	if id=="ferry":return "任务 03    /    极夜渡航"
	if id=="air":
		return "云上截击    /    "+_checkpoint(a)+"    "+a.game.OBJECTIVE[clampi(a.game.phase,0,7)]
	if id in ["rush","assault","total"]: return "任务 02    /    "+TASKS[id]
	if id in ["ridge","ship","crown","siege"]: return TASKS[id]+"    /    专项演练"
	return "短程演练"

func _actions(a) -> void:
	var id:String=a.game.record_mode
	var third:="返回标题"
	if id in ["rush","assault","total"]: third="对地简报"
	if id in ["ridge","ship","crown","siege"]: third="选择演练"
	var cp:=has_lead(a)
	var labels:=["重新出击","航迹回放",third,"通话记录"]
	if cp: labels.push_front(a.campaign.label(a) if a.outcome else "重试检查点    "+_checkpoint(a))
	var step:=234. if cp else 302.
	var x:=149.
	var mouse:Vector2=h.get_local_mouse_position()
	for i in labels.size():
		var w:=step-10. if i else 366. if cp else 396.
		var rect:=Rect2(x,733.,w,59.)
		var on:bool=a.choice==i
		if on:
			h.draw_texture_rect(_hot,rect,false)
			h.box(x,733,4,59,PAPER)
		else:
			h.draw_rect(rect,Color("264660") if rect.has_point(mouse) and not a.pad else Color("162b3fc2"))
			h.draw_rect(rect,RULE,false,1.)
		var at:=x+w*.5
		var what:=i-int(cp)
		if what==3: _speaker(at+40,762,WHITE)
		elif what==1:
			line([Vector2(at+38,770),Vector2(at+45,769),Vector2(at+49,763),Vector2(at+44,760),Vector2(at+44,765),Vector2(at+52,764),Vector2(at+56,755)],WHITE,1.6)
			path([Vector2(at+51,757),Vector2(at+57,752),Vector2(at+58,760)],WHITE)
		_number(at-(16 if what in [1,3] else 0),763,labels[i],20,WHITE,1)
		a.clicks.append([rect,i])
		x+=w+10.
	h.box(0,828,1600,72,Color("041020bc"))
	h.box(0,828,1600,1,RULE)
	var keys:=[["LB RB" if a.pad else "Q E","换图"],["← →","选择"],["A" if a.pad else "Enter","确认"],["B" if a.pad else "Esc","返回"]]
	if _tape.visible: keys.append(["LT RT" if a.pad else "[  ]","逐帧"])
	for i in keys.size():
		var left:=149.+115.*i
		_key(left,864,55.,keys[i][0],PALE)
		_text(left+65,864,keys[i][1],14)
	h.box(961,838,204,49,Color("283340"))
	h.draw_rect(Rect2(961,838,204,49),Color(METAL,.45),false,1.)
	line([Vector2(978,853),Vector2(999,853),Vector2(988.5,871),Vector2(978,853)],METAL,1.4)
	h.box(979,857,19,1.4,METAL)
	_number(988,866,"★",17,METAL,1)
	_text(1013,862,"飞行档案",19,METAL)
	_key(1115,862,30,"R3" if a.pad else "G",METAL)
	a.clicks.append([Rect2(961,838,204,49),func():a.open_archive("records")])
	_number(1190,865,"S K Y   D U E T      /      D E M O",12,PALE)
	_key(1360,863,33,"X" if a.pad else "V",SKY)
	a.clicks.append([Rect2(1350,841,52,45),func():a.open_archive("airwaves")])
	for i in 4:
		var p:=Vector2(1432,864)
		line([p+Vector2(-3,-9).rotated(i*PI*.5),p+Vector2(-9,-9).rotated(i*PI*.5),p+Vector2(-9,-3).rotated(i*PI*.5)],WHITE,1.4)
	a.clicks.append([Rect2(1414,844,39,40),a.fullscreen])

func _input_panel(a,event:InputEvent) -> void:
	if _tape and not a.outcome and a.album.history: _tape.input(event)
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("yaw_left"): _step(-1)
	elif event.is_action_pressed("yaw_right"): _step(1)
	elif event.is_action_pressed("lesson_restart") and not _expired: _replay(_time)
	elif event.is_action_pressed("start_brief") or event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_STICK: _wings(a)

func close() -> void:
	_tape.close()

func show(a) -> void:
	var g=a.game
	if _run!=g.get_instance_id():
		_run=g.get_instance_id()
		_prepare(a.album)
		_tape.prepare(a)
		_report=a.book.ribbon() if a.book.report else []
	var tint:=SKY if a.outcome else Color("ff908b")
	h.draw_texture_rect(_back,Rect2(0,0,1600,900),false)
	wash(245,336,904,657,Color("14437064"))
	h.draw_texture_rect(_band,Rect2(0,178,1600,725),false,Color(1,1,1,.7))
	_number(149,43,"M I S S I O N   C O M P L E T E" if a.outcome else "M I S S I O N   F A I L E D",14,tint)
	_text(149,82,"任务完成" if a.outcome else "任务失败",45)
	var chapter:int=a.campaign.result_slot(a)
	if chapter>=0:
		var c=a.campaign
		var hit:bool=c.current>=c.GOALS[chapter]
		var medal:Color=METAL if hit else PALE
		var line:String=("★   " if hit else "☆   ")+c.UNIT[chapter]+"    %d / %d"%[c.current,c.LIMITS[chapter]]
		h.box(383,63,2,37,medal)
		_number(404,82,line,19,medal,0,292.)
	if not a.outcome and _tape.cause:
		h.draw_texture_rect(_loss,Rect2(378,65,218,36),false)
		h.box(378,65,2,36,tint)
		_number(397,83,_tape.cause,20,Color("ffb9b0"),0,334.)
	_text(1156,49,_title(a),15,PALE,true)
	_text(980 if a.pilot else 1005,87,a.PLANES[a.plane],25,WHITE,true)
	_number(1003 if a.pilot else 1028,87,"×",25,METAL if a.pilot else RED_INK,1)
	_text(1156,87,a.PARTNERS[a.pilot],25,WHITE,true)
	h.emblem(1182,73,118)
	h.box(1334,36,1,72,RULE)
	_text(1449,73,"←  返回",17,PALE,true)
	a.clicks.append([Rect2(1350,32,104,77),a.back])
	h.box(149,125,1302,1,RULE)
	h.box(149,124,93,2,tint)
	h.box(845,143,606,1,RULE)
	_summary(a,g)
	_film(a,g)
	_graph(a)
	_details(a,g)
	_actions(a)
