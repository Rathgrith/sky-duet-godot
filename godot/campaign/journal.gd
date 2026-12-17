extends RefCounted
## Mission indices are stable in existing profiles. Index 2 is free flight.
const ORDER=[0,1,3,4]
const IDS=[["air"],["total","assault","rush"],["ferry"],["solstice"]]
const GOALS=[6,2,3,4]
const LIMITS=[8,4,3,4]
const TASK=["保住至少六架僚机","击破至少两座据点核心","三艘撤离船全部抵港","回收全部四枚碎片"]
const UNIT=["僚机返航","核心击破","撤离船抵港","碎片回收"]
var rows:Array=[{},{},{},{}]
var medals:Array=[-1,-1,-1,-1]
var origin:=""
var cursor:=0
var current:=0
var rebrief:=-1

func load_data(book,raw):
	rows=[{},{},{},{}]
	medals=[-1,-1,-1,-1]
	for i in 4:
		for id in IDS[i]:
			for d in 3:
				var rec=book.row(id,d)
				if not rec.wins or not rec.score:continue
				if i==0:
					for k in ["score","grade","time","peak","last"]:
						if rec[k] and rec[k].win and rec[k].wings!=null:medals[i]=maxi(medals[i],rec[k].wings)
				if not rows[i] or rec.score.score>rows[i].score:
					rows[i]=rec.score.duplicate()
					rows[i].difficulty=d
					rows[i].mode=id
		if not rows[i]:continue
		if raw is Array and i<raw.size() and raw[i] is int and raw[i]>=0 and raw[i]<=LIMITS[i]:
			medals[i]=maxi(medals[i],raw[i])

func cleared()->int:
	var n:=0
	for row in rows:
		if row:n+=1
	return n

func next_leg(after:=-1)->int:
	for n in 4:
		var i:=posmod(after+n+1,4)
		if not rows[i]:return i
	return 4

func result_slot(a)->int:
	if not a.outcome or not a.game or a.practice or a.training:return -1
	var slot:=ORDER.find(a.mission)
	if slot<0 or not a.game.record_mode in IDS[slot]:return -1
	return slot

func register(a):
	var i:=result_slot(a)
	if i<0 or not a.book.report:return
	var run=a.book.report.current.last
	if not run or not run.win:return
	var value:=0
	match i:
		0:value=int(run.wings) if run.wings!=null else 0
		1:value=a.game.ridge.bases
		2:value=a.game.ferry.escaped()
		3:value=a.game.solstice.taken
	current=clampi(value,0,LIMITS[i])
	medals[i]=maxi(medals[i],current)
	if not rows[i] or run.score>rows[i].score:
		rows[i]=run.duplicate()
		rows[i].difficulty=a.difficulty
		rows[i].mode=a.game.record_mode

func label(a)->String:
	var i:=next_leg(result_slot(a))
	return "终章    /    全队返航" if i==4 else "下一关    /    0%d  %s"%[i+1,a.MISSIONS[ORDER[i]]]

func open(a):
	origin=a.page
	cursor=a.choice
	var i:=next_leg(result_slot(a) if origin=="result" else -1)
	a.go("campaign",i)

func back(a):
	if origin=="result" and a.game:
		a.go("result",cursor)
	else:
		a.go("title",cursor)

func resume_available(a)->bool:
	return a.choice>=0 and a.choice<ORDER.size() and (a.legs.records.has(ORDER[a.choice]) or a.choice==0 and not a.checkpoint.is_empty())

func request_brief(a):
	if a.page!="campaign" or not resume_available(a):return
	a.audio.play("ok")
	fly(a,true)

func return_to_chapter(a):
	var i:=rebrief
	rebrief=-1
	a.release_sortie()
	# A previous result scene is retired on briefing entry.
	if origin=="result":
		origin="title"
		cursor=i+int(not a.checkpoint.is_empty())
	a.go("campaign",i)

func fly(a,fresh:=false):
	var i:int=a.choice
	if i==4:
		a.title()
		return
	var keep:=resume_available(a) and not fresh
	rebrief=i if fresh else -1
	a.release_sortie()
	a.mission=ORDER[i]
	a.immediate=false
	a.assault=0
	a.recon_site=3
	a.plan_index=0
	if keep:
		a.retry()
	else:
		a.briefing()
