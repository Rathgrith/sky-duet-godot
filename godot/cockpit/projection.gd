extends RefCounted
const GREEN:=Color("96ffad")
const GOLD:=Color("ffcf63")
const WHITE:=Color("edfcff")
const INK:=Color("001828c8")
const CENTER:=Vector2(800,450)
var ui

func _stroke(a:Vector2,b:Vector2,col:=GREEN):
	ui.bar(a,b,INK,3.5)
	ui.bar(a,b,col,1.3)

func show(h,g):
	ui=h
	if g.mission!=2:
		var count:String="%d / %d"%[g.air.total-g.air.remaining(g),g.air.total] if g.mission==0 else "%d / %d"%[g.score,g.quota]
		var task:String=g.air.task(g) if g.mission==0 else "山脊得分"
		var color:=WHITE
		if g.recon and g.recon.alive:
			task=g.recon.name_
			count="%d%%"%ceili(g.recon.hp)
			color=Color("ff9782") if g.air.escort.pressure else Color("86efff")
		ui.txt(35,47,task,16,color,true)
		ui.txt(51+ui.heavy.get_string_size(task,0,-1,16).x,48,count,19,GREEN,true)
		var radio=g.host.audio
		if radio.words or radio.shout_time>0. and radio.shout_key:ui.finale._cut.radio(g)
		if g.target and g.target.alive and not g.target.offline and not ui.edge_guide.active and g.seat.panel<=.88:
			_target(g)
	if g.seat.glance.length()>.22 and g.seat.glass>.5:
		ui.box(686,10,228,24,Color("021728de"))
		ui.txt(695,27,"SPD   %d    HDG   %03d°    ALT   %d"%[roundi(g.speed*3.6),posmod(roundi(rad_to_deg(atan2(g.front.x,-g.front.z))),360),roundi(g.pos.y)],13,WHITE,true)
		return
	if g.seat.glass<.46:return
	if g.front.dot(-g.cam.basis.z)>.94:
		var pitch:=asin(clampf(-g.cam.basis.z.y,-1.,1.))
		var tilt:float=atan2(g.cam.basis.x.y,g.cam.basis.y.y)
		var glass:=Rect2(563,326,474,265)
		var focus:float=450./tan(deg_to_rad(g.cam.fov)*.5)
		var rung:=roundi(pitch*18./PI)
		var obstacle:=Vector2(-999,-999)
		if g.mission!=2 and g.target and g.target.alive and not g.cam.is_position_behind(g.aim(g.target)):
			obstacle=g.cam.unproject_position(g.aim(g.target))
		for i in ([0,rung] if rung else [0]):
			var y:=focus*tan(pitch-deg_to_rad(i*10.))
			if absf(y)>125. or absi(i)>8:continue
			var d:Vector2=(obstacle-CENTER).rotated(-tilt)
			if absf(d.y-y)<55. and absf(d.x)>23. and absf(d.x)<172.:continue
			for side in [-1.,1.]:
				var a:=CENTER+Vector2(73.*side,y).rotated(tilt)
				var b:=CENTER+Vector2(130.*side,y).rotated(tilt)
				if not glass.has_point(a) or not glass.has_point(b):continue
				if i<0:
					for j in 7:_stroke(a.lerp(b,j*.15),a.lerp(b,minf(1.,j*.15+.085)))
				else:_stroke(a,b)
				if i:
					var q:=CENTER+Vector2(146.*side,y).rotated(tilt)
					ui.txt(q.x,q.y+5,str(i*10),13,GREEN,true,1)
		var p:Vector2=g.cam.unproject_position(g.pos+g.front*1800)
		if glass.has_point(p):
			for s in [-1.,1.]:
				_stroke(p+Vector2(0,4),p+Vector2(6*s,0))
				_stroke(p+Vector2(6*s,0),p+Vector2(15*s,0))
		if g.mission!=2:
			ui.txt(1039,583,"MSL  %d"%g.rack.count(0.),16,GREEN,true,2)
			if g.special>0 or g.ready_sp or g.sp_readout():
				ui.txt(1039,561,"SP  "+g.sp_readout() if g.sp_readout() else "SP  %.1f"%g.special if g.special>0 else "SP  ×%d"%g.ready_sp.size(),16,GREEN,true,2)
	ui=null

func _target(g):
	var u=g.target
	var v:Vector3=g.aim(u)
	var p:Vector2=g.cam.unproject_position(v)
	var dist:="%.2f km"%(v.distance_to(g.pos)/1000.)
	var col:=GOLD if g.lock>=1. else GREEN
	ui.tags.append(Rect2(p-Vector2(82.,53.),Vector2(164.,104.)))
	for i in 4:
		var n:=Vector2.UP.rotated(i*PI*.5+(0. if g.lock>=1. else PI*.25))
		for s in [-1.,1.]:_stroke(p+n*24.,p+n*17.+n.orthogonal()*7.*s,col)
	if g.lock>0. and g.lock<1.:ui.draw_arc(p,19.,-PI*.5,TAU*g.lock-PI*.5,42,col,1.5,true)
	ui.txt(p.x,p.y-37,u.name_,14,col,true,1)
	var state:="遮挡" if not g.terrain_seen else "射程外" if g.pos.distance_to(v)>g.lock_range else "LOCK" if g.lock>=1 else "TGT"
	ui.txt(p.x,p.y+44,state+"  "+dist,15,col,true,1)
