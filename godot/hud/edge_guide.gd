extends "res://hud/ink.gd"
## The selected contact has one guide, in camera space. A contact hidden by
## the report or the scope still has a precise pixel; displaced pointers aim
## back to that pixel, while a true off-screen target keeps its bearing.
const CENTER:=Vector2(800.,450.)
const BOUNDS:=Rect2(0,0,1600,900)
const SPANS:=[9.4,8.5,10.6,7.4]
const GOLD:=Color("ffdf82")
const MIDNIGHT:=Color("021626")
const CHART=preload("res://hud/valley.gd")
var active:=false
var area:=Rect2()
var point:=Vector2.ZERO
var angle:=0.
var degrees:=0
var rear:=false
var obscured:=false
var flag:=""
var returning:=0.
var progress:=0.
var caption:=""
var reading:=""
var tint:=MINT
var projected:=Vector2.ZERO
var radius:=0.
var mirrors:Array[Rect2]=[]
var scope:=Rect2()
var _seat:=false
var _small:=false
var _narrow:=false
var _source:=-1
var _selected_at:=-1.
var _phase:=-1
var _previous:=-INF
var _rear:Dictionary={}
var _since:=-1.
var _enter:=-1.
var _elbow:=0.
var _wing:Dictionary={}
var _jet:=Rect2()
var _rack:=Vector2.ZERO
var _map:=Vector2.ZERO
var _report:=Vector2.ZERO
var _band:=0.
var _margin:=0.
var _fp:=0.
var _clock:=0.
var _last_frame:=0.
var _enabled:=false
var _marked:=false

func clear():
	_source=-1
	_previous=-INF
	_rear={}
	_wing={}
	_elbow=0.
	_since=-1.
	_enter=-1.
	active=false
	area=Rect2()
	returning=0.
	_enabled=false
	mirrors.clear()

# Smooth only inside the twelve degree rear cone. On a direct crossing,
# retain turn direction through the +/-PI discontinuity; outside, track the
# current view exactly regardless of roll, camera zoom or head movement.
func rear_bearing(local:Vector3,now:float,quiet:bool)->float:
	var xy:=Vector2(local.x,-local.y)
	var raw:=xy.angle()
	if local.z<=0.:
		_rear={}
		return raw
	var v:=xy/local.z
	var r:=atan(v.length())
	var hold:=deg_to_rad(2. if quiet else 1.4)
	var cone:=deg_to_rad(12.)
	var dt:float=now-_rear.get("at",-INF)
	if not _rear or dt<0. or dt>=.18 or v.distance_to(_rear.xy)>tan(deg_to_rad(14.)):
		_rear={"at":now,"xy":v,"r":r,"angle":PI*.5 if r<=hold else raw,"turn":-1.}
		return _rear.angle
	var from:float=_rear.r
	_rear.at=now
	_rear.xy=v
	_rear.r=r
	if r>=cone:_rear.angle=raw
	elif r>hold and dt>0.:
		var error:float=wrapf(raw-_rear.angle,-PI,PI)
		if absf(error)>PI-.16 and error*_rear.turn<0.:error+=_rear.turn*TAU
		if error*_rear.turn<0. and absf(error)<.015*(1.-smoothstep(deg_to_rad(11.),cone,r)):return _rear.angle
		if absf(error)>.02:_rear.turn=signf(error)
		var step:float=(11. if quiet else 15.)*dt*smoothstep(hold,hold+.032,r)
		var start:=maxf(from,hold)
		var leave:float=absf(error)*(r-start)/(cone-start) if r>start else 0.
		var limit:=maxf(step,leave)
		_rear.angle=raw if absf(error)<=limit else wrapf(_rear.angle+signf(error)*limit,-PI,PI)
	return _rear.angle

func _handoff(g):
	returning=0.
	if not h.host.hud_shake:
		_since=-1.
		_enter=-1.
	elif active:
		if _since<0. or _enter>=0.:_since=_clock
		_enter=-1.
	elif _since>=0.:
		if _enter<0.:
			if _clock-_since<.16:
				_since=-1.
				return
			_enter=_clock
		var age:=_clock-_enter
		if age>=.36:
			_enter=-1.
			_since=-1.
		elif progress<=0. and not _seat and g.detach<=0. and g.return_t<=0. and not g.duo.recall and not g.tracking and g.tracker.look<.1:
			returning=1.-smoothstep(0.,.36,age)

# Both mirrors and the swinging pendant live in a separate cockpit viewport.
# Project their current outlines through its own lens.
func _outline(inv:Transform3D,points):
	var rect:=Rect2()
	var first:=true
	for vertex:Vector3 in points:
		var v:=inv*vertex
		if v.z>=-.06:continue
		var p:=CENTER+Vector2(v.x,-v.y)*900./-v.z
		rect=Rect2(p,Vector2.ZERO) if first else rect.expand(p)
		first=false
	if not first and rect.intersects(BOUNDS):mirrors.append(rect.intersection(BOUNDS).grow(4.))

func _cabin(g):
	if not g.has_meta("sky_seat"):return
	var seat=g.get_meta("sky_seat")
	if not seat or not seat.view:return
	var inv:Transform3D=seat.view.transform.affine_inverse()
	if seat.mirrors:
		for pane in seat.mirrors.bounds:_outline(inv,pane)
	if seat.charm and seat.charm.mesh:
		var b:AABB=seat.charm.mesh.get_aabb()
		var corners:=PackedVector3Array()
		for j in 8:corners.append(seat.charm.transform*b.get_endpoint(j))
		_outline(inv,corners)

func _layout(g):
	var window:=Vector2(h.get_window().size)
	var factor:=clampf(minf(window.x/1410.,window.y/850.),.58,1.74)
	_small=window.x/factor<1060. or window.y/factor<690.
	_narrow=window.x/factor<760.
	_band=657. if _seat else 900.-(58. if _small else 81.)*SCALE
	_margin=clampf(1600.*.093,91.*SCALE,143.*SCALE)+(102. if _small else 132.)*SCALE
	_rack=BOUNDS.size if _seat else BOUNDS.size-Vector2(364 if _small else 412,261 if _small else 298)*SCALE
	_map=Vector2(0,900) if _seat else Vector2((264 if _small else 318)*SCALE,900.-(248 if _small else 305)*SCALE)
	var strip:bool=g.mission==1 or g.recon and g.recon.alive or g.phase>=6
	var guard:bool=g.target.armor>0. and g.target!=g.boss
	var report_end:=((72. if _small else 83.)+(39. if strip else 0.)+(96. if guard else 0.))*SCALE
	_report=Vector2(284.,90. if g.boss else 55.)*SCALE if _seat else Vector2((305. if _small else 344.)*SCALE,report_end)
	_jet=Rect2()
	scope=Rect2()
	if _seat:
		_cabin(g)
		return
	var chart=h.ground_ui._scope if g.mission==1 else h.air_chart
	# Keep the animated map reserved during its closing frames too.
	if g.map_open or chart._zoom>.01:scope=Rect2(18,510,493,379)
	if g.human or g.detach>0. or g.return_t>0. or g.duo.recall or not g.hero.visible:return
	var depth:float=-g.cam.to_local(g.hero.position).z
	if depth<=10.:return
	var p:Vector2=g.cam.unproject_position(g.hero.position)
	var k:=_fp/depth
	var span:float=k*SPANS[h.host.plane]
	_jet=Rect2(p-Vector2(span,k*3.),Vector2(span*2.,8.6*k))

func _mirror(p:Vector2,margin:=Vector2.ZERO)->bool:
	for slot in mirrors:
		if Rect2(slot.position-margin,slot.size+margin*2.).has_point(p):return true
	return false

func _under_map(p:Vector2,x:float,y:float)->bool:
	return scope.has_area() and scope.grow_individual(x,y,x,y).has_point(p)

func _over_jet(p:Vector2,r:float,half:float)->bool:
	return _jet.has_area() and _jet.grow_individual(r,half,r,half).has_point(p)

func _allowed(p:Vector2)->bool:
	if p.x<86.*SCALE or p.x>1600.-86.*SCALE:return false
	if p.y<(maxf(114.*SCALE,_report.y+48.*SCALE) if p.x<_report.x+86.*SCALE else 114.*SCALE):return false
	if p.y>(_band-60.*SCALE if _seat else 900.-67.*SCALE):return false
	if p.x>_rack.x and p.y>_rack.y or not _narrow and p.x<_map.x and p.y>_map.y:return false
	if not _seat and absf(p.y-436.5)<139.*SCALE and minf(p.x,1600.-p.x)<_margin-.001:return false
	if absf(p.x-800.)<174.*SCALE and (absf(p.y-450.)<90.*SCALE or p.y<160.*SCALE or p.y>_band-45.*SCALE):return false
	return not _under_map(p,86.*SCALE,50.*SCALE) and not _over_jet(p,84.*SCALE,45.*SCALE) and not _mirror(p,Vector2(86,49)*SCALE)

func _avoid_glass(g):
	if not _mirror(point,Vector2(86,49)*SCALE):return
	var xs:=[point.x]
	var ys:=[point.y]
	var stops:=mirrors.duplicate()
	if scope.has_area():stops.append(scope)
	stops.append(Rect2(Vector2.ZERO,_report))
	if not g.cam.is_position_behind(g.pos+g.front*1800.):
		var aim:Vector2=g.cam.unproject_position(g.pos+g.front*1800.)
		stops.append(Rect2(aim-Vector2(38,15),Vector2(76,30)))
	for stop:Rect2 in stops:
		var region:=stop.grow_individual(86.*SCALE+1.,49.*SCALE+1.,86.*SCALE+1.,49.*SCALE+1.)
		xs.append_array([region.position.x,region.end.x])
		ys.append_array([region.position.y,region.end.y])
	var best:=INF
	var free:=point
	for x in xs:
		for y in ys:
			var v:=Vector2(x,y)
			var d:=v.distance_squared_to(point)
			if d>=best or not _allowed(v):continue
			free=v
			best=d
	point=free

func _slab(edges:Array,p:Vector2,q:Vector2,r:float):
	var span:=84.*SCALE
	if maxf(p.x,q.x)+r<point.x-span or minf(p.x,q.x)-r>point.x+span:return
	var top:=p.y
	var bottom:=q.y
	if absf(p.x-q.x)>.1:
		top=p.y+(q.y-p.y)*clampf((point.x-span-r-p.x)/(q.x-p.x),0.,1.)
		bottom=p.y+(q.y-p.y)*clampf((point.x+span+r-p.x)/(q.x-p.x),0.,1.)
	edges.append(Vector2(minf(top,bottom)-r-62.*SCALE,maxf(top,bottom)+r+35.*SCALE))

func _avoid_flight(g):
	var slabs:=[]
	for u in g.friends:
		if not u.alive or u.kind!="FALCON" or u.retreat or not is_instance_valid(u.body):continue
		var depth:float=-g.cam.to_local(u.pos).z
		if depth<=20. or depth>380. or _fp/depth<2.:continue
		var p:Vector2=g.cam.unproject_position(u.pos)
		if not BOUNDS.has_point(p) or _mirror(p):continue
		var k:=_fp/depth
		if absf(point.x-p.x)>90.+14.*k:continue
		var rot:Basis=u.body.global_basis.orthonormalized()
		var nose:Vector2=g.cam.unproject_position(u.pos+rot.z*10.7)
		var tail:Vector2=g.cam.unproject_position(u.pos-rot.z*10.7)
		var left:Vector2=g.cam.unproject_position(u.pos+rot*Vector3(-7.32,.46,5.86))
		var right:Vector2=g.cam.unproject_position(u.pos+rot*Vector3(7.32,.46,5.86))
		_slab(slabs,nose,tail,k*2.2)
		_slab(slabs,left,right,k*1.4)
	if (g.human or g.detach>0. or g.return_t>0.) and g.pilot.visible:
		var depth:float=-g.cam.to_local(g.pilot.position).z
		if depth>.1:
			var unit:=_fp*smoothstep(.14,.64,1.-g.pilot.seal)/depth
			var p:Vector2=g.cam.unproject_position(g.pilot.position)
			if absf(p.x-point.x)<90.*SCALE+(.76 if h.host.pilot else .54)*unit:
				slabs.append(Vector2(p.y-unit-54.*SCALE,p.y+unit+32.*SCALE))
			for arm in g.magic.arms:
				var gem:MeshInstance3D=arm[1]
				if not gem.is_visible_in_tree():continue
				var z:float=-g.cam.to_local(gem.global_position).z
				if z<=.1:continue
				var at:Vector2=g.cam.unproject_position(gem.global_position)
				_slab(slabs,at,at,3.*SCALE+_fp*gem.global_basis.x.length()*1.36/z)
	var lo:=point.y
	var hi:=point.y
	for i in slabs.size():
		var before:=hi-lo
		for s:Vector2 in slabs:
			if lo<s.y and hi>s.x:
				lo=minf(lo,s.x)
				hi=maxf(hi,s.y)
		if before==hi-lo:break
	if lo!=hi:
		var sticky:bool=_wing and _clock-_wing.at<.16 and absf(_wing.x-point.x)<96.*SCALE
		var above:bool=point.y-lo<=hi-point.y+(_wing.side*50.*SCALE if sticky else 0.)
		for y in [lo,hi] if above else [hi,lo]:
			if absf(y-point.y)>158.*SCALE or not _allowed(Vector2(point.x,y)):continue
			_wing={"at":_clock,"side":1 if y==lo else -1,"x":point.x}
			point.y=y
			return
	_wing={}

func _shift(g):
	if _over_jet(point,41.*SCALE,41.*SCALE):
		var sx:=point.x-800.
		if not _elbow or absf(sx)>=36.*SCALE:_elbow=signf(sx) if absf(sx)>.01 else -1.
		var room:=800.-_map.x if _elbow<0. else _rack.x-800.
		var span:=_jet.size.x*.5
		if room>=span+25.*SCALE:point.x=800.+_elbow*minf(room,span+52.*SCALE)
		else:
			point.x=800.+_elbow*minf(span*.67,800.-93.*SCALE)
			point.y=minf(point.y,_jet.position.y-55.*SCALE)
	else:_elbow=0.
	if point.x>_rack.x:point.y=minf(point.y,_rack.y)
	if not _narrow and point.x<_map.x and point.y>_map.y:point.x=_map.x
	point.x=clampf(point.x,86.*SCALE,1600.-86.*SCALE)
	point.y=clampf(point.y,_report.y+48.*SCALE if point.x<_report.x+86.*SCALE else 114.*SCALE,_band-60.*SCALE if _seat else 900.-67.*SCALE)
	if _under_map(point,86.*SCALE,50.*SCALE):
		var above:=scope.position.y-54.*SCALE
		var beyond:=scope.end.x+88.*SCALE
		if above>_report.y+51.*SCALE and (point.y-above<=beyond-point.x or _over_jet(Vector2(beyond,point.y),40.,40.)):point.y=above
		else:point.x=beyond
	if not _seat and not _narrow and absf(point.y-436.5)<139.*SCALE:point.x=clampf(point.x,_margin,1600.-_margin)
	if mirrors:_avoid_glass(g)
	_avoid_flight(g)
	if obscured and point.distance_to(projected)>1.:angle=point.angle_to_point(projected)

func prepare(g,seat:bool):
	var u=g.target
	if g.mission==2 or not u or not u.alive or u.offline or g.cut or g.down or g.pass_cam.active or seat and g.seat.panel>.88:
		clear()
		return
	var id:int=u.get_instance_id()
	if id!=_source or _phase!=g.phase or g.time<_previous or g.time-_previous>.18:clear()
	# The original guide filters the view once per rendered frame.
	# Physics advances in fixed ticks, which may straddle the frame.
	var frame_dt:float=h.host.page_time-_last_frame
	if id!=_source:
		_clock=0.
		_selected_at=_clock
	elif g.time>_previous:
		_clock+=frame_dt if frame_dt>0. and frame_dt<.18 else g.time-_previous
	_last_frame=h.host.page_time
	_source=id
	_phase=g.phase
	_previous=g.time
	_seat=seat
	_enabled=true
	mirrors.clear()
	_fp=450./tan(deg_to_rad(g.cam.fov*.5))
	_layout(g)
	var world:Vector3=g.aim(u)
	var local:Vector3=g.cam.to_local(world)
	var depth:=-local.z
	var xy:=Vector2(local.x,-local.y)
	projected=CENTER+xy*_fp/maxf(.001,absf(depth))
	radius=clampf(_fp*u.radius*1.22/depth,25.,91.8) if depth>.25 else 0.
	rear=depth<0.
	degrees=90 if absf(depth)<.03 else roundi(rad_to_deg(atan2(xy.length(),depth)))
	if not rear:_rear={}
	var floor_y:=_band-46.*SCALE if seat else 900.-110.*SCALE
	active=depth<.25 or projected.x<72.*SCALE or projected.x>1600.-72.*SCALE or projected.y<93.*SCALE or projected.y>floor_y
	angle=rear_bearing(local,_clock,not h.host.hud_shake) if active else xy.angle()
	var ray:=Vector2.from_angle(angle)
	var limit_y:=maxf(92.7,_band-450.-76.*SCALE) if seat and ray.y>0. else 284.4
	point=CENTER+ray/(ray/Vector2(576.,limit_y)).length() if active else projected
	var room:=0. if active else radius+16.*SCALE
	if point.x<_report.x+room and point.y<_report.y+room:
		point=Vector2(clampf(point.x,_margin-41.*SCALE if not _narrow else 86.*SCALE,_report.x-28.*SCALE),_report.y+48.*SCALE)
		active=true
	if not active:
		active=_mirror(projected) or _under_map(projected,maxf(137.*SCALE,radius+19.*SCALE),radius+55.*SCALE) or point.x>_rack.x and point.y>_rack.y or not _narrow and point.x<_map.x and point.y>_map.y
	obscured=active and depth>.25 and BOUNDS.has_point(projected)
	progress=0. if g.human or g.duo.recall or u.retreat else clampf(g.lock,0.,1.)
	# The acquisition ring grows whenever the sight starts a fresh capture.
	if depth>.25 and not active:
		var span:float=_fp*u.radius/depth
		var pulse:=1.-smoothstep(0.,1.,progress) if progress>0. else 1.-smoothstep(0.,.32,_clock-_selected_at)
		radius=(clampf(span*1.10,17.*SCALE,81.) if seat else clampf(span*1.22,23.*SCALE,91.8))+16.*SCALE*pulse
	_marked=g.human and g.duo.mark==u and g.duo.window>0.
	var elite:bool=u.important or u.kind=="CROWN"
	tint=Color("edc3ff") if elite else ICE if g.terrain_seen and g.pos.distance_to(world)<=g.lock_range else GOLD
	if not g.human:tint=GOLD if progress>=1. else Color("ffcd77") if u.kind=="CROWN" else Color("edc3ff") if elite else Color("ff9a88") if u.drain else MINT
	if _marked:tint=GOLD
	flag="LOCK" if progress>=1. else "REAR" if rear else "" if _seat or _narrow or obscured else "TGT"
	caption="破界 "+clock(g.duo.window) if _marked else (CHART.name_of(u,true) if g.mission==1 else h.short_call(u).replace("CORSAIR","CRSR"))
	reading=distance(g.pos.distance_to(world))
	_handoff(g)
	area=Rect2()
	if active:
		_shift(g)
		area=Rect2(point-Vector2(87.,23.)*SCALE,Vector2(174.,70.)*SCALE)
	else:
		_elbow=0.
		_wing={}

func reserve():
	if not active:return
	h.tags.append(area)
	h.chant.reserve(area)

func _tips():
	var alpha:=sqrt(returning)*.93
	for s in [-1.,1.]:
		var x:float=s*(radius+SCALE*(3.+19.*returning*returning))
		var p:=projected+Vector2(x,0)
		if p.x<14. or p.x>1586.:continue
		place(p,0.,SCALE)
		path([Vector2.ZERO,Vector2(s*9,-7),Vector2(s*6,0),Vector2(s*9,7)],Color(tint,alpha),Color(MIDNIGHT,alpha),1.85)
	place()

func show(_g):
	if not _enabled:return
	if not active:
		if returning>0.:_tips()
		return
	var fill:=Color("ffdd8b") if rear and progress<1. else tint
	place(point,0.,SCALE)
	wash(0,0,82.,31.,Color("011427ac"))
	if progress>0.:
		h.draw_arc(Vector2.ZERO,19.,0.,TAU,56,MIDNIGHT,4.5,true)
		h.draw_arc(Vector2.ZERO,19.,-PI*.5,-PI*.5+TAU*progress,56,tint,2.5,true)
	place(point,angle,SCALE)
	var tip:=14. if progress else 19.
	var back:=8. if progress else 11.
	path([Vector2(tip,0),Vector2(-back,back),Vector2(-back*.34,0),Vector2(-back,-back)],tint,MIDNIGHT,2.65)
	line([Vector2(-back+2,-back+2),Vector2(tip-3,0),Vector2(-back+2,back-2)],PAPER,1.4)
	if rear:
		var feather:=[Vector2(-17,-9),Vector2(-12,0),Vector2(-17,9)]
		line(feather,MIDNIGHT,5.)
		line(feather,fill,2.4)
	place(point,0.,SCALE)
	if flag:
		var width:=34. if flag=="TGT" else 43.
		var x:=-24.-width
		path([Vector2(x,-9),Vector2(-24,-9),Vector2(-24,5),Vector2(-28,9),Vector2(x,9)],fill if flag!="TGT" else MIDNIGHT,MIDNIGHT)
		word(x+width*.5,.4,flag,13,MIDNIGHT if flag!="TGT" else tint,1,width-2.,false)
	if not (_seat or _narrow or obscured):word(25.,0,"%d°"%degrees,16,PAPER)
	var nw:=_digits.get_string_size(caption,0,-1,15).x
	var rw:=maxf(50.,ceilf(_digits.get_string_size(reading,0,-1,15).x))
	var half:=clampf(ceilf((nw+rw+33.)*.5),61.,83.)
	var split:=half-rw-13.
	path([Vector2(-half,22),Vector2(half,22),Vector2(half,38),Vector2(half-6,44),Vector2(-half,44)],Color("041727e8"),Color("e6faff55"))
	h.box(-half,22,2.5,22,tint)
	h.box(split,27,1,12,Color("c8f1ff8a"))
	word((-half+split+2.)*.5,33.35,caption,15,tint,1,split+half-11.,not _marked)
	word((half+split)*.5,33.35,reading,15,PAPER,1,rw)
	place()
