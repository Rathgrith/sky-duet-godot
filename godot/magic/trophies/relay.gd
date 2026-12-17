extends RefCounted
## One controller per sortie. Earn the card with the actual counter event,
## then defeat the same ace. Neither a trial loan nor a replay writes progress.
const Atlas=preload("res://magic/trophies/atlas.gd")
var selected:=-1
var sample:=false
var duel:=-1
var marked
var won:=-1
var power
var cooldown:=0.
var uses:=0
var total:=0
var amplified:=false
var ended:=0.
var interrupted:=false
var held_time:=0.
var earned_age:=0.
var intro:=false
var toast:=0.
var cue:=""

func begin(g):
	var a=g.host
	var loan:int=a.cards.loan if a.intel.flight.active else -1
	sample=loan>=0
	selected=loan if sample else a.cards.equipped
	if a.training or g.mission==2 or g.record_mode=="short":selected=-1
	if a.intel.flight.active:duel=Atlas.ID.find(a.intel.flight.key)
	if sample:g.duo.sync=100.
	if selected<0:return
	power=load("res://magic/trophies/"+Atlas.FILES[selected]+".gd").new()
	g.add_child(power)

func mark(g,u,slot:int):
	if sample or won>=0 or marked or not u or not u.alive or u.retreat:return
	if g.down or g.mission!=Atlas.CHAPTER[slot] or g.host.cards.owns(slot):return
	if g.host.intel.flight.active and duel!=slot:return
	marked=u
	cue="反制成功    /    击落"+Atlas.OWNER[slot]+"夺取符卡"
	toast=3.1
	g.sound.play("ok",-10.,1.21)
	if not g.sound.words and not g.sound.spoken:g.calls.once(g,"sealMark"+g.host.partner())

func defeat(g,u,own:bool):
	if sample or not marked or marked!=u or not own or g.down or u.retreat:return
	var slot:=Atlas.CHAPTER.find(g.mission)
	if slot<0 or g.host.cards.owns(slot):return
	won=slot
	g.host.cards.earn(g.host,slot)
	cue="符卡取得    /    "+Atlas.OWNER[slot]+"「"+Atlas.LABEL[slot]+"」"
	toast=4.5
	g.sound.play("ok",-6.,1.42)
	if not g.host.intel.flight.active:g.calls.once(g,"sealEarn")

func stop():
	if power and power.live:
		interrupted=true
		power.clear()

func lesson(pad:bool,detached:bool)->String:
	var button:="十字键右" if pad else "G"
	if not uses:
		if not detached:return ("X" if pad else "V")+" 切换搭档"
		return ["按住 %s 标记，金冠亮时松开","按住 %s 追踪，金环合拢时松开","按住 %s 横移，展扇后松开","轻按 %s，斜冲穿过青镜"][selected]%button
	if interrupted and not total:return "出招中断，等招式完成再归机"
	if amplified:return ["金冠增幅","合环增幅","扇面全开","穿镜增幅"][selected]
	if not power.live:return "命中 %d"%total
	return Atlas.TAG[selected]

func coaching(pad:bool)->String:
	if not uses:return lesson(pad,true)
	if interrupted and not total:return "施法中断。避开来袭火力，等招式结束再归机。"
	if amplified:
		if not total:return "增幅成功。下次等敌机转弯结束再出招。"
		return ["金冠增幅成功。下次也可以短按，集中六羽攻击一架。","合环增幅成功。对地时也可以把落点移到敌群中央。","折扇全开。试着在横移时升降，改变斩击角度。","穿镜成功。下次可提前转向，抢占目标的侧面。"][selected]
	match selected:
		0:return "松得早了。等金冠亮起，听到提示音再松开。" if held_time<power.GOLD_START else "错过金冠。听到提示音就松开。"
		1:return "雷环还没合拢。等到金环亮起再松开。" if held_time<power.WINDOW else "蓄力太久。金环亮起就松开。"
		2:return "展扇还不够。按住出招键，同时"+("横推左摇杆。" if pad else "按 A 或 D 横移。")
		3:return "没穿过青镜。出招后立即按住 "+("RT" if pad else "Shift")+" 向提示方向斜冲。"
	return ""

func review()->String:
	if not uses:return "还没有出招"
	if interrupted and total==0:return "出招被打断"
	match selected:
		0:return ("金冠增幅" if amplified else "普通齐射")+"    /    命中 %d 枚金羽"%total
		1:return ("金环落雷" if amplified else "普通落雷")+"    /    命中 %d 个目标"%total
		2:return ("扇面全开" if amplified else "折扇斩击")+"    /    命中 %d 次"%total
		3:return ("穿镜增幅" if amplified else "交叉聚光")+"    /    命中 %d 束"%total
	return ""

func _cast(g):
	if not power:
		g.announced("敌机演练    /    选择王牌符卡",1.3)
		return
	if power.live:return
	if cooldown>0.:
		g.announced("符卡恢复    %.1f s"%cooldown,.8)
		return
	if g.double>0. or g.flash>0. or g.detach>0. or g.return_t>0.:
		g.announced("动作结束后可释放",.8)
		return
	if g.duo.sync<Atlas.PRICE:
		g.announced("同步不足    %d / %d"%[g.duo.sync,Atlas.PRICE],.92)
		return
	if not power.begin(g):return
	g.duo.sync-=Atlas.PRICE
	cooldown=9.
	uses+=1
	total=0
	interrupted=false
	held_time=0.
	amplified=false
	var line:String=Atlas.KEY[selected]+g.host.partner()
	if sample:g.sound.say(line,true)
	elif not g.sound.words and not g.sound.spoken:g.sound.say(line)
	elif not g.sound.shout_key:g.sound.voice(line)

func advance(g,dt:float):
	if sample and g.human and g.message.begins_with("试用"):g.message_time=0.
	if not intro and duel<0 and not g.cut and not g.down and not g.host.training and g.foreshadow.shown.has(g.mission):
		intro=true
		var slot:=Atlas.CHAPTER.find(g.mission)
		if slot>=0 and not marked and not g.host.cards.owns(slot):
			cue="夺取    /    "+Atlas.STEAL[slot]
			toast=4.1
	toast=maxf(0.,toast-dt)
	cooldown=maxf(0.,cooldown-dt)
	if g.cut or g.down or g.phase_done or not g.human or g.duo.recall or g.return_t>0.:
		stop()
		return
	if Input.is_action_just_pressed("sp") and not Input.is_action_pressed("standard"):_cast(g)
	if not power or not power.live:return
	var held:=Input.is_action_pressed("sp")
	if sample and held and (selected==0 and power.launch<0. or selected==1 and not power.released):held_time+=dt
	power.advance(g,dt,held)
	total=maxi(total,power.hits)
	match selected:
		0:amplified=amplified or power.gold
		1:amplified=amplified or power.perfect
		2:amplified=amplified or power.power>=.999
		3:amplified=amplified or power.reflected
	if g.cut or g.down or not g.human or g.duo.recall:
		stop()
	elif power.live:power.render(g)

func hud(h,g):
	if won>=0 and duel<0 and g.host.page=="play" and not g.hide_hud and not g.map_open and earned_age<4.5:
		g.host.cards.award(h,won,Vector2(1380.,368.),earned_age,.74)
	if g.cut or g.down or g.map_open or g.hide_hud or g.mission==2:return
	if duel>=0:
		var info:=""
		if sample:info="试用    /    "+lesson(g.host.pad,g.human)
		elif not g.host.cards.owns(duel):
			info="反制成功   /   击落"+Atlas.OWNER[duel] if marked else "夺取   /   "+Atlas.STEAL[duel]
		if info:
			var y:=141. if g.mission in [3,4] and g.target else 81.
			h.box(31,y,355,29,Color("051321c9"))
			h.txt(43,y+21,info,15,Atlas.INK[duel],true)
	if toast>0. and duel<0 and won<0 and not g.sigil.active and not g.special_attack.live:
		var top:=float(h.below_radio(Rect2(575.,179.,450.,33.)))
		h.box(575.,top,450.,33.,Color("061226db"))
		h.center(top+23.,cue,17,Atlas.INK[Atlas.CHAPTER.find(g.mission)],true)
	if not g.human or selected<0 or g.duo.recall or g.return_t>0.:return
	var live:bool=power and power.live
	var text_:String=power.hint(g) if live else ""
	var tint:Color=Atlas.INK[selected]
	var ready:bool=g.duo.sync>=Atlas.PRICE and cooldown<=0. and g.double<=0. and g.flash<=0. and g.detach<=0.
	var button:String="→" if g.host.pad else "G"
	if not text_:
		var status:="%.1f s"%cooldown if cooldown>0. else "SYNC 45" if ready else "%d / 45"%mini(45,int(g.duo.sync))
		text_=button+"    "+Atlas.LABEL[selected]+"    "+status
	var ink:Color=tint if ready or live else Color("bdd3de")
	h.box(1230,590,334,32,Color("061526c8"))
	h.box(1230,620,334.*(1.-cooldown/9. if cooldown>0. else clampf(g.duo.sync/Atlas.PRICE,0.,1.)),2.,ink)
	h.txt(1397,612,text_,17,ink,true,1)
