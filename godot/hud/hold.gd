extends "res://hud/ink.gd"
## Pause uses the frozen sortie. Only the camera moves, and its pose is
## restored before resuming, entering photo mode or changing screens.
const GLASS:=Color("a5ddff46")
const GOLD:=Color("ffdc8a")
const PINK:=Color("ff4457")
const CRESTS:=[preload("res://logbook/reimu.res"),preload("res://logbook/marisa.res")]
const VIEWS:=[["前侧",127,17,-7],["侧翼",80,6,6],["斜后",-42,23,-6],["俯瞰",6,74,12]]
const SOLO:=[["正面",164,3,5],["侧影",105,7,-6],["斜后",-45,8,-9],["俯瞰",-141,51,10]]
const SEAT:=Rect2(368,81,156,34)
const LENS:=Rect2(1267,44,224,46)
const RADIO:=Rect2(1058,655,432,144)
const FULL:=Rect2(1446,843,54,50)
const SOUND:=Rect2(1388,843,54,50)
const HOME:=Rect2(324,844,144,48)
const SCREEN:=Rect2(0,0,1600,900)
const STAGES:=["拦截不明机群","护航侦察机","高速追击","突破封锁","护送运输队","近卫编队","空中堡垒","黑冠中队"]
var side:GradientTexture2D
var shade:GradientTexture2D
var tint:GradientTexture2D
var snapshot:Dictionary={}
var angle:=0
var bearings:=Vector3.ZERO
var initial:=Vector3.ZERO
var change_at:=.0
var solo:=false
var points:=PackedVector3Array()
var cursor:=Vector2(-1,-1)
var last_volume:=8
var opened:=0

func _blend(colors:Array,offsets:Array,vertical:=false)->GradientTexture2D:
	var tex:=GradientTexture2D.new()
	tex.width=2 if vertical else 512
	tex.height=512 if vertical else 2
	tex.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	var ramp:=Gradient.new()
	ramp.colors=PackedColorArray(colors)
	ramp.offsets=PackedFloat32Array(offsets)
	tex.gradient=ramp
	return tex

func _init(canvas):
	super(canvas)
	side=_blend([Color("020c1bf7"),Color("061429e8"),Color("081831a8"),Color("091a2d18"),Color("0b142408"),Color("01092026")],[0.,.2,.3,.49,.85,1.])
	shade=_blend([Color("020b20ad"),Color("07132600"),Color("07132604"),Color("030e227d"),Color("020b1de8")],[0.,.29,.57,.83,1.],true)
	tint=_blend([Color("80ceff0a"),Color("80ceff00")],[.0,.68])

func close(a):
	if snapshot and is_instance_valid(a.game) and a.game.get_instance_id()==snapshot.id:
		var g=a.game
		g.pilot.finish_fx.hold(false)
		g.cam.transform=snapshot.pose
		g.cam.fov=snapshot.fov
		g.hero.visible=snapshot.jet
		g.pilot.visible=snapshot.girl
	snapshot={}
	points.clear()
	cursor=Vector2(-1,-1)

func _angles()->Vector3:
	var view:Array=SOLO[angle] if solo else VIEWS[angle]
	return Vector3(view[1],view[2],view[3])*(PI/180.)

func _begin(a,g):
	if opened!=g.get_instance_id():
		opened=g.get_instance_id()
		angle=0
	snapshot={"id":opened,"pose":g.cam.transform,"fov":g.cam.fov,"jet":g.hero.visible,"girl":g.pilot.visible}
	solo=g.human and g.pilot.visible
	g.pilot.finish_fx.hold(solo and a.night)
	g.hero.show()
	g.pilot.show()
	initial=_angles()+Vector3(.139,.052,0.)
	change_at=.0
	bearings=initial
	if solo:
		for x in [-.55,.55]:
			for y in [-1.14,1.15]:
				for z in [-.52,.52]:points.append(g.pilot.basis*Vector3(x,y,z))
		if g.pilot.broom and g.pilot.broom.visible:
			for z in [-1.45,1.45]:points.append(g.pilot.basis*Vector3(0,-.31,z))
	else:
		# Read only the visible airframe, never the oversize glow emitters.
		for node:MeshInstance3D in g.hero.get_child(0).find_children("*","MeshInstance3D",true,false):
			if not node.mesh or node.name==&"Silhouette":continue
			var local:=node.global_transform
			local.origin-=g.hero.position
			for surface in node.mesh.get_surface_count():
				var v:PackedVector3Array=node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for j in range(0,v.size(),maxi(1,ceili(v.size()/1200.))):points.append(local*v[j])
		points.append(g.pilot.position-g.hero.position+g.hero.basis.y*.82)
		for sign_z in [-1.,1.]:points.append(g.hero.basis.z*sign_z*[10.95,9.2,9.56,7.7][a.plane])

func _choose(a,step:int):
	if not snapshot:return
	angle=posmod(angle+step,4)
	initial=bearings
	snapshot.rest=false
	change_at=a.page_time
	a.audio.play("move")

func _frame(g,b:Basis,fov:float)->Vector3:
	# Compute the closest camera fitting all sampled vertices inside the
	# off-centre intersection of the menu, radio panel and crew header.
	var t:=tan(deg_to_rad(fov)*.5)
	var l:=-.406*t
	var r:=1.506*t
	var u:=.71*t
	var d:=-.28*t
	var lo:=Vector2(INF,INF)
	var hi:=-lo
	var near_limit:=2.9 if solo else 18.
	var inv:=b.transposed()
	for p in points:
		var q:Vector3=inv*p
		lo=lo.min(Vector2(q.x+l*q.z,q.y+d*q.z))
		hi=hi.max(Vector2(q.x+r*q.z,q.y+u*q.z))
		near_limit=maxf(near_limit,q.z+.43)
	var z:=maxf(near_limit,maxf((hi.x-lo.x)/(r-l),(hi.y-lo.y)/(u-d)))
	return b*Vector3((lo.x+hi.x-(l+r)*z)*.5,(lo.y+hi.y-(d+u)*z)*.5,z)

func _camera(a,g):
	if g.cut or g.down:return
	if not snapshot:_begin(a,g)
	var age:=clampf((a.page_time-change_at)/.56,.0,1.)
	if snapshot.get("rest",false) and age>=1.:return
	snapshot.rest=age>=1.
	var f:=smoothstep(.0,1.,age) if change_at>0. else 1.-pow(1.-age,3.)
	var dest:=_angles()
	bearings=initial.lerp(dest,f)
	bearings.x=lerp_angle(initial.x,dest.x,f)
	var body:Node3D=g.pilot if solo else g.hero
	var face:=body.basis.orthonormalized()*Basis.from_euler(Vector3(-bearings.y,-bearings.x,bearings.z))
	g.cam.fov=28. if solo else 29.
	var p:=body.position+_frame(g,face,g.cam.fov)*(1.+(.078*(1.-f) if change_at<=.0 else .0))
	p.y=maxf(p.y,g.sky.height_at(p.x,p.z)+.55)
	g.cam.transform=Transform3D(face,p)

# Keep one action list for both layouts. Compact mode groups the media
# controls and pairs related actions without adding a second menu.
func _rows(n:int)->Array:
	var groups:=[[0],[1,2] if n==7 else [1,2,3]]
	if n==9:groups.append([4])
	groups.append([n-4,n-3])
	groups.append([n-2,n-1])
	return groups

func move(index:int,n:int,dx:int,dy:int)->int:
	var rows:=_rows(n)
	for r in rows.size():
		var col:int=rows[r].find(index)
		if col<0:continue
		if dy:
			var next:Array=rows[posmod(r+dy,rows.size())]
			if r==0 and dy<0:return next.back()
			return next[mini(col,next.size()-1)]
		return rows[r][posmod(col+dx,rows[r].size())]
	return 0

func _row(i:int,n:int)->Rect2:
	if h.host.simple_ui:
		var rows:=_rows(n)
		for r in rows.size():
			var col:int=rows[r].find(i)
			if col<0:continue
			var w:float=423./rows[r].size()
			var y:=244.+(9-n)*29.35+80.*r+(22. if r==rows.size()-1 else .0)
			return Rect2(109.+col*w,y,w-8.,60.)
	return Rect2(109,218.+(9-n)*29.35+58.7*i+(12. if i>=n-2 else .0),415,56)

func _hit(a,p:Vector2)->int:
	var n:int=a.pause_items().size()
	for i in n:
		var box:=_row(i,n)
		if i==a.choice and not a.simple_ui:box.size.x+=7.
		if box.has_point(p):return i
	return -1


func _seat(a)->Rect2:
	var offset:float=(9-a.pause_items().size())*29.35+(62. if a.simple_ui else .0)
	return Rect2(SEAT.position+Vector2(0,offset),SEAT.size)

func _press(a,p:Vector2):
	if _seat(a).has_point(p):
		a.cockpit=not a.cockpit
		a.audio.play("move")
	elif LENS.has_point(p):_choose(a,-1 if p.x<1379 else 1)
	elif RADIO.has_point(p) and a.mission!=2 and a.waves.entries:a.waves.replay(a)
	elif FULL.has_point(p):a.fullscreen()
	elif SOUND.has_point(p):
		if a.volume>0:
			last_volume=a.volume
			a.volume=0
		else:a.volume=last_volume
		a.configure()
	elif HOME.has_point(p):a.resume()
	elif not a.simple_ui and Rect2(484,845,96,48).has_point(p) and a.album and not a.game.cut and not a.game.down:
		a.hud.hold.close(a)
		a.album.open("photo")
	elif Rect2(202,845,114,48).has_point(p):a.activate()
	elif Rect2(106,845,90,48).has_point(p):a.choice=posmod(a.choice+1,a.pause_items().size())
	else:
		var i:=_hit(a,p)
		if i>=0:
			a.choice=i
			a.activate()

func input(a,e:InputEvent)->bool:
	if e is InputEventMouseMotion:
		cursor=e.position
		var hovered:=_hit(a,cursor)
		if hovered>=0:a.choice=hovered
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT:_press(a,e.position)
		elif e.button_index==MOUSE_BUTTON_RIGHT:a.resume()
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:a.choice=posmod(a.choice+(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),a.pause_items().size())
		else:return false
		return true
	elif e is InputEventKey and e.pressed and not e.echo:
		match (e.keycode if e.keycode else e.physical_keycode):
			KEY_Q:_choose(a,-1)
			KEY_E:_choose(a,1)
			KEY_3:
				if a.mission!=1:return false
				a.plan()
			_:return false
		return true
	elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_LEFT_SHOULDER:
		_choose(a,1)
		return true
	return false

func _key(x:float,y:float,w:float,s:String):
	h.box(x,y-12,w,24,Color("b4e2ff13"))
	h.draw_rect(Rect2(x,y-12,w,24),Color("a9c8df9a"),false)
	word(x+w*.5,y,s,15,PAPER,1,w-4.,false)

func _icon(id:String,x:float,y:float,tone:Color):
	place(Vector2(x,y))
	match id:
		"resume":
			path([Vector2(-7,-6),Vector2(0,0),Vector2(-7,6)],tone)
			line([Vector2(1,-6),Vector2(7,0),Vector2(1,6)],tone,2.)
		"trace":
			line([Vector2(-9,6),Vector2(-5,6),Vector2(-1,4),Vector2(1,1),Vector2(0,-3),Vector2(-3,-3),Vector2(-4,0),Vector2(-1,2),Vector2(3,1),Vector2(7,-5)],tone,1.5)
			path([Vector2(3,-6),Vector2(9,-9),Vector2(9,-2)],tone)
		"restart":
			path([Vector2(0,-10),Vector2(2,-6),Vector2(2,-2),Vector2(9,4),Vector2(2,2),Vector2(1,6),Vector2(4,9),Vector2(0,8),Vector2(-4,9),Vector2(-1,6),Vector2(-2,2),Vector2(-9,4),Vector2(-2,-2),Vector2(-2,-6)],tone)
		"retry":
			h.draw_arc(Vector2.ZERO,7.,-.87*PI,.66*PI,24,tone,2.,true)
			path([Vector2(-9,-8),Vector2(-10,0),Vector2(-2,-4)],tone)
		"settings":
			h.draw_arc(Vector2.ZERO,6.,.0,TAU,18,tone,1.55,true)
			h.draw_circle(Vector2.ZERO,2.,tone)
			for n in 8:
				var v:=Vector2.RIGHT.rotated(n*PI*.25)
				h.bar(v*6.,v*9.5,tone,2.)
		"guide":
			for d in [-1.,1.]:
				line([Vector2(0,7),Vector2(8*d,6),Vector2(8*d,-6),Vector2(0,-5),Vector2(0,7)],tone,1.5)
		"photo","plan":
			if id=="plan":
				line([Vector2(-9,6),Vector2(-3,-4),Vector2(0,1),Vector2(5,-8),Vector2(11,6),Vector2(-9,6)],tone,1.8)
			else:
				line([Vector2(-9,-5),Vector2(-4,-5),Vector2(-2,-8),Vector2(2,-8),Vector2(4,-5),Vector2(9,-5),Vector2(9,6),Vector2(-9,6),Vector2(-9,-5)],tone,1.6)
				h.draw_arc(Vector2.ZERO,3.3,.0,TAU,20,tone,1.7,true)
		"title":path([Vector2(-9,0),Vector2(-1,-7),Vector2(-1,-3),Vector2(8,-3),Vector2(8,3),Vector2(-1,3),Vector2(-1,7)],tone)
		"radio","speaker":
			path([Vector2(-9,-3),Vector2(-5,-3),Vector2(0,-7),Vector2(0,7),Vector2(-5,3),Vector2(-9,3)],tone)
			for r in [5.,9.]:h.draw_arc(Vector2(-1,0),r,-.84,.84,16,tone,1.75,true)
	place()

const LABELS:={"resume":"继续飞行","radio":"通话记录","trace":"航迹回放","retry":"重试检查点","photo":"摄影模式","plan":"航线规划","settings":"系统设置","guide":"飞行手册","restart":"重新出击","title":"返回标题"}
const TAGS:={"resume":"RESUME","radio":"RADIO","trace":"REPLAY","settings":"OPTIONS","guide":"MANUAL","restart":"RESTART","title":"TITLE"}

func _compact_button(rect:Rect2,id:String,label:String,tag:String,chosen:bool):
	var x:=rect.position.x
	var y:=rect.get_center().y
	var w:=rect.size.x
	var small:=w<150.
	if small:label={"radio":"通话","trace":"回放","photo":"摄影"}[id]
	if chosen:
		path([Vector2(x,y-30),Vector2(x+w,y-30),Vector2(x+w,y+18),Vector2(x+w-12,y+30),Vector2(x,y+30)],PAPER)
		h.box(x,y-30,5,60,PINK)
	elif id in ["resume","plan","retry"]:h.draw_texture_rect(tint,rect,false)
	var tone:=INK if chosen else PAPER
	_icon(id,x+(24 if small else 30),y,PINK if chosen else FAINT)
	h.txt(x+(44 if small else 56),y+7,label,20,tone,true)
	if id in ["plan","retry"] or id=="photo" and chosen:
		word(x+w-16,y,tag,14,Color("3b5471") if chosen else DIM,2,.0,false)
	if chosen and id=="resume":
		line([Vector2(x+w-29,y-6),Vector2(x+w-23,y),Vector2(x+w-29,y+6)],PINK,2.45)

func _menu(a):
	var trial:bool=a.mission==2
	var items:Array=a.pause_items()
	var y_shift:float=(9-items.size())*29.35
	var button:=_seat(a)
	if not a.simple_ui:
		for x in [112,118]:h.box(x,92+y_shift,3,12,PINK)
		word(136,98+y_shift,"P A U S E D",16,ICE,0,.0,false)
	h.draw_rect(button,Color("29577cb6") if button.has_point(cursor) else Color("15304992"))
	h.draw_rect(button,GLASS,false)
	h.txt(382,button.position.y+22,"战机视角",15,FAINT,true)
	h.txt(452,button.position.y+22,"座舱" if a.cockpit else "尾追",15,PAPER,true)
	_key(493,button.position.y+17,25,"Y" if a.pad else "N")
	var title:="试飞暂停" if trial else "任务暂停"
	for i in 4:h.txt(109+53*i,180+y_shift,title[i],49,PAPER,true)
	for i in items.size():
		var id:String=items[i]
		var label:String="重新试飞" if trial and id=="restart" else LABELS.get(id,id)
		var tag:String=TAGS.get(id,"")
		match id:
			"photo":tag="LS" if a.pad else "K"
			"plan":tag="3"
			"retry":tag=a.legs.label(a.mission) if a.legs.ready(a.mission) else "01-%02d"%(a.checkpoint.get("section",0)+1)
		var rect:=_row(i,items.size())
		var chosen:bool=a.choice==i
		if a.simple_ui:
			_compact_button(rect,id,label,tag,chosen)
			continue
		var x:=rect.position.x+(7 if chosen else 0)
		var y:=rect.get_center().y
		if chosen:
			path([Vector2(x,y-28),Vector2(x+415,y-28),Vector2(x+415,y+16),Vector2(x+403,y+28),Vector2(x,y+28)],Color("ebf8ff"))
			h.box(x,y-28,5,56,PINK)
			line([Vector2(x+389,y-5),Vector2(x+394,y),Vector2(x+389,y+5)],PINK,2.45)
		else:
			h.draw_texture_rect(tint,rect,false)
			h.box(x,y+28,415,1,Color("b4e2ff27"))
		_icon(id,x+29,y,PINK if chosen else FAINT)
		for j in label.length():h.txt(x+58+21*j,y+7,label[j],19,INK if chosen else Color("d3e4f5"),true)
		word(x+372,y,tag,14,Color("3b5471") if chosen else DIM,2,.0,false)

func _heading(a,g):
	h.draw_texture_rect(CRESTS[a.pilot],Rect2(604,35,103,64),false)
	var section:String
	if a.mission==2:section="自由试飞　/　"+a.SPACES[a.airspace]
	elif a.mission==4:section="任务 04　/　日蚀追猎"
	elif a.mission==3:section="任务 03　/　极夜渡航"
	elif a.practice:section=g.stage_name()+"　/　专项演练"
	elif a.mission==1:section="任务 02　/　群山总攻 · "+["总攻","标准","速攻"][a.assault]
	elif g.record_mode=="short":section="短程演练　/　%02d"%(g.drill.index+1)
	else:section="云上截击　/　"+STAGES[clampi(g.phase,0,7)]
	word(720,54,section,16,Color("daefff"),0,515.)
	h.shadowed=true
	h.txt(720,88,a.PLANES[a.plane],23,PAPER,true)
	var at:float=734.+h.heavy.get_string_size(a.PLANES[a.plane],0,-1,23).x
	h.txt(at,88,"×",23,GOLD,true)
	var call:="MARISA" if a.pilot else "REIMU"
	if a.simple_ui:h.txt(at+29,88,a.PARTNERS[a.pilot],22,PAPER,true)
	else:
		h.txt(at+29,88,call,22,PAPER,true)
		h.txt(at+43+h.heavy.get_string_size(call,0,-1,22).x,88,a.PARTNERS[a.pilot],15,FAINT,true)
	h.shadowed=false
	if not snapshot:return
	h.draw_rect(LENS,Color("05182dd6"))
	h.draw_rect(LENS,GLASS,false)
	for s in [-1,1]:
		var x:int=1379+58*s
		line([Vector2(x-5*s,60),Vector2(x+2*s,67),Vector2(x-5*s,74)],ICE,2.9)
		if not (a.simple_ui and a.pad and s<0):
			_key(1362+88*s,67,34,("‹" if a.pad else "Q") if s<0 else ("LB" if a.pad else "E"))
	h.txt(1379,71,(SOLO if solo else VIEWS)[angle][0],16,PAPER,true,1)
	if not a.simple_ui:
		for i in 4:h.box(1354+i*13,80,11,2,ICE if i==angle else GLASS)

static func crown_status(g)->Array:
	if g.squad.directive=="金翼断裂" and g.boss and g.boss.armor_time>0.:
		return ["金翼已断  %.1f s"%g.boss.armor_time,"切搭档，趁破防攻击一号。"]
	if g.link and g.link.alive:
		return ["金线连至 0%d"%(g.link.site+1),"战机击破金线僚机架势，一号同步破防。"]
	var count:int=g.enemies.filter(func(u):return u!=g.boss and u.kind=="CROWN" and u.alive and not u.retreat).size()
	if count:return ["僚机掩护  ×%d"%count,"击落一号。金线亮起时可先破僚机架势。"]
	return ["黑冠一号落单","战机破防，搭档攻击本体。"]

func _brief(a,g):
	var title:String=g.stage_name()
	var detail:=""
	var tag:=""
	var stat:=""
	var fraction:=-1.
	if g.cut:
		title=g.caption if g.caption else title
		detail="继续后可跳过特写。"
		stat="剩余 %d s"%ceili(g.cut_left)
		fraction=1.-g.cut_left/maxf(.01,g.cut_duration)
	elif g.down:
		title="任务完成" if g.victory else "任务失败"
		detail="即将结算成绩。"
	elif a.mission==2:
		title="搭档飞行" if g.human else "专家操控" if a.expert else "标准操控"
		detail="切回战机，自动接应。" if g.human else "松杆后观察转弯率和升降率。" if a.expert else "不限时，可回放航迹。"
		if a.bells:
			title="穿铃飞行"
			detail="保持平飞，从山口注连绳下穿过。"
		elif g.gates:
			detail="贴湖穿过浮岛下方，拉起飞向鸟居。" if a.skim and not g.gates.count else g.gates.advice()
			stat="%d / 3"%g.gates.count
			fraction=g.gates.count/3.
		elif a.airspace==6:detail="沿灯桥飞过双瀑，听山谷钟声。"
	elif a.mission==4:
		title=g.stage_name()
		detail=g.solstice.advice()
		tag="ECLIPSE RUN"
		stat="回收 %d / 4"%g.solstice.taken
		fraction=g.solstice.taken*.25
	elif a.mission==3:
		title=g.stage_name()
		detail=g.ferry.advice()
		tag="NIGHT FERRY"
		stat="抵港 %d / 3"%g.ferry.escaped()
		fraction=clampf((g.ferry.START-g.ferry.lane)/(g.ferry.START-g.ferry.EXIT),0.,1.)
	elif a.mission==1:
		title="摧毁设施，达成目标分"
		fraction=float(g.ridge.points)/maxf(1.,g.quota)
		tag="AREA PTS"
		stat="%d / %d"%[g.ridge.points,g.quota]
		detail="击破核心，引爆相连设施。"
		if g.ridge.complete:detail="得分达标，准备撤离。"
		elif g.ridge.phoenix.casting():detail="拉高避开火翼，破防打断，穿蓝环反击。"
		elif g.ridge.pulse:detail="避开红色光带，或击破发光核心。"
		elif g.target and g.target.kind in ["CORE","RELAY"]:
			detail="%s  +%d 分，连爆 %d 座设施。"%[g.target.name_,g.target.value,g.ridge.children_of(g,g.target).size()]
		elif g.target and g.target.kind=="HANGAR":detail="车库  +%d 分，摧毁即停援。"%g.points(g.target)
	else:
		title=g.air.task(g)
		var goal=g.target if g.target and g.objective(g.target) else null
		if not goal:
			for u in g.enemies:
				if u.alive and g.objective(u):
					goal=u
					break
		if goal:tag=goal.name_
		var total:int=g.air.total
		if goal and total<=1:
			var life:=clampf(float(goal.hp)/maxf(1.,goal.health),.0,1.)
			stat=("本体 " if goal.armor else "耐久 ")+"%d%%"%ceili(100.*life)
			fraction=1.-life
		elif total>0:
			var cleared:=maxi(0,total-g.air.remaining(g))
			stat="%d / %d"%[cleared,total]
			fraction=float(cleared)/total
		detail="跟随隼队，拦截红白双冠符机。"
		if g.phase_done:
			detail="等待编队集结。"
			fraction=1.
			stat="完成"
		elif g.escort_left>0. and g.recon and g.recon.alive:
			tag=g.recon.name_
			stat="剩余 %d s"%ceili(g.escort_left)
			detail="%s 耐久 %d%%，保持编队穿过云海。"%[g.recon.name_,ceili(g.recon.hp)]
			fraction=1.-g.escort_left/maxf(1.,g.air.escort.duration)
		elif g.phase==7:
			var state:=crown_status(g)
			tag=state[0]
			detail=state[1]
		elif g.phase==6:detail="核心易伤还剩 "+clock(g.ruptured)+"。" if g.ruptured>0 else "击破枢纽，连爆同侧炮台。要塞进入易伤。"
		elif g.air.scene=="gate":detail="突破入口结界。"
		elif g.phase>0:detail="跟随任务标记。"
	if a.simple_ui:
		word(626,699,tag if tag else ("试飞" if a.mission==2 else "当前目标"),17,ICE,0,250.,false)
		word(1032,699,stat,18,GOLD,2,150.,false)
		word(626,741,title,25,PAPER,0,407.,false)
		if fraction>=.0:
			h.box(626,777,406,3,GLASS)
			h.box(626,777,406*clampf(fraction,.0,1.),3,ICE)
		return
	h.txt(626,693,"当前模式" if a.mission==2 else "当前目标",15,ICE,true)
	word(701,687,tag,17,ICE,0,183.,false)
	word(1036,687,stat,17,GOLD,2,125.,false)
	word(626,721,title,25,PAPER,0,403.,false)
	h.draw_multiline_string(h.normal,Vector2(626,760),detail,HORIZONTAL_ALIGNMENT_LEFT,409.,16,2,FAINT)
	if fraction>=.0:
		h.box(605,796,453,3,GLASS)
		h.box(605,796,453*clampf(fraction,.0,1.),3,ICE)

func _radio(a):
	var w=a.waves
	if a.mission==2:
		var next:=posmod(a.airspace+1,a.SPACES.size())
		var path_:String="res://assets/ui/airspace/"+("moon-" if a.night else "")+a.RANGE[next]+".webp"
		h.draw_texture_rect(load(path_),Rect2(1077,676,132,84),false)
		h.txt(1225,695,"下一空域　/　"+a.SPACES[next],16,ICE,true)
		h.txt(1225,732,"切换空域后会重置试飞航迹。",15,FAINT)
		return
	if w.entries.is_empty():
		h.txt(1084,695,"通话记录",17,ICE,true)
		h.txt(1084,733,"尚未收到通话。",16,FAINT)
		return
	var entry:Dictionary=w.entries.back()
	var can:bool=a.volume>0 and a.radio_level>0
	if can and RADIO.has_point(cursor):h.draw_rect(RADIO,Color("6eeaff0f"))
	var portrait=w.portrait(entry.key)
	if portrait:h.draw_texture_rect(portrait,Rect2(1076,675,84,84),false)
	word(1176,686,entry.call,18,entry.ink,0,189.,false)
	if can:
		h.txt(1380,692,"停止" if w.active else "重听",15,PAPER,true)
		_key(1422,686,39,"RB" if a.pad else "R")
	else:h.txt(1417,692,"字幕",15,FAINT)
	h.draw_multiline_string(h.heavy,Vector2(1176,724),entry.text,HORIZONTAL_ALIGNMENT_LEFT,297.,15,3,PAPER)
	if a.simple_ui:return
	var bins:PackedFloat32Array=w.waveform(a,entry.key)
	for i in bins.size():
		var size:=maxf(2.,17.*sqrt(bins[i]))
		h.box(1176+4.21*i,778-size*.5,2.55,size,entry.ink if w.active and i<w.offset/maxf(.01,w.duration)*bins.size() else Color(entry.ink,.38))

func _deck(a,g):
	if a.simple_ui:
		var radio:bool=a.mission!=2 and not a.waves.entries.is_empty()
		h.box(605,655,885 if radio else 453,144,Color("05162ad6"))
		_brief(a,g)
		if radio:
			h.box(1058,675,1,102,GLASS)
			_radio(a)
		return
	path([Vector2(605,620),Vector2(617,609),Vector2(1490,609),Vector2(1490,788),Vector2(1478,799),Vector2(605,799)],Color("05162aeb"),GLASS)
	h.box(605,610,885,45,Color("1f476750"))
	h.box(605,654,885,1,GLASS)
	h.box(1058,655,1,144,GLASS)
	h.draw_arc(Vector2(636,632),7.3,.0,TAU,20,ICE,1.5,true)
	line([Vector2(636,627),Vector2(636,632),Vector2(640,635)],ICE,1.3)
	word(653,632,"%02d:%02d"%[floori(g.time/60.),floori(g.time)%60],18,PAPER,0,.0,false)
	if a.mission==2:
		h.txt(724,638,"空速",15,FAINT,true)
		word(772,632,"%d km/h"%roundi(g.speed*3.6),18,PAPER,0,.0,false)
		h.txt(897,638,"高度",15,FAINT,true)
		word(945,632,"%d m"%roundi(g.pos.y),18,PAPER,0,.0,false)
	else:
		h.txt(724,638,"得分",15,FAINT,true)
		word(768,632,"%07d"%g.score,18,PAPER,0,.0,false)
		h.txt(863,638,"耐久",15,FAINT,true)
		word(904,632,"%d%%"%ceili(g.health),18,PAPER if g.health>=30. else RED,0,.0,false)
		for i in 5:
			h.box(952+14*i,629,12,6,GLASS)
			h.box(952+14*i,629,12*clampf(g.health*.05-i,.0,1.),6,MINT if g.health>=30. else RED)
		if g.record_mode=="air":
			var step:=clampi(g.phase,0,7)
			for i in 8:
				var x:=1274.+17.*i
				var y:=6. if i==step else 3.
				path([Vector2(x+3,632-y),Vector2(x+16,632-y),Vector2(x+13,632+y),Vector2(x,632+y)],GOLD if i==step else ICE if i<step else GLASS)
			word(1465,632,"%02d / 08"%(step+1),16,FAINT,2,.0,false)
	_brief(a,g)
	_radio(a)

func _footer(a):
	if a.simple_ui:
		var controls:=["方向  选择","A  确认","B  继续"] if a.pad else ["方向键","Enter  确认","Esc  继续"]
		for j in controls.size():h.txt([109,211,328][j],875,controls[j],16,PAPER,true)
	else:
		h.box(0,836,1600,64,Color("030f20ae"))
		h.box(0,836,1600,1,GLASS)
		_key(109,869,36,"↑ ↓")
		h.txt(155,875,"选择",15,PAPER,true)
		_key(211,869,51,"A" if a.pad else "Enter")
		h.txt(271,875,"确认",15,PAPER,true)
		_key(328,869,40,"B" if a.pad else "Esc")
		h.txt(377,875,"继续飞行",15,PAPER,true)
		_key(488,869,38,"LS" if a.pad else "K")
		h.txt(536,875,"摄影",15,PAPER,true)
		word(1380,869,"S K Y   D U E T     /     D E M O",15,DIM,2,.0,false)
	_icon("speaker",1415,868,PAPER if a.volume else RED)
	for i in [-1,1]:
		for j in [-1,1]:
			var p:=Vector2(1470+9*i,868+9*j)
			line([p-Vector2(i*6,0),p,p-Vector2(0,j*6)],PAPER,1.9)

func show(a):
	var g=a.game
	if not is_instance_valid(g):return
	_camera(a,g)
	h.draw_texture_rect(shade,SCREEN,false)
	h.draw_texture_rect(side,SCREEN,false)
	_menu(a)
	_heading(a,g)
	_deck(a,g)
	_footer(a)
