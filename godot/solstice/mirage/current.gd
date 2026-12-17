extends RefCounted
## A stationary channel of light between distant objectives. The pilot can
## spend a long leg flying the blue wake or bank toward the gold branch.
const WIND=Color("0089ed")
const SYNC=Color("e56402")
var busy:=false
var origin:=Vector3.ZERO
var ahead:=Vector3.ZERO
var side:=Vector3.ZERO
var end:=Vector3.ZERO
var clock:=.0
var use:=.0
var seen:={}
var hint:=""
var key:=""
var blue:=0
var gold:=0
var offset:=0.
var finish:=0.
var run:=0.

func close():
	busy=false
	hint=""
	use=.0

func advance(g,s,p,dt:float):
	if not p.chosen or p.chosen.clear or p.relay.folds or p.relay.carrier or p.relay.vane or s.route or g.human:
		close()
		return
	var subject=p.chosen
	var id:="%d:%d:%d"%[p.kind,subject.id,int(subject.jumped)]
	var aim:Vector3=subject.pos
	var delta:Vector3=aim-g.pos
	var distance:=delta.length()
	if busy and key!=id:close()
	if not busy:
		if id in seen or distance<13800. or g.front.dot(delta.normalized())<.94:return
		seen[id]=true
		key=id
		busy=true
		clock=.0
		ahead=delta.normalized()
		side=ahead.cross(Vector3.UP).normalized()
		run=clampf(distance-9500.,3650.,9200.)
		origin=g.pos+ahead*2180.
		end=origin+ahead*run
		if not g.clear_path(origin,end):
			close()
			return
		offset=1. if subject.id%2 else -1.
		finish=.0
		use=.0
	clock+=dt
	var progress:=ahead.dot(g.pos-origin)
	if progress>run+400. or clock>49. or distance<5000. or progress< -2900.:
		close()
		return
	var at:=origin+ahead*clampf(progress,.0,run)
	var blue_dist:float=g.pos.distance_to(at)
	var gold_dist:float=g.pos.distance_to(at+side*offset*670.)
	if progress>=0. and progress<=run:
		if gold_dist<264.:
			g.duo.charge(g,dt*4.8)
			finish+=dt
			if finish>=1. and finish<1.+dt:
				gold+=1
				g.bonus+=410
				g.sound.play("ok",-8.,1.38)
		elif blue_dist<395. and g.boost and g.front.dot(ahead)>.89 and not g.duo.recall:
			var cap:float=g.control.BOOST[g.host.plane]*1.32
			if g.speed<cap:
				var extra:=minf(cap-g.speed,dt*360.)
				g.velocity+=g.velocity.normalized()*extra
				g.speed=g.velocity.length()
			use+=dt
			if use>=1. and use<1.+dt:
				blue+=1
				g.bonus+=230
				g.sound.play("ok",-10.,1.13)
	hint=""
	if progress<0. or clock<4.:
		hint="日镜光流    /    沿蓝光加速    金光补充同调"
	elif gold_dist<264. and finish<2.:hint="金色光流    /    同调恢复"
	elif blue_dist<395. and use<1.9:hint="青色光流    /    持续加速"
	_draw(g,progress)

func _draw(g,progress:float):
	# Double chevrons point down the stream. No extra target icons.
	var up:=side.cross(ahead)
	var n:=ceili(run/660.)
	for i in n:
		var d:=i*660.
		if d<progress-420. or d>progress+4550.:continue
		var p:=origin+ahead*d
		for branch in 2:
			var tint:=WIND if not branch else SYNC
			var anchor:Vector3=p+side*(offset*670.*branch)-up*129.
			var pulse:=.3+.62*pow(.5+.5*sin(clock*5.-i*1.15),3.)
			var width:=230. if branch==0 else 158.
			for j in [-1.,1.]:
				var a:Vector3=anchor+side*j*width
				var b:=a+ahead*408.
				g.fx.streak(a,b,1.65,Color(tint,.39))
				var c:Vector3=anchor+side*j*(width*.38)+ahead*132.
				g.fx.streak(a,c,3.7,Color(tint,pulse))
				g.fx.streak(a+ahead*55.,c+ahead*55.,2.,Color(tint,pulse))
			var dart:=anchor+ahead*fposmod(clock*632.+i*51.,530.)
			g.fx.streak(dart,dart+ahead*97.,4.,tint)
