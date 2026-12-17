extends "res://hud/ink.gd"
## Full-bleed stills from each environment. This page never owns a live sortie.
const HEAD=["CLOUD INTERCEPT","VALLEY OFFENSIVE","POLAR CROSSING","ECLIPSE RUN","RETURN FLIGHT"]
const COPY=[
	["不明机群越过海岸，三次呼叫无应答。","拦截来机，掩护侦察机和运输队。击落空中要塞与黑冠。"],
	["山谷四处据点封锁了运输航线。","炸毁核心引发连爆，任务分达标即可撤离。"],
	["三艘撤离船须在天亮前穿过北方海峡。","点亮两座灯塔，击落极光一号。至少护送两艘进港。"],
	["四架日鸟携太阳碎片逃往沙海。","夺回三枚碎片，穿过日轮门击落日冕。第四枚可破防。"]]
var side=GradientTexture2D.new()
var floor_tint=GradientTexture2D.new()
var shown:=-1
var image:Texture2D
var previous:Texture2D
var switched:=0.

func _init(canvas):
	super(canvas)
	for tex in [side,floor_tint]:
		tex.width=256
		tex.height=256
		tex.fill_from=Vector2.ZERO
		tex.fill_to=Vector2.RIGHT if tex==side else Vector2.DOWN
		tex.gradient=Gradient.new()
		tex.gradient.offsets=PackedFloat32Array([0.,.31,.68,1.])
	side.gradient.colors=PackedColorArray([Color("041021f8"),Color("041021c9"),Color("04102127"),Color("04102100")])
	floor_tint.gradient.colors=PackedColorArray([Color("0410213e"),Color("04102104"),Color("041021a8"),Color("041021fa")])

func _photo(a):
	if shown!=a.choice:
		previous=image
		shown=a.choice
		image=load("res://campaign/0%d.webp"%(shown+1))
		switched=a.clock
	var t:=smoothstep(0.,.38,a.clock-switched)
	var drift:=minf(22.,(a.clock-switched)*1.35)
	var full:=Rect2(0,0,1600,900)
	if previous and t<1.:h.draw_texture_rect(previous,full,false)
	else:
		previous=null
		t=1.
	h.draw_texture_rect(image,full.grow_individual(drift,drift*.5625,drift,drift*.5625),false,Color(1,1,1,t))
	h.draw_texture_rect(floor_tint,full,false)
	h.draw_texture_rect(side,full,false)

func _pick(a,i:int):
	if i==a.choice:a.activate()
	else:
		a.choice=i
		a.audio.play("move")

func _index(a,c):
	var cleared:int=c.cleared()
	h.accent(101,111,"SKY DUET     /     CAMPAIGN",ICE)
	h.txt(99,188,"四关战役",53,PAPER,true)
	word(462,169,"%02d     /     04"%cleared,23,AMBER,2)
	for i in 4:
		h.box(103+i*91,225,84,4,ICE if c.rows[i] else Color("a9cbea45"))
	for i in a.count():
		var on:bool=a.choice==i
		var y:float=283.+89.*i
		var r:=Rect2(99,y,372,73)
		var color:Color=INK if on else PAPER
		if on:
			h.box(91,y,4,73,AMBER)
			h.draw_rect(r,PAPER)
		else:
			if not a.pad and r.has_point(h.get_local_mouse_position()):h.draw_rect(r,Color("d6e8ff1f"))
			h.box(r.position.x,y+73,r.size.x,1,Color("bdd8ed46"))
		h.txt(123,y+44,"0%d"%(i+1) if i<4 else "EX",18,color if on else FAINT,true)
		h.txt(179,y+46,a.MISSIONS[c.ORDER[i]] if i<4 else "全队返航",25,color,true)
		if i<4 and c.rows[i]:
			var gold:bool=c.medals[i]>=c.GOALS[i]
			h.txt(447,y+46,("★   " if gold else "")+c.rows[i].grade,22,INK if on else AMBER if gold else ICE,true,2)
		a.clicks.append([r,_pick.bind(a,i)])

func _mission(a,c):
	var i:int=a.choice
	h.accent(612,431,"0%d     /     %s"%[i+1,HEAD[i]],AMBER)
	h.txt(606,512,a.MISSIONS[c.ORDER[i]],58,PAPER,true)
	for j in 2:h.txt(612,569+38*j,COPY[i][j],23,PAPER,j==1)
	var hit:bool=c.medals[i]>=c.GOALS[i]
	var extra:String=("★   已达成" if hit else "☆   额外目标")+"     "+c.TASK[i]
	if c.medals[i]>=0:extra+="     ·     最佳  %d / %d"%[c.medals[i],c.LIMITS[i]]
	h.txt(612,665,extra,20,AMBER if hit else ICE,true)
	if c.rows[i]:
		var row:Dictionary=c.rows[i]
		var line:String="最高分    %07d      /      %s     ×     %s      /      %s"%[row.score,a.PLANES[row.plane],a.PARTNERS[row.pilot],a.RANKS[row.difficulty]]
		h.txt(612,703 if c.resume_available(a) else 749,line,18,FAINT)

func _return(a,c):
	var total:=0
	var stars:=0
	for i in 4:
		total+=int(c.rows[i].score)
		stars+=int(c.medals[i]>=c.GOALS[i])
	h.accent(612,411,"CAMPAIGN COMPLETE     /     ALL STARS" if stars==4 else "CAMPAIGN COMPLETE     /     04",AMBER)
	h.txt(608,490,"全队返航",56,PAPER,true)
	var home:="三艘撤离船都靠岸了。码头上的人想知道你们什么时候到。" if c.medals[2]==3 else "最后一班撤离船已经靠岸。今晚的空域交给下一班。"
	h.txt(612,549,"AWACS    /    "+home,21,PAPER,true)
	var banter:="那就通知食堂，咖喱要留两份。上次他们连锅都洗了。" if a.pilot==0 else "给他们个准信吧。赶在灵梦把咖喱吃光之前！"
	h.txt(612,590,("REIMU" if a.pilot==0 else "MARISA")+"    /    "+banter,21,PAPER,true)
	h.txt(612,658,"各关最高分合计     %08d        /        额外目标    %d / 4"%[total,stars],23,AMBER,true)
	h.txt(612,749,"原曲    ZUN     /     上海アリス幻樂団       ·       MIDI 编谱    りょーや",17,FAINT)

func _resume(a,c,slot:int):
	var saved:Dictionary=a.checkpoint if slot==0 else a.legs.records[slot]
	var flight:Dictionary=saved if slot==0 else saved.get("flight",{})
	var frame:=clampi(flight.get("plane",a.plane),0,a.PLANES.size()-1)
	var partner:=clampi(flight.get("pilot",a.pilot),0,a.PARTNERS.size()-1)
	var rank:=clampi(flight.get("difficulty",a.difficulty),0,a.RANKS.size()-1)
	var mode=saved.get("special",a.sp_for(frame))
	var loadout:String=a.Rack.title(mode,frame) if mode is int and a.Rack.compatible(frame,mode) else a.sp_name(frame)
	var elapsed:=floori(flight.get("time",.0))
	h.txt(612,748,"%s   ×   %s      /      %s"%[a.PLANES[frame],a.PARTNERS[partner],loadout],19,PAPER,true)
	h.txt(612,779,"%02d:%02d      耐久 %d%%      %s"%[floori(elapsed/60.),elapsed%60,ceili(flight.get("hp",100.)),a.RANKS[rank]],18,ICE)
	var r:=Rect2(1036,726,196,63)
	var hover:bool=not a.pad and r.has_point(h.get_local_mouse_position())
	h.draw_rect(r,PAPER if hover else Color("0b2339cf"))
	if not hover:h.draw_rect(r,Color("9cc9ea92"),false,1.)
	h.txt(1134,766,("X" if a.pad else "R")+"    重新简报",21,INK if hover else PAPER,true,1)
	a.clicks.append([r,c.request_brief.bind(a)])

func show(a):
	var c=a.campaign
	_photo(a)
	h.shadowed=true
	_index(a,c)
	if a.choice==4:_return(a,c)
	else:_mission(a,c)
	h.shadowed=false
	var slot:int=a.campaign.ORDER[a.choice] if a.choice<4 else -1
	var cp:bool=a.choice==0 and not a.checkpoint.is_empty()
	var text:String="返回标题" if a.choice==4 else "继续检查点  "+a.legs.label(slot) if a.legs.records.has(slot) else "继续检查点  01-%02d"%(int(a.checkpoint.section)+1) if cp else "查看简报"
	var resume:bool=c.resume_available(a)
	if resume:_resume(a,c,slot)
	var rect:=Rect2(1250,726 if resume else 707,245,63)
	var hovered:bool=not a.pad and rect.has_point(h.get_local_mouse_position())
	h.draw_rect(rect,PAPER if hovered else AMBER)
	h.txt(1372,rect.position.y+40,text+"    ›",21,INK,true,1)
	a.clicks.append([rect,a.activate])
	h.box(99,817,1397,1,Color("b0cada65"))
	h.txt(102,863,"十字键  选择       A  确认       B  返回" if a.pad else "方向键  选择       Enter  确认       Esc  返回",18,FAINT,true)
	h.txt(1494,863,"已记录通关进度" if a.book.saved and c.cleared() else "任选章节出击" if a.book.saved else "未能写入存档",17,FAINT if a.book.saved else RED,true,2)
	a.clicks.append([Rect2(328,828,133,62),a.back])
