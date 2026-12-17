extends RefCounted
## Orthographic track and telemetry projection. Segment breaks belong to
## the recorder, so changing the angle or time cannot rejoin a cut.
const JET:=Color("63efff")
const SPELL:=Color("ff91bc")
const GOLD:=Color("ffcf78")
const PAPER:=Color("edfaff")
const VIEW:=Rect2(65,188,1089,464)
const PLOT:=Rect2(537,739,970,62)
const Frame=preload("res://hud/wing_review.gd")
const SILHOUETTE:=[0,-1.28,.14,-.79,.19,-.43,.84,.36,.84,.5,.22,.36,.21,.65,.39,.9,.39,1,.07,.9,0,.79,-.07,.9,-.39,1,-.39,.9,-.21,.65,-.22,.36,-.84,.5,-.84,.36,-.19,-.43,-.14,-.79]
var _origin:=Vector2.ZERO
var _scale:=1.
var _base:=0.
var _ce:=1.
var _se:=0.
var _c:=1.
var _s:=0.
var _leg:=PackedInt32Array()
var _points:=PackedVector2Array()
var _floor:=PackedVector2Array()
var _fit_key:=[]
var _timeline_key:=[]
var _curves:=[]
var _zero:=0.
var _scale_y:=1.
var _curve_ground:=0.
var _viewport:=VIEW

static func tint(event:Array)->Color:
	if event.size()>=5:return Frame.LOST
	if event[2]:return GOLD
	if "脱离" in event[1]:return SPELL
	return JET

static func at(b,t:float) -> Dictionary:
	var i:int=b._index(t)
	var a=b.history[i]
	var n=b.history[mini(i+1,b.history.size()-1)]
	var f:=0. if n.cut_ else clampf((t-a.t)/maxf(.00001,n.t-a.t),0.,1.)
	var stats:=PackedFloat32Array()
	for j in 6:
		if j==2:stats.append(wrapf(rad_to_deg(lerp_angle(deg_to_rad(a.stats[j]),deg_to_rad(n.stats[j]),f)),-180.,180.))
		else:stats.append(lerpf(a.stats[j],n.stats[j],f))
	var pose:Basis=(a.partner if a.human else a.jet).basis.orthonormalized()
	var end:Basis=(n.partner if n.human else n.jet).basis.orthonormalized()
	return {"pos":a.position.lerp(n.position,f),"human":a.human,"stats":stats,"high":lerpf(a.high_g,n.high_g,f),"rot":pose.slerp(end,f),"section":a.section}

func _project(v:Vector3) -> Vector2:
	return Vector2(v.x*_c-v.z*_s,(v.x*_s+v.z*_c)*_se-v.y*_ce)

func _world(v:Vector3) -> Vector2:return _origin+_project(v)*_scale

func _fit(b) -> void:
	var first:int=b._index(b.cursor-9.) if b.detail else 0
	var last:int=b._index(b.cursor+9.) if b.detail else b.history.size()-1
	if b.detail and first<last and b.history[first].t<b.cursor-9.:first+=1
	var key:=[b.history.front().get_instance_id(),first,last,b.orbit,_viewport,b.zoom]
	if key==_fit_key:return
	_fit_key=key
	_ce=cos(b.orbit.y)
	_se=sin(b.orbit.y)
	_c=cos(b.orbit.x)
	_s=sin(b.orbit.x)
	var lo:=Vector2(INF,INF)
	var hi:=-lo
	var far:=-INF
	_base=INF
	_leg.clear()
	var stride:=maxi(1,(last-first)/1950)
	for i in range(first,last+1):
		var row=b.history[i]
		if i!=last and (i-first)%stride and not row.cut_ and not b.history[i+1].cut_ and row.human==b.history[i-1].human and row.human==b.history[i+1].human:continue
		_leg.append(i)
		var p:=_project(row.position)
		lo=lo.min(p)
		hi=hi.max(p)
		far=maxf(far,p.y+row.position.y*_ce)
		_base=minf(_base,row.position.y)
	var span:=maxf(240.,maxf(hi.x-lo.x,hi.y-lo.y))
	_base=maxf(0.,_base-span*.076)
	hi.y=maxf(hi.y,far-_base*_ce)
	_scale=minf(_viewport.size.x*.78/maxf(hi.x-lo.x,220.),_viewport.size.y*.74/maxf(hi.y-lo.y,160.))/clampf(b.zoom,.9,5.)
	_origin=_viewport.get_center()+Vector2(0,_viewport.size.y*.01)-(lo+hi)*(_scale*.5)
	_points.resize(_leg.size())
	_floor.resize(_leg.size())
	for j in _leg.size():
		var v:Vector3=b.history[_leg[j]].position
		_points[j]=_world(v)
		_floor[j]=_points[j]+Vector2(0,(v.y-_base)*_ce*_scale)

# Clip infinite grid lines in screen space; the board is a sub-region of
# the main canvas, without another viewport or any off-screen render pass.
func _line(ui,a:Vector2,d:Vector2,color:Color,w:float,bound:=INF):
	var r:=_viewport
	var low:=-bound
	var high:=bound
	for i in 2:
		if absf(d[i])<.00001:
			if a[i]<r.position[i] or a[i]>r.end[i]:return
			continue
		var u:float=(r.position[i]-a[i])/d[i]
		var v:float=(r.end[i]-a[i])/d[i]
		low=maxf(low,minf(u,v))
		high=minf(high,maxf(u,v))
	if high>low:ui.bar(a+d*low,a+d*high,color,w)

func _grid(ui):
	var raw:=minf(115.,_viewport.size.x*.128)/_scale
	var power:=pow(10.,floorf(log(raw)/log(10.)))
	var step:=power
	for unit in [1.,2.,5.,10.]:
		step=power*unit
		if step>=raw*.70:break
	var gap:=step*_scale
	var middle:=_viewport.get_center()
	var m:=middle-_origin
	var local:=Vector2(m.x,(m.y+_base*_ce*_scale)/_se)
	var center:=Vector2(local.x*_c+local.y*_s,local.y*_c-local.x*_s)
	var axis:=[Vector2(_c,_s*_se),Vector2(-_s,_c*_se)]
	var span:=_viewport.size.length()*.51/_se
	for k in 2:
		for i in range(floori((center[k]-span)/gap),ceili((center[k]+span)/gap)+1):
			_line(ui,middle+axis[k]*(i*gap-center[k]),axis[1-k],Color("89c9eb20") if i%5 else Color("7dd6f43f"),.55)
	var n:=Vector2(_s,-_c*_se).normalized()
	var p:=Vector2(_viewport.end.x-49,_viewport.position.y+60)
	ui.draw_arc(p,28.,0.,TAU,64,Color("80bacc85"),.94,true)
	ui.draw_colored_polygon([p+n*22.,p-n*12.+n.orthogonal()*7.6,p-n*7.,p-n*12.-n.orthogonal()*7.6],Color("d4faff"))
	var label:=p+n*38.
	Frame._number(ui,label.x,label.y+5,"N",15,PAPER,1)
	var foot:=Vector2(_viewport.position.x+21.,_viewport.end.y-19.)
	ui.draw_polyline([foot-Vector2(0,6),foot,foot+Vector2(gap,0),foot+Vector2(gap,-6)],Color("a4d0e7"),.96,true)
	Frame._number(ui,foot.x,foot.y-11,String.num(step*.001,2).trim_suffix(".0")+" km" if step>=1000. else String.num(step,2).trim_suffix(".0")+" m",15,Color("c3deee"))

func _gates(ui,b):
	if _scale<.022 or _scale>1.5:return
	var lines:=[[Vector3(-259,185,0),Vector3(259,185,0)]]
	for side in [-1,1]:
		lines.append_array([[Vector3(0,257,0),Vector3(side*318,292,0)],[Vector3(side*202,266,0),Vector3(side*226,-237,0)],[Vector3(side*183,-237,0),Vector3(side*265,-237,0)]])
	for i in 3:
		var pos:Vector3=b.game.gates.CENTERS[i]
		var lit:bool=b.events.any(func(e):return e.size()==4 and e[3].has("index") and e[3].index==i and e[0]<=b.cursor+.0001)
		for ends in lines:
			var a:=_world(pos+ends[0])
			var y:=_world(pos+ends[1])
			_line(ui,(a+y)*.5,(y-a)*.5,GOLD if lit else Color("f09fa981"),maxf(1.1,_scale*18.),1.)

func _glyph(ui,k):
	var pos:=_world(k.pos)
	var col:=SPELL if k.human else JET
	var scale_:=minf(28.,_viewport.size.y*.06)
	for j in range(11,0,-1):ui.draw_circle(pos,j*scale_*.14,Color(col,.06),true,-1.,true)
	if k.human:
		ui.draw_circle(pos,scale_*.49,col,true,-1.,true)
		ui.draw_circle(pos,scale_*.25,PAPER,true,-1.,true)
	var shapes:=[[-.2,-.59,0,-1.25,.2,-.59]] if k.human else [SILHOUETTE,[0,-.7,.09,-.22,0,.43,-.09,-.22]]
	for j in shapes.size():
		var shape=shapes[j]
		var points:=PackedVector2Array()
		for i in range(0,shape.size(),2):points.append(pos+_project(k.rot*Vector3(shape[i],0.,shape[i+1]))*scale_)
		if Geometry2D.triangulate_polygon(points).size()>0:ui.draw_colored_polygon(points,Color("3881a6") if j else Color("e9ffff"))
		points.append(points[0])
		ui.draw_polyline(points,Color("02192b"),.42 if j else 1.2,true)
	for i in 4:ui.draw_arc(pos,scale_*1.35,i*PI*.5-.21,i*PI*.5+.21,14,col,1.4,true)

# A turning flight path can cross itself. Independent vertical strips avoid
# trying to triangulate a self-intersecting curtain as a concave polygon.
func _strip(path:PackedVector2Array,foot:PackedVector2Array)->Array:
	var idx:=PackedInt32Array()
	var verts:=PackedVector2Array()
	verts.resize(path.size()*2)
	for i in path.size():
		var j:=i*2
		verts[j]=path[i]
		verts[j+1]=foot[i]
		if i:idx.append_array([j-2,j-1,j,j,j-1,j+1])
	return [idx,verts]

func _fill(ui,strip:Array,col:Color):
	RenderingServer.canvas_item_add_triangle_array(ui.get_canvas_item(),strip[0],strip[1],PackedColorArray([col]))

func show(ui,b,k,hidden:bool):
	_viewport=Rect2(0,0,1600,900) if hidden else VIEW
	_fit(b)
	_grid(ui)
	if b.game.gates:_gates(ui,b)
	var stride:=maxi(1,_leg.size()/32)
	for i in range(0,_leg.size(),stride):
		if _points[i].distance_to(_floor[i])>.5:ui.draw_dashed_line(_points[i],_floor[i],Color("8cd8ff3e"),.96,3.5)
	var start:=0
	while start<_leg.size():
		var row=b.history[_leg[start]]
		var lit:bool=row.t<=b.cursor
		var end:=start
		while end+1<_leg.size():
			var n=b.history[_leg[end+1]]
			if n.cut_ or n.human!=row.human or (n.t<=b.cursor)!=lit:break
			end+=1
		var first:=start-1 if start>0 and not row.cut_ else start
		if end>first:
			var points:=_points.slice(first,end+1)
			var foot:=_floor.slice(first,end+1)
			var col:=SPELL if row.human else JET
			ui.draw_polyline(foot,Color("020914aa"),1.9,true)
			if lit:_fill(ui,_strip(points,foot),Color(col,.071))
			ui.draw_polyline(points,Color(col,.14 if lit else .05),10. if lit else 5.5,true)
			ui.draw_polyline(points,Color(col,1. if lit else .52),2.7 if lit else 1.55,true)
			if lit:ui.draw_polyline(points,Color("ffffffa3"),.55,true)
		start=end+1
	for e in b.events:
		if e[0]<b.history[_leg[0]].t or e[0]>b.history[_leg[-1]].t:continue
		var p:=_world(at(b,e[0]).pos)
		var col:=tint(e)
		if e[2]:
			var shape:=[p+Vector2.UP*7.,p+Vector2.RIGHT*7.,p+Vector2.DOWN*7.,p+Vector2.LEFT*7.]
			ui.draw_colored_polygon(shape,Color("071729"))
			ui.draw_polyline(shape+[shape[0]],col,1.7,true)
		else:
			ui.draw_circle(p,5.,Color("071729"))
			ui.draw_arc(p,5.,0.,TAU,22,col,1.6,true)
	var here:=_world(k.pos)
	var ground:=here+Vector2(0.,(k.pos.y-_base)*_ce*_scale)
	ui.bar(here,ground,Color("f4ffffad"),1.1)
	ui.draw_set_transform(ground,0.,Vector2(1.,_se))
	ui.draw_arc(Vector2.ZERO,7.,0.,TAU,24,PAPER,1.1,true)
	ui.draw_set_transform(Vector2.ZERO)
	_glyph(ui,k)

func _build_curve(b):
	var key:=[b.history[0].get_instance_id(),b.history.size(),b.chart]
	if key==_timeline_key:return
	_timeline_key=key
	_curves.clear()
	var lo:=INF
	var hi:=-INF
	for sample in b.history:
		lo=minf(lo,sample.stats[b.chart])
		hi=maxf(hi,sample.stats[b.chart])
	if b.chart>=2:
		hi=maxf(1.,maxf(absf(lo),hi))
		lo=-hi
	_scale_y=(PLOT.size.y-27.)/maxf(1.,hi-lo)
	_zero=PLOT.end.y-10.+lo*_scale_y
	_curve_ground=_zero if b.chart>=2 else PLOT.end.y-5.
	var prev
	var path:=PackedVector2Array()
	for row in b.history:
		var gap:bool=row.cut_ or (prev and b.chart==2 and absf(row.stats[2]-prev.stats[2])>180.)
		if not prev or gap or prev.human!=row.human:
			if path.size()>1:_curves.append([path,SPELL if prev.human else JET])
			path=PackedVector2Array() if gap or not path else PackedVector2Array([path[-1]])
		path.append(Vector2(Frame._x(b,row.t),_zero-row.stats[b.chart]*_scale_y))
		prev=row
	if path.size()>1:_curves.append([path,SPELL if prev.human else JET])

	for curve in _curves:
		var foot:PackedVector2Array=curve[0].duplicate()
		for i in foot.size():foot[i].y=_curve_ground
		curve.append(_strip(curve[0],foot))

func chart(ui,b,k):
	_build_curve(b)
	ui.draw_rect(PLOT,Color("06192d"))
	for i in 25:
		var h:=PLOT.size.y if i%4==0 else PLOT.size.y*.26
		ui.box(PLOT.position.x+PLOT.size.x*i/24.,PLOT.end.y-h,1.3,h,Color("6c9cbe3d"))
	if b.chart>=2:ui.box(PLOT.position.x,_zero,PLOT.size.x,1.2,Color("96bbd581"))
	for curve in _curves:
		_fill(ui,curve[2],Color(curve[1],.22))
		ui.draw_polyline(curve[0],curve[1],1.58,true)
	for e in b.events:
		if e[0]<b.history[0].t or e[0]>b.history.back().t:continue
		var x:float=Frame._x(b,e[0])
		ui.draw_colored_polygon([Vector2(x-5,740),Vector2(x+5,740),Vector2(x,748)],tint(e))
	var head:=clampf(Frame._x(b,b.cursor),PLOT.position.x+1.25,PLOT.end.x-1.25)
	ui.box(head,PLOT.position.y,PLOT.end.x-head,PLOT.size.y,Color("010f244f"))
	ui.box(head-1.25,PLOT.position.y,2.5,PLOT.size.y,Color.WHITE)
	ui.draw_circle(Vector2(head,_zero-k.stats[b.chart]*_scale_y),4.95,Color.WHITE,true,-1.,true)
