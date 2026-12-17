extends RefCounted
## Snapshot event identities and affected layers at impact, before auto-target
## selection, a guard change or disposal of a destroyed aircraft.
var cue:Dictionary={}
var rows:Array[Dictionary]=[]
var clock:=0.
var window:=10.6
var _scene:=Vector3i(-1,-1,-1)
var _serial:=0

func sync(g):
	var scene:=Vector3i(g.phase,g.part,g.duo.swaps)
	if scene!=_scene:
		_scene=scene
		cue={}

func advance(g,dt:float):
	sync(g)
	clock+=dt
	if cue:
		cue.age+=dt
		if cue.age>=cue.life:cue={}
	for i in range(rows.size()-1,-1,-1):
		rows[i].age+=dt
		if rows[i].age>=rows[i].life:rows.remove_at(i)

func history()->Array:
	var result:=[]
	for row in rows:
		if not row.delivered and row.id!=cue.get("receipt",-1):result.append(row)
	return result

func destroyed(g,u,points:int,chain:bool,own:bool):
	if g.mission!=0:return
	sync(g)
	var uid:int=u.get_instance_id()
	if not own:
		if cue.get("loss",{}) and cue.uid==uid:cue={}
		return
	var group:int=u.site if u.site>=0 else uid
	var grouped:bool=chain and cue.get("group",-1)==group
	var stack:bool=cue.get("type","")=="kill" and cue.age<(.68 if grouped else .30)
	_serial+=1
	cue={"type":"kill","serial":_serial,"uid":uid,"age":0.,"life":1.52,"group":group,
		"kind":u.kind,"role":u.body.role if u.body and "role" in u.body else "","who":u.name_,"points":points+(cue.points if stack else 0),
		"count":cue.count+1 if stack else 1,"mixed":stack and (cue.mixed or not grouped)}
	var row:Dictionary={}
	if chain:
		for old in rows:
			if old.group==group:
				row=old
				break
	if not row:
		row={"id":_serial,"group":group,"who":u.name_,"age":0.,"major":not u.aux,"points":0,"count":0}
		rows.push_front(row)
		if rows.size()>3:rows.pop_back()
	row.points+=points
	row.count+=1
	row.life=row.age+1.85
	for old in rows:
		if old.life-old.age>.42:old.delivered=false
	if not cue.mixed:
		cue.receipt=row.id
		cue.who=row.who
		cue.points=row.points
		cue.count=row.count
	window=8. if u.aux else 10.6

func delivered():
	if cue.has("receipt"):
		for row in rows:
			if row.id==cue.receipt:row.delivered=true

static func percent(ratio:float)->int:
	return maxi(1,ceili(clampf(ratio,0.,1.)*100.-.000001))

static func _tail(loss:Dictionary,t:float)->float:
	return lerpf(loss.before,loss.remaining,smoothstep(.10,.46,t-loss.at))

func focused_loss(g,u)->Dictionary:
	var loss:Dictionary=cue.get("loss",{})
	if not loss or cue.uid!=u.get_instance_id() or not u.alive or u.armor>0 or u.important:return {}
	var t:float=g.duo.simulation_time
	if t<loss.at or t-loss.at>=.46:return {}
	return {"tail":_tail(loss,t),"live":loss.remaining,"age":t-loss.at}

func miss(g,u):
	if g.mission==0 and u and u.alive and not u.offline and not u.retreat and not u.friend:
		_notify(g,u,"miss",false,{},{})

func hit(g,u,damage:float,magic:bool,guarded:bool,missile:bool):
	if g.mission!=0 or u.hp<=0.:return
	sync(g)
	var t:float=g.duo.simulation_time
	var broken:bool=guarded and u.guard<=0.
	if not missile and not broken and t-u.feedback_at<.046:return
	u.feedback_at=t
	var layer:Dictionary={}
	var loss:Dictionary={}
	if u.armor>0.:
		var sorcery:bool=u.kind=="GATE" or u.kind=="SEAL" and u.site>0
		if not guarded:sorcery=not sorcery
		layer={"at":t,"magic":sorcery,"guarded":guarded,"broken":broken,"effective":sorcery==magic,
			"percent":0 if broken else percent(u.guard/u.armor if guarded else u.hp/u.health)}
	elif u.air and not u.important and u.hp<u.health:
		var before:float=clampf((u.hp+damage)/u.health,0.,1.)
		var last:Dictionary=cue.get("loss",{})
		if last and cue.uid==u.get_instance_id() and t>=last.at and absf(last.remaining-before)<.000001:
			before=_tail(last,t)
		loss={"at":t,"remaining":u.hp/u.health,"before":before}
	_notify(g,u,"hit",missile,layer,loss)

func _notify(g,u,kind:String,missile:bool,layer:Dictionary,loss:Dictionary):
	sync(g)
	var uid:int=u.get_instance_id()
	var hit_event:=kind=="hit"
	var broken:bool=layer.get("broken",false)
	if cue:
		var same:bool=cue.uid==uid
		var prior:Dictionary=cue.get("impact",{})
		if cue.type=="kill" and cue.age<(.85 if hit_event else 1.16):return
		if prior.get("broken",false) and cue.age<.36 and not broken and not (same and hit_event):return
		if not hit_event and same and cue.type=="hit" and cue.age<.32:return
		if hit_event and not missile and not broken and cue.type=="miss" and cue.age<.34:return
		if same and cue.type==kind:
			cue.life=cue.age+(.48 if hit_event else .9)
			if hit_event:
				cue.hit_at=g.duo.simulation_time
				cue.loss=loss
				if not prior.get("broken",false) or g.duo.simulation_time-prior.at>.36:cue.impact=layer
				if broken:
					cue.age=0.
					cue.life=.82
			return
	_serial+=1
	cue={"hit_at":g.duo.simulation_time,"type":kind,"uid":uid,"serial":_serial,"who":u.name_,"age":0.,"life":.71 if hit_event else 1.06,"impact":layer,"loss":loss}
