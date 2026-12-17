extends "res://hud/ink.gd"
## Direction is taken from the sightline. Text stays relative to the
## controlled unit, including during a free look or a target orbit.
var _edge:GradientTexture2D
var _history:Array[Dictionary]=[]

func _ray(g,pos:Vector3,origin:Vector2,fp:float) -> float:
	var v:Vector3=g.cam.to_local(pos)
	var delta:=Vector2(v.x,-v.y)+(origin-Vector2(800.,450.))*v.z/fp
	if absf(delta.x)+absf(delta.y)<.001: return PI*.5 if v.z>0. else -PI*.5
	return delta.angle()

func _glow(angle:float,hot:bool,pulse:float) -> void:
	if not _edge:
		_edge=GradientTexture2D.new()
		_edge.width=128
		_edge.height=4
		_edge.fill_to=Vector2.RIGHT
		var ramp:=Gradient.new()
		ramp.colors=PackedColorArray([Color("ff203b"),Color("ff183400")])
		_edge.gradient=ramp
	var d:=Vector2.RIGHT.rotated(angle)
	var strength:float=.34+.30*pulse if hot else .20+.17*pulse
	for i in 4:
		var origin:Vector2=[Vector2.ZERO,Vector2(1600,0),Vector2(1600,900),Vector2(0,900)][i]
		var a:=i*PI*.5
		var fade:=strength*(.45+.55*maxf(0.,-d.dot(Vector2.RIGHT.rotated(a))))
		place(origin,a)
		h.draw_texture_rect(_edge,Rect2(0,0,95.,1600. if i%2 else 900.),false,Color(1.,1.,1.,fade))
	place()

func _marker(item:Dictionary,primary:bool,locking:bool,hot:bool,close:float,color:Color,pulse:float) -> void:
	place(item.xy,item.angle+PI*.5,SCALE*(1. if primary else .75))
	var middle:=-PI*.5
	var extent:=.19+.08*close
	var from:=Vector2(0,124)
	var spread:=maxf(.009,extent*close) if locking else extent
	h.draw_arc(from,134.,middle-extent,middle+extent,26,Color(color,(.31 if primary else .18)*(.6+.65*pulse)),12.,true)
	h.draw_arc(from,134.,middle-extent,middle+extent,26,INK,5.,true)
	h.draw_arc(from,134.,middle-spread,middle+spread,26,color,3.,true)
	for sign_ in [-1,1]:
		var edge:float=middle+sign_*(extent+.06)
		h.draw_arc(from,134.,edge-.027,edge+.027,6,color,2.,true)
	if locking:
		var y:=16.-9.*close
		line([Vector2(-12,y),Vector2(0,y-8),Vector2(12,y)],color,3.,true)
		line([Vector2(-8,y+6),Vector2(0,y),Vector2(8,y+6)],Color(color,.44+.56*pulse),2.,true)
	else:
		var y:=close*9.+(pulse*3. if hot else 0.)
		path([Vector2(-16,-6+y),Vector2(0,1+y),Vector2(16,-6+y),Vector2(0,10+y)],color,Color("40101c"),1.5)
		if primary or hot: line([Vector2(-11,-7),Vector2(0,-3),Vector2(11,-7)],PAPER,2.,true)
	place()
	if item.count>1:
		var p:Vector2=item.xy-Vector2.RIGHT.rotated(item.angle)*49.
		h.box(p.x-18,p.y-10,36,20,Color("200e20d9"))
		word(p.x,p.y,"×%d"%item.count,14,PAPER,1)

func _visible(point:Vector2) -> bool:
	if not Rect2(38,124,1524,616).has_point(point): return false
	if point.y>612. and (point.x<285. or point.x>1280.): return false
	if absf(point.y-436.)<90. and (point.x<212. or point.x>1388.): return false
	for area:Rect2 in h.tags:
		if area.grow(15.).has_point(point): return false
	return true

func _slot(g,center:Vector2,dir:Vector2,reach:float,index:int,locking:bool) -> Vector2:
	# Keep the bearing exact. Search radially in small increments until the
	# full chevron fits between the selected target and adjacent captions.
	var size:=(Vector2(absf(dir.y),absf(dir.x))*49.+dir.abs()*(26. if locking else 23.))*(SCALE if not index else .75*SCALE)
	var t:float=h.host.clock
	if _history.size()<=index: _history.append({})
	var prev:=_history[index]
	if prev and prev.id==g.get_instance_id() and t>=prev.t and t-prev.t<.135 and prev.dir.dot(dir)>.95:
		var travel:float=178.*(t-prev.t)
		reach=clampf(reach,prev.radius-travel,prev.radius+travel)
	var limit:=INF
	if absf(dir.x)>.0001: limit=((1597.-size.x if dir.x>0. else size.x+3.)-center.x)/dir.x
	if absf(dir.y)>.0001: limit=minf(limit,((787.-size.y if dir.y>0. else size.y+65.)-center.y)/dir.y)
	var base:=clampf(reach,72.,maxf(72.,limit))
	var best:=base
	var cost:=3
	for i in 2*ceili(maxf(base-72.,limit-base)/7.4)+1:
		var r:float=base+(-(i+1) if i%2 else i)*3.7
		if r<69. or r>limit+3.: continue
		var p:=center+dir*r
		var box:=Rect2(p-size,2.*size)
		if box.intersects(Rect2(0,0,327,171)) or box.intersects(Rect2(1280,631,320,269)) or box.intersects(Rect2(0,630,272,270)): continue
		if h.radio_bounds.has_area() and box.intersects(h.radio_bounds.grow(8.)): continue
		if g.message_time>0 and box.intersects(Rect2(595,83,410,80)): continue
		var occupied:=0
		for tag:Rect2 in h.tags:
			if box.intersects(tag.grow(6.)):
				occupied=2 if tag.size.x>113. else 1
				break
		if minf(p.x,1600.-p.x)<215.+size.x and absf(p.y-436.)<91.+size.y: occupied=maxi(1,occupied)
		if occupied<cost:
			best=r
			cost=occupied
			if not cost: break
	_history[index]={"id":g.get_instance_id(),"radius":best,"t":t,"dir":dir}
	return center+dir*best

func _directions(g,list:Array,locking:bool,hot:bool,near:bool,amount:float,color:Color,pulse:float,seat:bool) -> void:
	var fp:=450./tan(deg_to_rad(g.cam.fov*.5))
	var origin:Vector2=g.cam.unproject_position(g.pos)
	if g.cam.is_position_behind(g.pos) or not origin.is_finite() or absf(origin.x-800.)>512. or absf(origin.y-450.)>288.:
		origin=Vector2(800.,432. if seat else 558.)
	if near: _glow(_ray(g,list[0],origin,fp),hot,pulse)
	var center:=origin.clamp(Vector2(688.,405.),Vector2(912.,607.5))
	var rx:=minf(440.,fp*.53)
	var ry:=230. if seat else 260.
	var mid:=416. if seat else 471.5
	var d:=clampf((center.y-mid)/ry,-.89,.89)
	var marks:Array[Dictionary]=[]
	var rings:Array[Vector2]=[]
	for pos:Vector3 in list:
		var a:=_ray(g,pos,origin,fp)
		var direction:=Vector2.RIGHT.rotated(a)
		var j:=direction.x/rx
		var k:=direction.y/ry
		var reach:=(sqrt(k*k+j*j*(1.-d*d))-d*k)/(j*j+k*k)
		var xy:=_slot(g,center,direction,reach,marks.size(),locking)
		var merged:=false
		for m in marks:
			if xy.distance_to(m.xy)<65.:
				m.count+=1
				merged=true
				break
		if not merged: marks.append({"xy":xy,"angle":a,"count":1})
		if g.cam.to_local(pos).z>=-.5: continue
		var p:Vector2=g.cam.unproject_position(pos)
		if not _visible(p) or p.distance_to(center)<55. or rings.any(func(o):return o.distance_to(p)<33.): continue
		rings.append(p)
	for p in rings:
		if marks.any(func(m):return p.distance_to(m.xy)<48.): continue
		if locking:
			for a in [0.,PI]:
				h.draw_arc(p,17.,a-.68,a+.68,18,INK,4.2,true)
				h.draw_arc(p,17.,a-.68,a+.68,18,Color(color,.64+.36*pulse),2.2,true)
		else:
			var radius:=12.7 if hot else 9.54
			for i in 3:
				var a:=TAU*i/3.
				line([p+Vector2(-.42,-.25).rotated(a)*radius,p+Vector2.UP.rotated(a)*radius,p+Vector2(.42,-.25).rotated(a)*radius],color,2.,true)
	for i in range(marks.size()-1,-1,-1): _marker(marks[i],i==0,locking,hot,amount,color,pulse)

# Return true if a contact occupies the warning band.
func show(g,seat:bool) -> bool:
	var near:bool=not g.incoming.is_empty()
	var far=g.get("inbound")
	var locking:bool=not near and not far
	if locking and (not g.lock_warning or not g.lock_warning.alive):
		_history.clear()
		return false
	var pos:Vector3=g.warning_pos if near else g.aim(g.lock_warning) if locking else far.pos
	var delta:Vector3=pos-g.pos
	var meters:float=delta.length() if locking or near else far.distance
	var eta:float=g.warning_eta if near else 0. if locking else far.eta
	var hot:=near and (eta<1.25 or meters<340.)
	var color:=Color("ffad40") if locking else Color("ff4e44") if hot else Color("ff5565")
	var pulse:=.5+.5*sin(h.host.clock*TAU*(2.35 if hot else 1.8 if locking else 1.45)) if h.host.hud_shake else .5
	var progress:=clampf(g.lock_progress,0.,1.) if locking else 1.-smoothstep(.15,2.75,eta)
	_directions(g,g.incoming if near else [pos],locking,hot,near,progress,color,pulse,seat)
	var call:="WARNING" if locking else "MISSILE  ×%d"%g.incoming.size() if near else "INBOUND"
	var label:="被锁定" if locking else "导弹来袭" if near else "导弹接近"
	var value:="%d%%"%floori(progress*100.) if locking else "%.1fs"%clampf(eta,.1,99.)
	var urgent:=locking or near
	place(Vector2(800.,226. if seat else 814.),0.,SCALE)
	wash(0,0,189,38,Color("140e1ea8"))
	for side in [-1.,1.]:
		var x:float=side*88.
		line([Vector2(x+side*32,-16),Vector2(x,-16),Vector2(x-side*8,3),Vector2(x+side*24,3)],color,1.75,true)
		for i in (3 if urgent else 2):
			var p:float=side*(101.+i*10.)
			h.bar(Vector2(p,-14),Vector2(p-side*6.,1),Color(color,(1.-i*.17)*(.52+.48*pulse)),3.3)
	word(0,-7,call,23,Color("ff9486") if urgent and pulse>.79 else color,1,150.)
	word(-7,16,label+"  "+bearing(g,delta),14,PAPER,2,126.)
	h.bar(Vector2(0,10),Vector2(0,22),Color("f5fdffd6"))
	word(8,16,distance(meters)+"    "+value,15,PAPER,0,121.)
	if urgent:
		var fill:=progress if locking else clampf(1.-eta/2.75,0.,1.)
		h.box(-94,28,188,3,Color("001625e6"))
		h.box(-94,28,188*fill,2.6,color)
	place()
	return true
