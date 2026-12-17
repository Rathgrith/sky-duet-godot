extends "res://hud/ink.gd"
## One convoy has one escort objective. Its two satellite airframes are
## visible in the world, but neither is an independent radio transmitter.
const CREW=preload("res://airwaves/catalog.gd").CREW
const CENTER:=Vector2(800,450)
const FRIEND:=Color("7aeaff")
const NORMAL:=Color("8cfebb")
const PRESSURE:=Color("ff9b81")
const REPORT:=Color("ff9782")
const SPANS:=[9.4,8.5,10.6,7.4]
var cue:Dictionary={}
var wing_labels:Array[String]=[]
var _cover:Array[Rect2]=[]
var _scope:=Rect2()
var _avoid:=Rect2()
var _focal:=0.
var _seat:=false
var _jet:=Rect2()

func _init(canvas):
	super(canvas)
	_digits.variation_transform=Transform2D(Vector2(.965,0),Vector2(0,1),Vector2.ZERO)
	_digits.spacing_glyph=0

static func active(g)->bool:
	return g.mission==0 and g.recon and g.recon.alive and not g.recon.retreat and g.escort_left>0.

static func tint(g)->Color:
	return PRESSURE if g.air.escort.pressure else NORMAL

static func sender(audio)->Dictionary:
	if not audio.words:return {}
	# Resolve the line first: the audio player's short name for TRANSPORT
	# is CRANE. A shortened HUD name must never stand in for the speaker.
	var line:Array=audio.lines.get(audio.current,[])
	if line:return CREW.get(line[0],{})
	if audio.speaker=="CRANE":return CREW.crane
	for key in CREW:
		if CREW[key].call==audio.speaker:return CREW[key]
	return {}

static func age(audio)->float:
	if not audio.words or not audio.current:return 0.
	return maxf(0.,audio.airtime(audio.current)-audio.caption_time) if audio.lines.has(audio.current) else 0.

static func status(g)->String:
	if g.air.escort.pressure:return "受袭 ×%d"%g.air.escort.pressure
	if not g.target or not g.target.alive or g.target.retreat:
		return "编队中" if g.pos.distance_squared_to(g.recon.pos)<1200.*1200. else "返回编队"
	var left:int=g.air.remaining(g)
	return "RAIDER ×%d"%left if left else "航线安全"

func report(g):
	var col:=REPORT if g.air.escort.pressure else NORMAL
	var hp:=clampf(g.recon.hp,0.,100.)
	place(Vector2(35.,32.)*SCALE,0.,SCALE)
	wash(129.,61.,223.,23.,Color("00152b69"))
	word(5.,61.,"%s  %d%%"%[g.recon.name_,ceili(hp)],14,col)
	word(289.,61.,status(g),14,PAPER,2)
	h.box(0.,76.,294.*hp*.01,3.,col)
	place()
	h.tags.append(Rect2(31.,80.,326.,42.))

func _prepare(g,seated:bool):
	_seat=seated
	_focal=450./tan(deg_to_rad(g.cam.fov*.5))
	_scope=Rect2(18,510,493,379) if g.map_open else Rect2()
	_cover.clear()
	if h.radio_bounds.has_area():_cover.append(h.radio_bounds.grow(6.))
	_jet=Rect2()
	if not seated and not g.human and g.detach<=0. and g.return_t<=0.:
		var z:float=-g.cam.to_local(g.hero.position).z
		if z>10.:
			var k:=_focal/z
			var span:float=k*SPANS[h.host.plane]
			_jet=Rect2(g.cam.unproject_position(g.hero.position)-Vector2(span,3.*k),Vector2(2.*span,8.6*k))
	elif g.human or g.return_t>0.:
		# The rider's origin is at the hips. Only reserve the small floating
		# lenses beside her; the sky between them is still usable.
		var size:=smoothstep(.14,.64,1.-g.pilot.seal)
		var z:float=-g.cam.to_local(g.pilot.position).z
		if size>.01 and z>.1:
			var padding:=Vector2.ONE*6.+Vector2(.76 if h.host.pilot else .54,1.)*(_focal*size/z)
			_cover.append(Rect2(g.cam.unproject_position(g.pilot.position)-padding,padding*2.))
			for arm in g.magic.arms:
				var lens:MeshInstance3D=arm[1]
				var v:Vector3=lens.global_position
				var d:float=-g.cam.to_local(v).z
				if d<=.1 or not lens.is_visible_in_tree():continue
				var radius:=3.+_focal*lens.global_basis.x.length()*1.36/d
				_cover.append(Rect2(g.cam.unproject_position(v),Vector2.ZERO).grow(radius))
	_avoid=Rect2()
	if g.target and g.target.alive:
		var aim:Vector3=g.aim(g.target)
		var depth:float=-g.cam.to_local(aim).z
		if depth>.25:
			var r:=clampf(_focal*g.target.radius*1.22/depth,25.*SCALE,91.8)
			var half:=Vector2(maxf(77.*SCALE,r+16.*SCALE),maxf(84.*SCALE,r+52.*SCALE))
			_avoid=Rect2(g.cam.unproject_position(aim)-half,half*2.)
	if seated and g.has_meta("sky_seat"):
		var cabin=g.get_meta("sky_seat")
		if not cabin.mirrors or not cabin.mirrors.panes.visible:return
		var view:Transform3D=cabin.view.transform.affine_inverse()
		for outline in cabin.mirrors.bounds:
			var box:=Rect2()
			var first:=true
			for corner in outline:
				var local:Vector3=view*corner
				if local.z>=-cabin.view.near:continue
				var point:=CENTER+Vector2(local.x,-local.y)*900./-local.z
				box=Rect2(point,Vector2.ZERO) if first else box.expand(point)
				first=false
			if not first:_cover.append(box.grow(6.))

func _occupied(area:Rect2)->bool:
	if _scope.has_area() and _scope.intersects(area):return true
	for rect:Rect2 in _cover:
		if rect.intersects(area):return true
	for rect:Rect2 in h.tags:
		if rect.intersects(area):return true
	return false

func _reserve(area:Rect2):
	h.tags.append(area)
	h.chant.reserve(area)

func _fits(g,p:Vector2,width:float)->bool:
	if p.x<width+6.*SCALE or p.x>1600.-width-6.*SCALE or p.y<75.*SCALE or p.y>(577. if _seat else 900.-71.*SCALE):return false
	if p.x<344.*SCALE+width and p.y<144.*SCALE:return false
	if absf(p.x-800.)<181.*SCALE+width and p.y<(170.*SCALE if g.message_time>0. else 72.*SCALE):return false
	if _avoid.has_area() and _avoid.grow_individual(width,0.,width,0.).has_point(p):return false
	if not _seat and (p.x<298. and p.y>592. or p.x>1214. and p.y>640.):return false
	var half:=Vector2(width,16.*SCALE)
	return not _occupied(Rect2(p-half,half*2.))

func _open(g,p:Vector2)->bool:
	if p.x<77.*SCALE or p.x>1600.-77.*SCALE or p.y<139.*SCALE or p.y>900.-126.*SCALE:return false
	if p.x<374.*SCALE and p.y<218.*SCALE or p.x<282.*SCALE and p.y>900.-262.*SCALE or p.x>1600.-385.*SCALE and p.y>900.-245.*SCALE:return false
	if _seat and p.y>578.:return false
	if h.chant.visible and p.x<584. and absf(p.y-450.)<144.*SCALE:return false
	if _avoid.has_area() and _avoid.grow_individual(70.,18.,70.,18.).has_point(p):return false
	if absf(p.x-800.)<244. and p.y>649. and (g.incoming or g.inbound or g.lock_warning):return false
	var half:=Vector2(78,36)*SCALE
	if _jet.has_area() and p.y<749. and _jet.intersects(Rect2(p-half,half*2.)):return false
	return not _occupied(Rect2(p-half,2.*half))

func _edge(g,d:Vector2)->Vector2:
	var reach:=1./(d/(CENTER-Vector2(171,170)*SCALE)).length()
	# The dead-aft pointer belongs below the tail. When the chase view
	# fills the lower centre, leave a little room for the two exhausts.
	if d.y>.94 and _jet.has_area():
		var below:=CENTER+d*(310./d.y)
		if _open(g,below):return below
	# Search along the ray, then perpendicular to it. Keep the actual
	# bearing, even when a selected contact occupies the same ray.
	for lateral in [0.,83.,-83.,159.,-159.]:
		for shift in [0.,-54.,46.,-111.,-171.,-235.]:
			if reach+shift*SCALE<88.*SCALE:continue
			var q:Vector2=CENTER+d*(reach+shift*SCALE)+Vector2(-d.y,d.x)*lateral*SCALE
			if _open(g,q):return q
	var sign_:=1. if d.x>=0. else -1.
	for side in [sign_,-sign_]:
		var q:Vector2=CENTER+Vector2(side*320.,0.)
		if _open(g,q):return q
	return Vector2.ZERO

func locate(g,seated:=false)->Dictionary:
	if not active(g):return {}
	_prepare(g,seated)
	var u=g.recon
	var local:Vector3=g.cam.to_local(u.pos)
	var depth:float=-local.z
	var offset:=Vector2(local.x,-local.y)*(_focal/maxf(.03,absf(depth)))
	var p:=CENTER+offset
	var text:String=u.name_+"   "+distance(g.pos.distance_to(u.pos))
	var floor_y:=595. if seated else 900.-54.*SCALE
	var inside:=depth>.3 and p.x>13.*SCALE and p.x<1600.-13.*SCALE and p.y>65.*SCALE and p.y<floor_y
	if inside and not (_scope.has_area() and _scope.grow(40.*SCALE).has_point(p)):
		var r:=clampf(26.*_focal/depth,16.*SCALE,125.*SCALE)
		var side:=-1. if p.x<800. else 1.
		var fallback:Dictionary={}
		for s:float in [0.,side,-side]:
			var a:=p+Vector2(s*(r+20.*SCALE),0.) if s else p-Vector2(0.,r+16.*SCALE)
			if not _fits(g,a,16.*SCALE):continue
			var t:=a+Vector2(s*91.*SCALE,0.) if s else Vector2(clampf(p.x,90.*SCALE,1600.-90.*SCALE),a.y-19.*SCALE)
			var visible:=_fits(g,t,79.*SCALE)
			var result:={"point":a,"angle":s*PI*.5,"edge":false,"label":text,"color":tint(g),"at":t if visible else Vector2.ZERO}
			if visible:return result
			if not fallback:fallback=result
		if fallback:return fallback
	var d:=Vector2.DOWN if offset.length_squared()<.0001 or depth<0. and offset.length()<5.*SCALE else offset.normalized()
	var at:=_edge(g,d)
	if at==Vector2.ZERO:return {}
	return {"point":at,"angle":d.angle(),"edge":true,"label":text,"color":tint(g),"at":at+Vector2(0,24)*SCALE}

func guide(g,seated:=false):
	cue=locate(g,seated)
	if not cue:return
	var p:Vector2=cue.point
	var color:Color=cue.color
	var text:String=cue.label
	place(p,cue.angle,SCALE)
	if cue.edge:
		line([Vector2(-7,-9),Vector2(5,0),Vector2(-7,9)],color,3.,true)
		line([Vector2(2,-6),Vector2(10,0),Vector2(2,6)],color,1.7,true)
		place(p,0.,SCALE)
		var w:=ceilf(h.heavy.get_string_size(text,0,-1,14).x*.5)+8.
		path([Vector2(-w,13),Vector2(w,13),Vector2(w,30),Vector2(w-5.,35),Vector2(-w,35)],Color("06162bee"),Color("c3edff5c"),.9)
		h.box(-w,13,2,22,color)
		h.txt(0,29,text,14,color,true,1)
		_reserve(Rect2(p-Vector2(w,11)*SCALE,Vector2(2.*w,47)*SCALE))
	else:
		line([Vector2(-12,-5),Vector2.ZERO,Vector2(12,-5)],color,2.5,true)
		line([Vector2(-6,4),Vector2(0,7),Vector2(6,4)],color,1.7,true)
		_reserve(Rect2(p-Vector2(16,9)*SCALE,Vector2(32,18)*SCALE))
		if cue.at!=Vector2.ZERO:_tag(cue.at,text,color,14,false)
	place()

func _tag(p:Vector2,text:String,ink:Color,size:int,talking:bool):
	var w:=ceilf(_digits.get_string_size(text,0,-1,size).x*.5)+8.+(10. if talking else 0.)
	var v:=size*.5+3.
	place(p,0.,SCALE)
	wash(0,0,w*1.27,v*1.55,Color(Color("021225") if talking else Color("041528"),(.71 if talking else .506)*ink.a))
	if talking:
		for i in 4:
			var y:=1.5+3.*(1.+sin(h.host.clock*21.+i*1.6))*.55
			h.box(-w+6.+i*3.3,-y,1.9,2.*y,ink)
	word(9. if talking else 0.,0.,text,size,ink,1,w*2.-(22. if talking else 6.))
	place()
	h.tags.append(Rect2(p-Vector2(w,v)*SCALE,Vector2(2.*w,2.*v)*SCALE))

func _free(p:Vector2,half:Vector2)->bool:
	if p.y<72.*SCALE or p.x<half.x or p.x>1600.-half.x or p.y>(583. if _seat else 837.):return false
	if absf(p.x-800.)<67.*SCALE and absf(p.y-450.)<55.*SCALE:return false
	if absf(p.x-800.)<212.*SCALE+half.x and p.y<169.:return false
	if p.x<330.*SCALE and p.y<238.*SCALE or p.x<248.*SCALE and p.y>900.-270.*SCALE:return false
	if p.x>1600.-365.*SCALE and p.y>900.-240.*SCALE or p.x>1600.-405.*SCALE and p.y<182.*SCALE:return false
	if not _seat and absf(p.y-436.5)<132. and minf(p.x,1600.-p.x)<202.+half.x:return false
	if _avoid.has_area() and _avoid.grow_individual(half.x,0.,half.x,0.).has_point(p):return false
	return not _occupied(Rect2(p-half,half*2.))

# Project the nose, tail and both wingtips of a close wingman so a
# banking aircraft cannot fly through its own callsign.
const ANCHORS:=[Vector3(-7.32,.46,5.86),Vector3(7.32,.46,5.86),Vector3(0,0,-10.7),Vector3(0,0,10.7)]
func _wing_top(g,u,depth:float)->float:
	if depth>380. or _focal/depth<2.:return INF
	var top:=INF
	for tip in ANCHORS:
		var p:Vector3=g.cam.to_local(u.body.transform*tip)
		if p.z>=0.:return INF
		top=minf(top,CENTER.y+p.y*_focal/p.z)
	return top-2.*_focal/depth-10.*SCALE

func formation(g,seated:=false):
	wing_labels.clear()
	_prepare(g,seated)
	var identity:=sender(h.host.audio)
	var call:String=identity.get("call","")
	if seated and not call:return
	var scan:float=mini(1260,roundi(g.duo.RANGE[h.host.pilot]*1.13) if g.human else g.LOCK_DISTANCE[h.host.plane])
	if _jet.has_area():_cover.append(_jet)
	var candidates:Array[Dictionary]=[]
	for u in g.friends:
		if not u.alive or u.kind!="FALCON" or u.retreat or u.offline:continue
		var talking:bool=u.name_==call
		if seated and not talking:continue
		var depth:float=-g.cam.to_local(u.pos).z
		if depth<=20. or depth>=scan:continue
		var p:Vector2=g.cam.unproject_position(u.pos)
		if not Rect2(14.,69.,1572.,525. if seated else 774.).has_point(p):continue
		if _avoid.has_point(p):continue
		var high:=_wing_top(g,u,depth)
		if is_finite(high):
			var span:=7.32*_focal/depth
			_cover.append(Rect2(p.x-span,high+10.*SCALE,span*2.,p.y+span*.48-high-10.*SCALE))
		candidates.append({"top":high,"p":p,"depth":depth,"rank":depth-(1500. if talking else 0.),"talk":talking,"name":u.name_})
	candidates.sort_custom(func(a,b):return a.rank<b.rank)
	var left:=5
	for f in candidates:
		if left<=0:break
		var p:Vector2=f.p-Vector2(0,clampf(_focal*10./f.depth,16.*SCALE,51.*SCALE))
		p.y=minf(p.y,f.top)
		if not _free(p,Vector2(21,8)*SCALE):continue
		var opacity:=1. if f.talk else 1.-smoothstep(530.,1260.,f.depth)
		if opacity<.08:continue
		var w:=6.4+2.7*(1.-smoothstep(200.,840.,f.depth))
		var alpha:=opacity*.96
		var ink:=Color(PAPER if f.talk else FRIEND,alpha)
		place(p,0.,SCALE)
		path([Vector2(-w,1),Vector2(0,-4),Vector2(w,1),Vector2(w-1,4),Vector2.ZERO,Vector2(1-w,4)],ink,Color(Color("05172a"),.93*alpha),1.4)
		h.draw_circle(Vector2(0,4.3),2.15,Color(INK,alpha),true,-1.,true)
		h.draw_circle(Vector2(0,4.3),1.15,Color(PAPER,alpha),true,-1.,true)
		place()
		var half:float=(54. if f.talk else 44.)*SCALE
		var at:=p-Vector2(0.,18.*SCALE)
		var adjacent:=absf(p.x-800.)<88.*SCALE and absf(p.y-450.)<110.*SCALE
		if (f.talk or not h.host.simple_ui or g.map_open or g.rescue.active or g.time-g.order_at<2.14) and wing_labels.size()<2 and opacity>.37 and not adjacent and (p.y>208.*SCALE or absf(p.x-800.)>half+91.*SCALE) and _free(at,Vector2(half,12.*SCALE)):
			var c:=Color(identity.ink) if f.talk else FRIEND
			_tag(at,f.name,Color(c,sqrt(alpha)),16 if f.talk else 15,f.talk)
			wing_labels.append(f.name)
		h.tags.append(Rect2(p-Vector2(19,8)*SCALE,Vector2(38,16)*SCALE))
		left-=1
	if seated or not g.human or g.detach>0. or g.return_t>0. or g.duo.recall:return
	var depth:float=-g.cam.to_local(g.hero.position).z
	if depth<=18.:return
	var p:Vector2=g.cam.unproject_position(g.hero.position)
	if p.x<91. or p.x>1509. or p.y<69. or p.y>843.:return
	p.y-=clampf(_focal*8./depth,12.*SCALE,85.*SCALE)
	if _free(p,Vector2(46,14)*SCALE):_tag(p,"DUET 07",ICE,15,false)
