extends RefCounted
## Native equivalent of skyd.v1.records. A result is a compact snapshot and
## never retains a combat scene. Each medal owns its original winning crew.
const IDS:=["air","rush","assault","total","short","ridge","ship","crown","siege","ferry","solstice"]
const NAMES:=["云上截击","群山总攻 · 速攻","群山总攻 · 标准","群山总攻 · 总攻","短程演练","山脊突袭","空中堡垒","黑冠中队","群山总攻","极夜渡航","日蚀追猎"]
const KEYS:=["score","time","grade","peak"]
const AWARDS:=["最高得分","最快通关","最高评级","最大连击"]
const RANK:=["C","B","A","S"]
const LIMIT:=9007199254740991
const EMPTY:={"sorties":0,"wins":0,"last":null,"score":null,"time":null,"grade":null,"peak":null}
var rows:Dictionary={}
var report:Dictionary={}
var saved:=true
var _pending:Dictionary={}
var _last_id:=0

static func _uint(n,limit:int=LIMIT)->bool:
	return (n is int or n is float and is_finite(n) and floorf(n)==n) and n>=0 and n<=limit

static func _run(x):
	if not x is Dictionary or not x.get("win") is bool:return null
	if x.win:
		if not x.get("grade") in RANK:return null
	elif x.get("grade")!="D":return null
	for key in ["score","peak","kills"]:
		if not _uint(x.get(key)):return null
	var t=x.get("time")
	if not (t is int or t is float) or not is_finite(t) or t<0 or t>LIMIT:return null
	if not _uint(x.get("plane"),3) or not _uint(x.get("pilot"),1) or not _uint(x.get("hp"),100):return null
	if not _uint(x.get("totalWings"),8) or not x.has("wings"):return null
	if x.totalWings>0:
		if not _uint(x.wings,x.totalWings):return null
	elif x.wings!=null:return null
	return {"win":x.win,"score":int(x.score),"time":float(t),"grade":x.grade,"peak":int(x.peak),
		"plane":int(x.plane),"pilot":int(x.pilot),"kills":int(x.kills),"hp":int(x.hp),
		"wings":int(x.wings) if x.totalWings else null,"totalWings":int(x.totalWings)}

static func _better(k:String,run,best)->bool:
	if not run:return false
	if not best:return true
	if k=="grade":return RANK.find(run.grade)>RANK.find(best.grade)
	if k=="time":return run.time<best.time
	return run[k]>best[k]

static func _restore(raw)->Dictionary:
	if not raw is Dictionary or not _uint(raw.get("sorties"),LIMIT-1) or not raw.sorties or not _uint(raw.get("wins"),raw.sorties):return {}
	var rec=EMPTY.duplicate()
	rec.sorties=int(raw.sorties)
	rec.wins=int(raw.wins)
	rec.last=_run(raw.get("last"))
	if rec.last and (rec.last.win and not rec.wins or not rec.last.win and rec.wins==rec.sorties):rec.last=null
	if rec.wins:
		# Salvage damaged medals from known wins without replacing a tied owner.
		var wins:=[]
		for k in KEYS:
			var run=_run(raw.get(k))
			if run and run.win:
				rec[k]=run
				wins.append(run)
		if rec.last and rec.last.win:wins.append(rec.last)
		for k in KEYS:
			for run in wins:
				if _better(k,run,rec[k]):rec[k]=run
	return rec

static func _merge(before:Dictionary,after:Dictionary)->Dictionary:
	var rec={"sorties":mini(LIMIT-1,before.sorties+after.sorties),"wins":mini(LIMIT-1,before.wins+after.wins),"last":after.last}
	for k in KEYS:
		rec[k]=after[k] if _better(k,after[k],before[k]) else before[k]
	return rec

func load_data(raw):
	if not raw is Dictionary:raw={}
	rows={}
	for id in IDS:
		for level in 3:
			var key:="%s:%d"%[id,level]
			var rec:=_restore(raw.get(key))
			if _pending.has(key):rec=_merge(rec if rec else EMPTY,_pending[key])
			if rec:rows[key]=rec

func dump_data()->Dictionary:
	return rows.duplicate(true)

func set_saved(ok:bool):
	saved=ok
	if ok:_pending.clear()
	if report:report.saved=ok

func row(id:String,difficulty:int)->Dictionary:
	return rows.get("%s:%d"%[id,difficulty],EMPTY)

func finish(a,g)->Dictionary:
	if not is_instance_valid(g):return {}
	if _last_id==g.get_instance_id():return report
	report={}
	var id:String=g.record_mode
	if id not in IDS or not _uint(a.difficulty,2):return {}
	var total:int=g.initial_wings
	var alive:=0
	for f in g.friends:
		if f.alive and f.kind=="FALCON":alive+=1
	var last=_run({"win":g.victory,"score":g.score+g.bonus,"time":g.time,"grade":g.grade() if g.victory else "D",
		"plane":a.plane,"pilot":a.pilot,"peak":g.calls.peak,"kills":g.kills,"hp":ceili(clampf(g.health,.0,100.)),
		"wings":mini(total,alive) if total else null,"totalWings":total})
	if not last:return {}
	_last_id=g.get_instance_id()
	var key:="%s:%d"%[id,a.difficulty]
	var before=row(id,a.difficulty)
	var run=EMPTY.duplicate()
	run.sorties=1
	run.last=last
	var improved:=[]
	if last.win:
		run.wins=1
		for k in KEYS:
			run[k]=last
			if _better(k,last,before[k]):improved.append(k)
	rows[key]=_merge(before,run)
	_pending[key]=_merge(_pending.get(key,EMPTY),run)
	report={"id":id,"difficulty":a.difficulty,"improved":improved,"previous":before.duplicate(true),
		"current":rows[key].duplicate(true),"saved":saved}
	return report

static func value(k:String,run)->String:
	if not run:return "—"
	if k=="time":
		var ticks:=roundi(run.time*100.)
		return "%02d:%02d.%02d"%[floori(ticks/6000.),floori(ticks/100.)%60,ticks%100]
	return str(run[k])

func ribbon()->Array:
	if not report:return []
	var prev=report.previous
	var last=report.current.last
	var improved=report.improved
	var title:="个人纪录"
	var lines:=[]
	if not last.win:
		title="本次未通关"
		lines.append("最高得分　"+str(prev.score.score) if prev.score else "通关后记录最佳成绩")
	elif not prev.wins or not prev.score:
		title="首次通关"
		lines.append("获得四枚飞行勋章")
	else:
		if improved:title="刷新纪录"
		if "score" in improved:lines.append("得分 +%d"%(last.score-prev.score.score))
		if "time" in improved:
			var delta:float=prev.time.time-last.time
			lines.append("用时缩短不足 0.01 秒" if delta<.01 else "快 %.2f 秒"%delta)
		if "grade" in improved:lines.append(prev.grade.grade+" → "+last.grade)
		if "peak" in improved:lines.append("连击 +%d"%(last.peak-prev.peak.peak))
		if not improved:
			var diff:int=prev.score.score-last.score
			lines.append("距最高分还差 %d 分"%diff if diff else "追平最高分")
	if not report.saved:lines.append("仅本次有效")
	return [title,"　".join(lines)]
